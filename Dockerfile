FROM python:3.12-slim

WORKDIR /app

COPY app.py export_epg.py docker-entrypoint.sh index.html manifest.json sw.js icon.svg icon-192.png icon-512.png /app/
COPY static /app/static

RUN mkdir -p /app/data && chmod +x /app/export_epg.py /app/docker-entrypoint.sh

EXPOSE 9985
VOLUME ["/app/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD ["python3", "/app/app.py", "--healthcheck"]

ENTRYPOINT ["/app/docker-entrypoint.sh"]
