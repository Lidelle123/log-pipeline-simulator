# Log Pipeline Simulator

A containerized observability pipeline that simulates real application logs and processes them through a full ELK-style stack — entirely on your machine.

Built to demonstrate end-to-end log engineering: from generation to structured indexing and visual monitoring.

---

## Architecture

![alt text](image-3.png)

---

## Quick Start

**Prerequisites:** Docker and Docker Compose installed.

```bash
# 1. Clone and enter the project
git clone <repo-url>
cd log-pipeline-simulator

# 2. Start the full stack
docker compose up --build

# 3. Open OpenSearch Dashboards
open http://localhost:5601
```

Wait ~30 seconds for OpenSearch to initialize before logs start flowing.

---

## What Gets Generated

The Python log generator continuously produces three log streams:

| Log file | Content | Example |
|---|---|---|
| `http_access.log` | HTTP requests | `2024-01-15T10:23:01 INFO [api-gateway] GET /api/orders 200 142ms` |
| `auth.log` | Auth events | `2024-01-15T10:23:03 WARN [auth] LOGIN_FAILED user=bob ip=192.168.1.10` |
| `errors.log` | App errors | `2024-01-15T10:23:07 ERROR [payment-service] Database connection timeout after 30000ms` |

Log distribution: ~65% HTTP access, ~20% auth events, ~15% errors.

---

## Exploring in OpenSearch Dashboards
![dashboard discovery](image.png)

### 1. Create an index pattern

Go to **Management → Index Patterns** and create a pattern: `app-logs-*`
Use `@timestamp` as the time field.

### 2. Suggested Discover filters

- `log_type: http_access AND status_code >= 500` — server errors only
- `log_type: auth AND level: WARN` — failed logins
- `alert: *` — all flagged events

### 3. Suggested Dashboard panels

| Panel | Type | Field |
|---|---|---|
| HTTP status code breakdown | Pie chart | `status_code` |
| Error rate over time | Line chart | `@timestamp` + filter `level: ERROR` |
| Top services by request volume | Bar chart | `service` |
| Response time distribution | Histogram | `response_time_ms` |
| Auth failure heatmap | Heat map | `@timestamp` × `username` |
| Alert count by type | Metric | `alert` |

![alt text](image-1.png)
![alt text](image-2.png)
---

## Stack Versions

| Component | Version |
|---|---|
| Filebeat | 8.11.0 |
| Logstash (OSS + OpenSearch plugin) | 8.9.0 |
| OpenSearch | 2.11.0 |
| OpenSearch Dashboards | 2.11.0 |
| Python (log generator) | 3.11 |

---

## Project Structure

```
log-pipeline-simulator/
├── docker-compose.yml
├── config/
│   ├── filebeat.yml              # Filebeat input/output config
│   └── logstash/
│       └── pipeline.conf         # Grok parsing + enrichment + routing
├── log-generator/
│   ├── generator.py              # Simulated log producer
│   └── Dockerfile
└── .env.example
```

---

## Stopping & Cleanup

```bash
# Stop containers
docker compose down

# Remove volumes (deletes all indexed data)
docker compose down -v
```

---

*Author: Vanella Dzikang — Data Analysis & System Design Engineer*
