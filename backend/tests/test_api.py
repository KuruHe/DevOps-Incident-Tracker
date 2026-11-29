import os
import tempfile
from pathlib import Path

os.environ["DATABASE_URL"] = "sqlite:///" + str(Path(tempfile.mkdtemp()) / "test.db")
from fastapi.testclient import TestClient

from backend.app.main import app

client = TestClient(app)


def test_incident_lifecycle():
    before = client.get("/api/dashboard").json()["total"]
    response = client.post(
        "/api/incidents",
        json={
            "title": "Test outage",
            "description": "Investigate test service",
            "priority": "HIGH",
            "category": "API Gateway",
            "assignee": "Alex Morgan",
        },
    )
    assert response.status_code == 201
    item = response.json()
    assert item["status"] == "OPEN"
    assert (
        client.patch(
            "/api/incidents/" + str(item["id"]), json={"status": "RESOLVED"}
        ).json()["status"]
        == "RESOLVED"
    )
    assert client.get("/api/dashboard").json()["total"] == before + 1
    assert any(
        i["id"] == item["id"] and i["status"] == "RESOLVED"
        for i in client.get("/api/incidents").json()
    )


def test_validation_and_missing_incident():
    assert (
        client.post(
            "/api/incidents",
            json={
                "title": " ",
                "description": " ",
                "category": "API",
                "priority": "HIGH",
            },
        ).status_code
        == 422
    )
    assert (
        client.patch("/api/incidents/999999", json={"status": "RESOLVED"}).status_code
        == 404
    )
    assert (
        client.patch("/api/incidents/1048", json={"status": "INVALID"}).status_code
        == 422
    )
    assert (
        client.post(
            "/api/incidents",
            json={
                "title": "Test",
                "description": "Test",
                "category": "API",
                "priority": "INVALID",
            },
        ).status_code
        == 422
    )


def test_operational_endpoints():
    assert client.get("/health").json()["status"] == "healthy"
    assert client.get("/ready").json()["status"] == "ready"
    assert "pulse_requests_total" in client.get("/metrics").text
