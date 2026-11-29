#!/usr/bin/env bash
# Runs SonarQube Community in a throwaway container and scans the project against it.
# The script exits non-zero if the quality gate fails. Needs Docker (about 2 GB of memory).
#   PYTHON=python scripts/sonar-scan.sh
set -euo pipefail

cd "$(dirname "$0")/.."
python=${PYTHON:-python}
net=pulse-sonar-$$
server=sonarqube-$$
url=http://127.0.0.1:9000
password=$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 20)Aa1!
# SonarQube requires upper and lower case, a digit and a special character, hence the suffix.

cleanup() {
    status=$?
    if [ "$status" -ne 0 ]; then
        docker logs --tail 30 "$server" 2>&1 || true
    fi
    docker rm -f "$server" > /dev/null 2>&1 || true
    docker network rm "$net" > /dev/null 2>&1 || true
}
trap cleanup EXIT

echo "Running tests with coverage..."
"$python" -m pytest backend/tests -q --cov-report=xml:coverage.xml

echo "Starting SonarQube..."
docker network create "$net" > /dev/null
# The bootstrap checks need a host sysctl that CI runners and laptops often lack.
docker run -d --name "$server" --network "$net" -p 127.0.0.1:9000:9000 \
    -e SONAR_ES_BOOTSTRAP_CHECKS_DISABLE=true \
    sonarqube:community > /dev/null

for _ in $(seq 1 90); do
    if curl -fsS "$url/api/system/status" 2> /dev/null | grep -q '"status":"UP"'; then
        break
    fi
    sleep 5
done
curl -fsS "$url/api/system/status" | grep -q '"status":"UP"' || { echo "SonarQube did not start" >&2; exit 1; }

# A new server has the well-known admin/admin login. Replace it before doing anything else.
curl -fsS -u admin:admin -X POST "$url/api/users/change_password" \
    -d login=admin -d previousPassword=admin -d "password=$password" > /dev/null
token=$(curl -fsS -u "admin:$password" -X POST "$url/api/user_tokens/generate" -d name=ci \
    | sed -E 's/.*"token":"([^"]+)".*/\1/')

echo "Scanning..."
docker run --rm --network "$net" -v "$PWD":/usr/src -e SONAR_TOKEN="$token" \
    sonarsource/sonar-scanner-cli:latest \
    -Dsonar.host.url="http://$server:9000" -Dsonar.qualitygate.wait=true
echo "Quality gate passed."
