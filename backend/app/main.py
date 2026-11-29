import json
import logging
import os
import time
from datetime import UTC, datetime, timedelta
from typing import Literal

from fastapi import FastAPI, HTTPException, Response
from fastapi.middleware.cors import CORSMiddleware
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pydantic import BaseModel, Field
from sqlalchemy import create_engine, text

app = FastAPI(title="Pulse Incident Tracker API")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173", "http://127.0.0.1:5173"],
    allow_methods=["*"],
    allow_headers=["*"],
)
engine = create_engine(os.getenv("DATABASE_URL", "sqlite:///./incidents.db"))
requests = Counter(
    "pulse_requests_total", "HTTP requests", ["method", "path", "status"]
)
request_seconds = Histogram(
    "pulse_request_seconds", "HTTP request duration in seconds", ["method", "path"]
)


class JsonFormatter(logging.Formatter):
    """One JSON object per line, so the log pipeline can index the fields."""

    def format(self, record):
        entry = {
            "time": datetime.fromtimestamp(record.created, UTC).isoformat(),
            "level": record.levelname,
            "message": record.getMessage(),
        }
        entry.update(getattr(record, "fields", {}))
        return json.dumps(entry)


logger = logging.getLogger("pulse")
if not logger.handlers:
    handler = logging.StreamHandler()
    handler.setFormatter(JsonFormatter())
    logger.addHandler(handler)
    logger.setLevel(logging.INFO)
    logger.propagate = False
Priority = Literal["CRITICAL", "HIGH", "MEDIUM", "LOW"]
Status = Literal["OPEN", "INVESTIGATING", "RESOLVED"]


class IncidentCreate(BaseModel):
    title: str = Field(min_length=1, max_length=180)
    description: str = Field(min_length=1, max_length=4000)
    priority: Priority = "MEDIUM"
    category: str = Field(min_length=1, max_length=100)
    assignee: str = Field(default="Alex Morgan", min_length=1, max_length=100)


class Incident(IncidentCreate):
    id: int
    status: Status
    created_at: str


class IncidentUpdate(BaseModel):
    status: Status


with engine.begin() as conn:
    conn.execute(
        text(
            "CREATE TABLE IF NOT EXISTS incidents (id INTEGER PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL, priority TEXT NOT NULL, status TEXT NOT NULL, category TEXT NOT NULL, assignee TEXT NOT NULL, created_at TEXT NOT NULL)"
        )
    )
    if conn.execute(text("SELECT COUNT(*) FROM incidents")).scalar() == 0:
        titles = [
            "Elevated API response times",
            "Database connection pool exhausted",
            "Deployment pipeline failing on main",
            "Intermittent authentication timeouts",
            "Storage utilization above 80%",
            "SSL certificate renewal completed",
        ]
        descriptions = [
            "Production response latency is above the expected threshold. Investigating upstream dependencies.",
            "Connection saturation detected on the primary database during peak traffic.",
            "Container build fails during dependency installation.",
            "Users experienced login timeouts. Service has recovered.",
            "Review retention policy and increase persistent volume capacity.",
            "Certificates rotated successfully across production endpoints.",
        ]
        for n, title in enumerate(titles):
            conn.execute(
                text(
                    "INSERT INTO incidents VALUES (:id,:title,:description,:priority,:status,:category,:assignee,:created_at)"
                ),
                {
                    "id": 1048 - n,
                    "title": title,
                    "description": descriptions[n],
                    "priority": ["CRITICAL", "HIGH", "HIGH", "MEDIUM", "LOW", "LOW"][n],
                    "status": [
                        "INVESTIGATING",
                        "OPEN",
                        "INVESTIGATING",
                        "RESOLVED",
                        "OPEN",
                        "RESOLVED",
                    ][n],
                    "category": [
                        "API Gateway",
                        "Database",
                        "CI/CD Pipeline",
                        "Authentication",
                        "Infrastructure",
                        "API Gateway",
                    ][n],
                    "assignee": ["Alex Morgan", "Sarah Chen", "James Wilson"][n % 3],
                    "created_at": (
                        datetime.now(UTC) - timedelta(hours=n + 1)
                    ).isoformat(),
                },
            )


@app.middleware("http")
async def metrics(request, call_next):
    started = time.perf_counter()
    response = await call_next(request)
    elapsed = time.perf_counter() - started
    path = (
        "/api/incidents/{id}"
        if request.url.path.startswith("/api/incidents/")
        else request.url.path
    )
    requests.labels(request.method, path, response.status_code).inc()
    request_seconds.labels(request.method, path).observe(elapsed)
    # Probes and metric scrapes would drown out real traffic in the logs.
    if path not in ("/health", "/ready", "/metrics"):
        logger.info(
            "request",
            extra={
                "fields": {
                    "method": request.method,
                    "path": path,
                    "status": response.status_code,
                    "duration_ms": round(elapsed * 1000, 1),
                }
            },
        )
    return response


@app.get("/api/incidents", response_model=list[Incident])
def list_incidents():
    with engine.connect() as conn:
        return [
            dict(row)
            for row in conn.execute(
                text("SELECT * FROM incidents ORDER BY id DESC")
            ).mappings()
        ]


@app.post("/api/incidents", response_model=Incident, status_code=201)
def create_incident(incident: IncidentCreate):
    data = incident.model_dump()
    data["title"] = data["title"].strip()
    data["description"] = data["description"].strip()
    if not data["title"] or not data["description"]:
        raise HTTPException(422, "Title and description cannot be blank")
    with engine.begin() as conn:
        # Serialize ID allocation across database workers.
        if engine.dialect.name == "postgresql":
            conn.execute(text("LOCK TABLE incidents IN EXCLUSIVE MODE"))
        data.update(
            id=conn.execute(
                text("SELECT COALESCE(MAX(id),1040)+1 FROM incidents")
            ).scalar(),
            status="OPEN",
            created_at=datetime.now(UTC).isoformat(),
        )
        conn.execute(
            text(
                "INSERT INTO incidents VALUES (:id,:title,:description,:priority,:status,:category,:assignee,:created_at)"
            ),
            data,
        )
    return data


@app.patch("/api/incidents/{incident_id}", response_model=Incident)
def update_incident(incident_id: int, change: IncidentUpdate):
    with engine.begin() as conn:
        result = conn.execute(
            text("UPDATE incidents SET status=:status WHERE id=:id"),
            {"status": change.status, "id": incident_id},
        )
        if result.rowcount == 0:
            raise HTTPException(404, "Incident not found")
        return dict(
            conn.execute(
                text("SELECT * FROM incidents WHERE id=:id"), {"id": incident_id}
            )
            .mappings()
            .one()
        )


@app.get("/api/dashboard")
def dashboard():
    items = list_incidents()
    return {
        "total": len(items),
        "open": sum(i["status"] == "OPEN" for i in items),
        "investigating": sum(i["status"] == "INVESTIGATING" for i in items),
        "resolved": sum(i["status"] == "RESOLVED" for i in items),
    }


@app.get("/health")
def health():
    return {"status": "healthy"}


@app.get("/ready")
def ready():
    with engine.connect() as conn:
        conn.execute(text("SELECT 1"))
    return {"status": "ready"}


@app.get("/metrics")
def prometheus_metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/")
def root():
    return {"message": "Pulse Incident Tracker API", "docs": "/docs"}
