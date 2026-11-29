# Pulse — DevOps Incident Tracker

A responsive React + TypeScript incident dashboard backed by FastAPI and a persistent SQL database.

## Features
- Overview, incident management, service directory, and responder views
- Create incidents with descriptions, priorities, services, and owners
- Search by title, service, ID, or owner; filter by status and priority
- Incident details and persistent status changes
- CSV export, empty states, notifications, and responsive layouts
- SQLite for local development; PostgreSQL in Docker Compose
- Health/readiness endpoints and Prometheus request metrics

The dashboard starts with six sample incidents. Service health is inferred from active incidents, not external monitoring. The activity chart is explicitly labeled as illustrative. Team members are sample responders. Authentication and external alert integrations are not implemented.

## Local development
Requires Node.js 22+ and Python 3.11+.

```sh
python -m venv .venv
# Windows: .venv\Scripts\activate
# macOS/Linux: source .venv/bin/activate
python -m pip install -r backend/requirements-dev.txt
python -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```
In another terminal:
```sh
cd frontend
npm ci
npm run dev
```
Open http://localhost:5173 (Vite prints another port if occupied).
API documentation: http://localhost:8000/docs.

Vite proxies `/api` to port 8000. Without the API, the UI provides a clearly labeled local demo that saves changes in browser storage. When the API is available, it becomes the source of truth. SQLite data is stored in `incidents.db` in the backend process working directory. Set `DATABASE_URL` to use PostgreSQL instead.

## Docker
```sh
docker compose up -d --build
```
Open http://localhost:5173. The frontend's Nginx server proxies API requests to the backend. PostgreSQL uses a persistent named volume and a readiness check. Compose credentials are development defaults.

## CI
GitHub Actions (`.github/workflows/ci.yml`) runs on every push to `main` and on every pull request. Each step is a `make` target, so the same checks run locally:
```sh
make ci PYTHON=.venv/bin/python
```

| Target | What it does |
|---|---|
| `make lint` | ruff lint and format check |
| `make test` | pytest with a 90% coverage gate |
| `make frontend` | npm ci, type check, production build |
| `make scan` | Trivy scan of dependencies and Dockerfiles |
| `make images` | build both images and scan them with Trivy |
| `make smoke` | start the stack, call the API through nginx, remove the stack |

API tests use an isolated temporary SQLite database. `make scan`, `make images` and `make smoke` need Docker. Kubernetes, GitOps, Terraform, and Grafana deployment stacks are not included.

## API
- `GET /api/incidents`
- `POST /api/incidents`
- `PATCH /api/incidents/{id}` — update status
- `GET /api/dashboard`
- `GET /health`, `GET /ready`, `GET /metrics`
