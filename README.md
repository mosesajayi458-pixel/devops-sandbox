# DevOps Sandbox Platform

A lightweight ephemeral environment orchestration platform built with Docker, Flask, Nginx, and Python monitoring services.

This project dynamically provisions isolated application environments with automatic reverse proxy routing, health monitoring, log aggregation, outage simulation, and TTL-based cleanup.

---

# Features

* Dynamic environment provisioning
* Per-environment Docker networking
* Automatic Nginx reverse proxy configuration
* Health monitoring poller
* Health log aggregation
* Application log streaming
* TTL-based automatic cleanup
* Environment API management
* Outage simulation and recovery
* Degradation detection
* Persistent environment state tracking

---

# Architecture Overview

```mermaid
flowchart TD

    User --> API[Flask API :5001]

    API --> CreateScript[create_env.sh]
    API --> DestroyScript[destroy_env.sh]

    CreateScript --> Docker[Docker Engine]
    Docker --> AppContainer[Ephemeral App Container]
    Docker --> Network[Dedicated Docker Network]

    CreateScript --> NginxConfig[Nginx Dynamic Config]
    NginxConfig --> Nginx[Nginx Reverse Proxy]

    User --> Nginx
    Nginx --> AppContainer

    Poller[Health Poller] --> AppContainer
    Poller --> HealthLogs[health.log]
    Poller --> EnvState[envs/*.json]

    Cleanup[Cleanup Worker] --> EnvState
    Cleanup --> DestroyScript

    AppContainer --> AppLogs[app.log]
```

---

# Tech Stack

* Python
* Flask
* Docker
* Docker Compose
* Nginx
* Bash
* Linux
* JSON state storage

---

# Project Structure

```bash
devops-sandbox/
│
├── api/
├── app/
├── monitor/
│   └── poller.py
├── platform/
│   ├── create_env.sh
│   ├── destroy_env.sh
│   └── cleanup.py
├── nginx/
│   └── conf.d/
├── envs/
├── logs/
├── docker-compose.yml
└── README.md
```

---

# How It Works

## 1. Environment Creation

The API receives a request:

```bash
POST /envs
```

The platform:

* Creates a dedicated Docker network
* Launches a containerized app
* Generates an Nginx virtual host config
* Reloads Nginx dynamically
* Creates environment state JSON
* Starts log streaming

Example response:

```json
{
  "message": "Environment created successfully!",
  "ENV_ID": "env-4409592",
  "URL": "http://env-4409592.local"
}
```

---

## 2. Reverse Proxy Routing

Each environment receives its own hostname:

```text
env-4409592.local
```

Nginx dynamically routes requests to the correct container IP.

Example:

```nginx
server {
    listen 80;
    server_name env-4409592.local;

    location / {
        proxy_pass http://172.22.0.3:5000;
    }
}
```

---

## 3. Health Monitoring

A Python poller continuously checks:

```text
http://<env-id>.local/health
```

Every 30 seconds it records:

* HTTP status
* latency
* degradation state

Example log:

```text
2026-05-21 12:31:34.407327 status=200 latency=3.99ms
```

---

## 4. Environment State Tracking

Each environment stores metadata inside:

```bash
envs/<env-id>.json
```

Example:

```json
{
  "id": "env-4409592",
  "status": "running",
  "ttl": 3600,
  "app_ip": "172.22.0.3"
}
```

---

## 5. Automatic Cleanup

Expired environments are automatically destroyed using TTL values.

The cleanup worker:

* Stops containers
* Removes Docker networks
* Deletes Nginx configs
* Reloads Nginx
* Archives logs
* Removes state files

Example cleanup log:

```text
Expired: env-4409592 destroying...
env-4409592 destroyed successfully.
```

---

# API Endpoints

## Create Environment

```http
POST /envs
```

Example:

```bash
curl -X POST http://localhost:5001/envs \
  -H "Content-Type: application/json" \
  -d '{"name":"demo","ttl":600}'
```

---

## List Environments

```http
GET /envs
```

Example:

```bash
curl http://localhost:5001/envs
```

---

## Get Health Logs

```http
GET /envs/<env_id>/health
```

