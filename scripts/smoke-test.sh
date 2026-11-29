#!/usr/bin/env bash
set -euo pipefail

project="${SMOKE_PROJECT:-pulse-smoke}"
compose=(docker compose -p "$project" -f docker-compose.yml -f docker-compose.ci.yml)

cleanup() {
    status=$?
    if [ "$status" -ne 0 ]; then
        "${compose[@]}" logs
    fi
    "${compose[@]}" down -v --remove-orphans
}
trap cleanup EXIT

request() {
    docker run --rm --network "${project}_default" curlimages/curl:8.23.0 -fsS "$@"
}

"${compose[@]}" up -d --no-build --wait

echo "Backend ready:"
request http://backend:8000/ready
echo

echo "Frontend serves the app:"
request -o /dev/null -w "%{http_code}\n" http://frontend:8080/

echo "Create an incident through nginx:"
incident=$(request -X POST http://frontend:8080/api/incidents \
    -H "Content-Type: application/json" \
    -d '{"title": "Smoke test", "description": "Created by CI", "category": "API Gateway"}')
echo "$incident"
id=$(echo "$incident" | sed -E 's/.*"id":([0-9]+).*/\1/')

echo "Resolve it:"
request -X PATCH "http://frontend:8080/api/incidents/$id" \
    -H "Content-Type: application/json" \
    -d '{"status": "RESOLVED"}'
echo

echo "Smoke test passed."
