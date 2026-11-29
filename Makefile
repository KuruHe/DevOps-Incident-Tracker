PYTHON ?= python
IMAGE_TAG ?= dev
export IMAGE_TAG

TRIVY = docker run --rm \
	-v "$(CURDIR)":/src -w /src \
	-v /var/run/docker.sock:/var/run/docker.sock \
	-v trivy-cache:/root/.cache \
	aquasec/trivy:0.76.2

TRIVY_SKIP = --skip-dirs frontend/node_modules --skip-dirs frontend/dist --skip-dirs .venv

.PHONY: install install-backend lint test frontend scan images smoke ci up down

install: install-backend
	cd frontend && npm ci

install-backend:
	$(PYTHON) -m pip install -r backend/requirements-dev.txt

lint:
	$(PYTHON) -m ruff check backend
	$(PYTHON) -m ruff format --check backend

test:
	$(PYTHON) -m pytest backend/tests -q

frontend:
	cd frontend && npm ci
	cd frontend && npm run lint
	cd frontend && npm run build

scan:
	$(TRIVY) fs $(TRIVY_SKIP) --scanners vuln,misconfig --severity HIGH,CRITICAL .
	$(TRIVY) fs $(TRIVY_SKIP) --scanners vuln,misconfig --severity CRITICAL --exit-code 1 .

images:
	docker compose build
	$(TRIVY) image --ignore-unfixed --severity HIGH,CRITICAL pulse-backend:$(IMAGE_TAG)
	$(TRIVY) image --ignore-unfixed --severity CRITICAL --exit-code 1 pulse-backend:$(IMAGE_TAG)
	$(TRIVY) image --ignore-unfixed --severity HIGH,CRITICAL pulse-frontend:$(IMAGE_TAG)
	$(TRIVY) image --ignore-unfixed --severity CRITICAL --exit-code 1 pulse-frontend:$(IMAGE_TAG)

smoke:
	./scripts/smoke-test.sh

ci: lint test frontend scan images smoke

up:
	docker compose up -d --build

down:
	docker compose down
