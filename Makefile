.PHONY: install lint test build up down
install:
	cd frontend && npm ci
	python -m pip install -r backend/requirements-dev.txt
build:
	cd frontend && npm run build
lint:
	ruff check backend
	ruff format --check backend
test:
	python -m pytest backend/tests -q
up:
	docker compose up -d --build
down:
	docker compose down
