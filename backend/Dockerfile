# Build from the repository root so the exported model weights in data/
# are in context:
#   docker build -f backend/Dockerfile -t wirebrake-backend .
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /srv/wirebrake

COPY backend/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY backend/app ./app
# Model weights baked in at build time. If this file is missing the build
# fails loudly; to run rules-only instead, remove this COPY and the
# WIREBRAKE_MODEL_PATH line (/v1/bundle/model then returns 404).
COPY data/model_weights.json ./model_weights.json
ENV WIREBRAKE_MODEL_PATH=/srv/wirebrake/model_weights.json \
    WIREBRAKE_DB_PATH=/srv/wirebrake/data/alerts.db \
    WIREBRAKE_FAMILY_DB_PATH=/srv/wirebrake/data/family.db

RUN useradd --system --no-create-home wirebrake \
    && mkdir -p /srv/wirebrake/data \
    && chown -R wirebrake /srv/wirebrake
USER wirebrake

EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=4)"

# --no-access-log: client IP addresses must not be logged (counters privacy).
# PORT is set by hosts such as Cloud Run.
CMD ["sh", "-c", "exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --no-access-log"]
