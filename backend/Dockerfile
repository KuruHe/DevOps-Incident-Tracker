# Stage 1: install the Python packages into a virtual environment.
FROM python:3.11-slim AS build

RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt


# Stage 2: the image that runs in production.
# Only the installed packages and the app code are copied in.
FROM python:3.11-slim

ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Run as a normal user, not root.
RUN useradd --create-home --uid 10001 app

WORKDIR /app
COPY --from=build /opt/venv /opt/venv
COPY app ./app

# Without DATABASE_URL the app writes a SQLite file here, so the user must own it.
RUN chown app:app /app
USER app

EXPOSE 8000

HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=2)"]

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
