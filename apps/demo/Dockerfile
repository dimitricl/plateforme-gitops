FROM docker.io/library/python:3.14.11-alpine3.25@sha256:9d944bbbe74e157fd2489f44c5217fdf29c5edde90a11f1a99626570ae0ce193
ARG GIT_SHA=dev
ENV GIT_SHA=$GIT_SHA PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
LABEL org.opencontainers.image.source=https://github.com/dimitricl/plateforme-gitops
COPY app.py /app/app.py
USER 65532:65532
EXPOSE 8080
HEALTHCHECK CMD ["wget", "-qO-", "http://127.0.0.1:8080/healthz"]
CMD ["python", "/app/app.py"]
