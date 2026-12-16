FROM python:3.12-slim AS build
WORKDIR /src
COPY requirements.txt .
RUN python -m venv /opt/venv && /opt/venv/bin/pip install --no-cache-dir -r requirements.txt
COPY app.py .

FROM python:3.12-slim AS runtime
WORKDIR /app
COPY --from=build /opt/venv /opt/venv
COPY --from=build /src/app.py .
USER 10001
CMD ["/opt/venv/bin/python", "-u", "app.py"]
