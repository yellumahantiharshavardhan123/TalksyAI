# Local Development Infrastructure

This document outlines the local development infrastructure used in TalksyAI. Our goal is to provide a production-like environment locally while keeping resource usage manageable.

## Docker Setup
The local environment is orchestrated via Docker Compose (`docker-compose.yml`), following the 12-Factor App methodology by externalizing backing services. Currently, this includes:
- **PostgreSQL 17**: Relational database for core application data.
- **Redis 7**: In-memory data store for caching and pub/sub capabilities.

## Network
- **Name**: `talksy_network`
- **Driver**: `bridge`
- **Purpose**: A dedicated Docker network ensures isolated communication between containers, avoiding conflicts with other local projects.

## Volumes
- **PostgreSQL**: `postgres_data` mapped to `/var/lib/postgresql/data`
- **Redis**: `redis_data` mapped to `/data`
- **Purpose**: Named volumes persist data across container restarts and lifecycle events.

## Ports
- **PostgreSQL**: `5432` (mapped to `5432` on localhost)
- **Redis**: `6379` (mapped to `6379` on localhost)

## Environment Variables
Environment variables configure credentials and database names. These are supplied via the `.env` file (copied from `.env.example`):
- `POSTGRES_USER`
- `POSTGRES_PASSWORD`
- `POSTGRES_DB`
- `REDIS_PASSWORD`

## Container Names & Labels
- **PostgreSQL**: `talksy_postgres` (Labels: `project: talksyai`, `service: postgres`)
- **Redis**: `talksy_redis` (Labels: `project: talksyai`, `service: redis`)
- **Purpose**: Labels prepare the infrastructure for monitoring, filtering, and observability tools. Explicit container names simplify CLI interaction and debugging.

## Developer Workflow
1. Run `pnpm run docker:up` to provision backing services.
2. Verify they are running using `pnpm run health` or `pnpm run docker:status`.
3. Develop your application locally, connecting to `localhost:5432` and `localhost:6379`.
4. Run `pnpm run docker:down` when finished.

## Common Problems
- **Container fails to start**: Check logs using `pnpm run docker:logs`. Usually indicates a port conflict.
- **Authentication failed**: Ensure your `.env` variables match the connection string used by your application.
- **Stale data**: Run `docker compose down -v` to completely wipe local volumes and start fresh.
