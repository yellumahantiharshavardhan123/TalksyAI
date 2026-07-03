# TalksyAI

TalksyAI monorepo foundation.

## Project Overview
TalkAI is a world-class AI platform that powers the messaging application Talksy. This repository houses the complete monorepo structure including backend services, client applications, shared packages, and infrastructural configuration.

## Prerequisites & Required Software
Before you begin, ensure you have the following installed:
- [Docker](https://docs.docker.com/get-docker/) (v20.10+)
- [Docker Compose](https://docs.docker.com/compose/install/) (v2.0+)
- [Node.js](https://nodejs.org/) (v18+)
- [pnpm](https://pnpm.io/) (v8+)

## Setup Instructions
1. **Clone the repository:**
   ```bash
   git clone <repository_url>
   cd TalksyAI
   ```
2. **Configure Environment:**
   Copy the example environment file:
   ```bash
   cp .env.example .env
   ```
   Do not commit your `.env` file to version control.
3. **Install Dependencies:**
   ```bash
   pnpm install
   ```

## Local Development (Docker)
We use Docker Compose to manage local infrastructure such as databases and caches.

### Docker Startup
Start the infrastructure in the background:
```bash
pnpm run docker:up
```

### Stopping Containers
Stop the running infrastructure:
```bash
pnpm run docker:down
```

### Troubleshooting
- **Port Conflicts:** Ensure ports `5432` (PostgreSQL) and `6379` (Redis) are not in use by local services.
- **Data Reset:** If you need to clear database state, remove the named volumes:
  ```bash
  docker compose down -v
  ```

### Useful Commands
We provide several helper scripts in `package.json`:
- `pnpm run docker:up`: Starts the infrastructure.
- `pnpm run docker:down`: Stops the infrastructure.
- `pnpm run docker:restart`: Restarts the infrastructure.
- `pnpm run docker:logs`: View logs for all containers.
- `pnpm run docker:status`: View status of running containers.
- `pnpm run db:connect`: Connect to the PostgreSQL database via `psql`.
- `pnpm run redis:connect`: Connect to Redis via `redis-cli`.
- `pnpm run health`: Check the health status of infrastructure components.

## Repository Overview
- `apps/`: Client applications
- `services/`: Backend services
- `packages/`: Shared packages
- `ai/`: AI models, prompts, notebooks
- `databases/`: Schemas, migrations, seeds
- `infrastructure/`: Docker, Nginx, Observability
- `docs/`: Architecture and deployment documentation
- `tests/`: E2E tests
