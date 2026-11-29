pipeline {
    agent any
    stages {
        stage('Checkout') { steps { checkout scm } }
        stage('Frontend checks') { steps { dir('frontend') { sh 'npm ci'; sh 'npm run build' } } }
        stage('API tests') { steps { sh 'python3 -m venv .venv'; sh '.venv/bin/pip install -r backend/requirements-dev.txt'; sh '.venv/bin/python -m pytest backend/tests -q' } }
        stage('Container build') { steps { sh 'docker compose build' } }
    }
}