Example:

```bash
curl http://localhost:5001/envs/env-4409592/health
```

---

## Get Application Logs

```http
GET /envs/<env_id>/logs
```

---

## Destroy Environment

```http
DELETE /envs/<env_id>
```

Example:

```bash
curl -X DELETE http://localhost:5001/envs/env-4409592
```

---

## Simulate Outage

```http
POST /envs/<env_id>/outage
```

Modes:

* crash
* recover

Example:

```bash
curl -X POST http://localhost:5001/envs/env-4409592/outage \
  -H "Content-Type: application/json" \
  -d '{"mode":"crash"}'
```

---

# Running the Platform

## Start Services

```bash
docker compose up --build -d
```

---

## Start Health Poller

Run from project root:

```bash
nohup python3 monitor/poller.py > logs/poller.log 2>&1 &
```

---

## Verify Poller

```bash
ps aux | grep poller.py
```

---

# Docker Compose

```yaml
version: "3.9"

services:
  nginx:
    build: ./nginx
    container_name: sandbox-nginx
    ports:
      - "80:80"
    volumes:
      - ./nginx/conf.d:/etc/nginx/conf.d
    networks:
      - sandbox-core

  api:
    build: ./platform
    container_name: sandbox-api
    privileged: true
    user: root
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
      - ./envs:/envs
      - ./logs:/logs
      - ./nginx/conf.d:/nginx-conf
      - ./platform:/platform
    ports:
      - "5001:5001"
    networks:
      - sandbox-core

networks:
  sandbox-core:
    driver: bridge
```

---

# Permanent Permission Fix

To prevent permission issues between Docker and the host system:

```bash
sudo chown -R ubuntu:ubuntu envs logs
sudo chmod -R 777 envs logs
```

The environment creation script also automatically fixes permissions during runtime.

---

# Health Poller Logic

The poller:

* Reads all environment JSON files
* Sends health requests
* Measures latency
* Writes health logs
* Detects degradation
* Updates environment state

If an environment fails health checks 3 consecutive times:

```json
{
  "status": "degraded"
}
```

---

# Sample Successful Workflow

## Create Environment

```bash
curl -X POST http://localhost:5001/envs \
  -H "Content-Type: application/json" \
  -d '{"name":"demo","ttl":600}'
```

---

## Add Host Mapping

```bash
sudo nano /etc/hosts
```

Add:

```text
127.0.0.1 env-1616268.local
```

---

## Verify Health

```bash
curl http://env-1616268.local/health
```

Response:

```json
{
  "env": "env-1616268",
  "status": "ok"
}
```

---

## Verify Monitoring

```bash
cat logs/env-1616268/health.log
```

Output:

```text
2026-05-21 12:41:34.651910 status=200 latency=3.66ms
```

---

## Destroy Environment

```bash
curl -X DELETE http://localhost:5001/envs/env-1616268
```

---

# Challenges Faced

## Docker Socket Permissions

Issue:

```text
permission denied while trying to connect to the Docker daemon socket
```

Fix:

* Ran API container as root
* Added privileged mode
* Mounted Docker socket correctly

---

## File Ownership Conflicts

Issue:

* Containers created root-owned files
* Poller could not write logs

Fix:

* Added automatic chmod handling
* Fixed ownership recursively
* Updated environment creation script

---

## Dynamic Nginx Reloading

Challenge:

* Ensuring new environments became instantly routable

Fix:

* Generated dynamic vhost configs
* Reloaded Nginx automatically

---

# Future Improvements

* Kubernetes orchestration
* Persistent databases
* TLS/HTTPS support
* Authentication and RBAC
* Grafana dashboards
* Prometheus metrics
* WebSocket log streaming
* Multi-node orchestration
* Automatic DNS management
* Production-grade service discovery

---

# Conclusion

This project demonstrates a full DevOps workflow involving:

* Infrastructure automation
* Container orchestration
* Dynamic networking
* Reverse proxy management
* Monitoring and observability
* Failure simulation
* Automated cleanup
* API-driven infrastructure provisioning

It simulates many real-world platform engineering and DevOps concepts used in modern cloud-native environments.

