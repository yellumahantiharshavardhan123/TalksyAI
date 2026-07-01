# Talksy — Complete Engineering Foundation
### TalkAI | Architecture & Planning Document
### Version 1.0 | June 2026

---

> **"We don't build features. We build systems."**
>
> Every decision in this document is made through the lens of: Scalability · Clean Architecture · Maintainability · Replaceability · Cost Efficiency · Security · Production Readiness

---

## Table of Contents

1. [System Architecture](#1-system-architecture)
2. [Repository Structure](#2-repository-structure)
3. [Engineering Standards](#3-engineering-standards)
4. [Service Architecture](#4-service-architecture)
5. [API Design](#5-api-design)
6. [Database Design](#6-database-design)
7. [AI Platform Design](#7-ai-platform-design)
8. [DevOps](#8-devops)
9. [Security](#9-security)
10. [Documentation Structure](#10-documentation-structure)
11. [Development Roadmap](#11-development-roadmap)

---

# 1. System Architecture

## 1.1 Philosophy & Guiding Principles

The Talksy architecture is built on three core tenets borrowed from the best engineering orgs in the world:

| Tenet | What It Means | Why It Matters |
|---|---|---|
| **Separation of Concerns** | Every layer has exactly one job | Prevents cascading failures; enables independent scaling |
| **Dependency Inversion** | High-level modules never depend on low-level details | Swap any AI provider, database, or cloud without rewrites |
| **Defense in Depth** | Security at every layer, not just the edge | A breach at one layer never compromises the whole system |

---

## 1.2 Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────────┐
│                           CLIENT LAYER                                   │
│                                                                          │
│   Flutter Mobile (iOS / Android)    Flutter Web (Progressive Web App)   │
│                                                                          │
│   Responsibility: UI rendering, local state, offline caching,            │
│   push notification handling, secure credential storage                  │
└───────────────────────────────┬──────────────────────────────────────────┘
                                │ HTTPS / WSS (TLS 1.3)
                                ▼
┌──────────────────────────────────────────────────────────────────────────┐
│                           API GATEWAY                                    │
│                           (Node.js / TypeScript)                         │
│                                                                          │
│   Responsibility: TLS termination, JWT validation, rate limiting,        │
│   request routing, payload validation, CORS, request ID injection,       │
│   WebSocket upgrade, API versioning, DDoS mitigation                     │
└───────────────────────────────┬──────────────────────────────────────────┘
                                │ Internal mTLS
                   ┌────────────┴─────────────┐
                   ▼                          ▼
┌──────────────────────────┐   ┌──────────────────────────────────────────┐
│     AUTH SERVICE         │   │          AI ORCHESTRATOR                 │
│   (Node.js / TypeScript) │   │          (FastAPI / Python)              │
│                          │   │                                          │
│   JWT, OAuth, Sessions,  │   │   Responsibility: Engine selection,      │
│   Refresh tokens, MFA    │   │   prompt routing, context assembly,      │
│                          │   │   model fallback, response merging,      │
└──────────────────────────┘   │   cost tracking, engine lifecycle mgmt  │
                               └──────────────┬───────────────────────────┘
                                              │
                    ┌─────────────────────────┼─────────────────────────┐
                    ▼                         ▼                         ▼
┌──────────────────────────┐  ┌──────────────────────────┐  ┌──────────────────────────┐
│      CHAT ENGINE         │  │      TONE ENGINE         │  │   TRANSLATION ENGINE     │
│   (FastAPI / Python)     │  │   (FastAPI / Python)     │  │   (FastAPI / Python)     │
└──────────────────────────┘  └──────────────────────────┘  └──────────────────────────┘
                    ▼                         ▼                         ▼
┌──────────────────────────────────────────────────────────────────────────┐
│                         MEMORY ENGINE                                    │
│                         (FastAPI / Python)                               │
│                                                                          │
│   Responsibility: Short-term context management, long-term memory        │
│   retrieval, embedding generation, semantic search, context pruning      │
└───────────────────────────────┬──────────────────────────────────────────┘
                                │
                   ┌────────────┴───────────────────────┐
                   ▼                                    ▼
┌──────────────────────────┐            ┌──────────────────────────────────┐
│      REDIS CLUSTER       │            │      POSTGRESQL + pgvector       │
│                          │            │                                  │
│   Session cache          │            │   User data, messages,           │
│   Rate limit counters    │            │   conversation history,          │
│   Hot embeddings cache   │            │   embeddings, audit logs         │
│   Pub/Sub for real-time  │            │                                  │
└──────────────────────────┘            └──────────────────────────────────┘
                                                        │
                                        ┌───────────────┘
                                        ▼
┌──────────────────────────────────────────────────────────────────────────┐
│                         AI MODELS LAYER                                  │
│                                                                          │
│   ┌──────────────────┐  ┌────────────────────┐  ┌──────────────────┐   │
│   │  Local Models    │  │  HuggingFace Hub   │  │  Cloud APIs      │   │
│   │  (PyTorch)       │  │  (Inference EP)    │  │  (Fallback only) │   │
│   └──────────────────┘  └────────────────────┘  └──────────────────┘   │
│                                                                          │
│   Model Registry | Prompt Store | Evaluation Framework | Fine-tuning    │
└──────────────────────────────────────────────────────────────────────────┘
```

---

## 1.3 Layer-by-Layer Explanation

### Layer 1 — Client Layer

**What it is:** Flutter applications (mobile + web).

**Why it exists:** A unified cross-platform client reduces code duplication while delivering native performance.

**Responsibilities:**
- Render the UI and manage local state (using BLoC or Riverpod)
- Maintain a local offline-first message cache (SQLite / Isar)
- Handle WebSocket connection lifecycle (reconnect, heartbeat)
- Securely store tokens using platform-native secure storage (Keychain / Keystore)
- Receive and display push notifications

**Boundaries:**
- The client **never** calls AI engines directly
- The client **never** stores raw user credentials
- All API calls go through the API Gateway — no direct service-to-client connections
- The client trusts no server response without TLS certificate pinning

---

### Layer 2 — API Gateway

**What it is:** The single entry point for all client traffic. A Node.js/TypeScript service.

**Why it exists:** A single, hardened ingress point is far safer and more manageable than exposing individual services. It enforces cross-cutting concerns uniformly — you write rate limiting once, not in every service.

**Responsibilities:**
- TLS 1.3 termination
- JWT validation (signature, expiry, claims)
- Request routing to downstream services
- Rate limiting (per-user, per-IP, per-endpoint)
- Payload validation (schema enforcement before downstream)
- Request ID injection (`X-Request-ID`) for distributed tracing
- WebSocket upgrade and proxy
- CORS policy enforcement
- API version routing (`/v1/`, `/v2/`)
- Health check aggregation endpoint

**Why NOT a 3rd-party API gateway (Kong, AWS API Gateway)?**
Custom Node.js gives us full control, zero vendor lock-in, and the ability to embed business logic (e.g., plan-based rate limits). We can always migrate to Kong later — the interface stays the same.

---

### Layer 3 — AI Orchestrator

**What it is:** The brain of the platform. A FastAPI/Python service that decides *which* engine processes *which* part of a request.

**Why it exists:** Without an orchestrator, every client change requires changing multiple engines. The orchestrator is the stable contract between client intent and AI execution.

**Responsibilities:**
- Parse incoming intent from the API Gateway
- Assemble conversation context from the Memory Engine
- Select the appropriate AI engine(s) for the request
- Fan out to multiple engines in parallel when required
- Merge, rank, and validate engine responses
- Track per-request cost (token usage, latency, model used)
- Implement fallback chains (Engine A → Engine B → Cloud API)
- Enforce engine SLAs (timeout, retry, circuit break)

**Why FastAPI?** Python is where AI tooling lives. FastAPI delivers async performance comparable to Node.js while staying in the same language ecosystem as PyTorch, HuggingFace, and LangChain.

---

### Layer 4 — AI Engines

**What they are:** Independently deployable, single-purpose AI services.

**Why they exist as separate services:**
- Each engine scales independently (Chat Engine may need 10x more compute than Tone Engine)
- Engines can be replaced, upgraded, or rolled back without touching others
- Plug-and-play: adding a new engine requires zero changes to existing engines
- Different engines can run different model types (LLM vs. classifier vs. seq2seq)

**Communication:** Engines communicate with the Orchestrator via internal HTTP (gRPC is a future upgrade path). They never communicate with each other.

---

### Layer 5 — Memory Engine

**Why it's a separate layer:** Memory is fundamentally different from inference. It reads, writes, and retrieves from storage. Mixing it into an inference engine would create a stateful service that's hard to scale.

**Responsibilities:**
- Maintain a sliding window of conversation context (short-term memory)
- Store significant facts to long-term memory (PostgreSQL)
- Generate and store embeddings for semantic retrieval (pgvector)
- Retrieve relevant long-term memories for context injection
- Prune and summarize old context to stay within model token limits

---

### Layer 6 — Data Layer

| Store | Purpose | Access Pattern |
|---|---|---|
| **PostgreSQL** | Source of truth for all relational data | Async reads/writes, migrations, ACID transactions |
| **Redis** | Hot cache, session store, rate limit counters, real-time pub/sub | Key-value, expiring TTLs, pub/sub channels |
| **pgvector** | Vector embeddings for semantic memory search | ANN queries via HNSW index |
| **Object Storage** (S3-compatible) | Media files, model artifacts, backups | Presigned URL uploads, CDN delivery |

---

### Layer 7 — AI Models Layer

**What it is:** The lowest layer. The actual inference infrastructure.

**Why it's separate from the engines:** Engines are *business logic*. Models are *compute resources*. An engine can swap from one model to another without the API changing.

**Components:**
- **Local PyTorch models** — Primary inference, lowest latency, zero API cost
- **HuggingFace Inference Endpoints** — Scalable inference for models too large to self-host
- **Cloud APIs** (OpenAI, Anthropic, Gemini) — **Fallback only**. Never primary. The goal is independence.
- **Model Registry** — Tracks model versions, performance benchmarks, and deployment status
- **Prompt Store** — Versioned prompt templates, separate from code

---

## 1.4 Data Flow — Complete Request Lifecycle

```
1. User sends message in Flutter app
   ↓
2. App encrypts payload, attaches JWT, sends to API Gateway over TLS 1.3
   ↓
3. API Gateway: validates JWT → checks rate limit → validates schema →
   injects X-Request-ID → routes to AI Orchestrator
   ↓
4. AI Orchestrator: parses intent → calls Memory Engine for context →
   assembles prompt → selects engine(s) → dispatches requests
   ↓
5. Engine(s) execute: load prompt template → call Model Router →
   Model Router selects local model or HF endpoint →
   run inference → return structured response
   ↓
6. AI Orchestrator: receives engine response(s) → merges → validates →
   persists to DB via Memory Engine → returns to API Gateway
   ↓
7. API Gateway: wraps in standard response envelope →
   returns to Flutter client
   ↓
8. Flutter client: renders message → updates local cache
```

**For real-time (streaming) responses:** Steps 5-7 use Server-Sent Events (SSE) or WebSocket streaming. The Orchestrator pushes tokens as they're generated.

---

# 2. Repository Structure

## 2.1 Monorepo Strategy

**Decision: Monorepo with Turborepo (JS) + Pants/uv (Python).**

**Why monorepo over polyrepo?**
- Atomic commits across service boundaries (change API contract + implementation in one PR)
- Shared packages for TypeScript types, Python schemas, error codes — single source of truth
- Unified CI/CD pipeline reduces infrastructure overhead
- Easier onboarding — one `git clone` gives you everything
- Cross-service refactoring is trivial

**Why not a pure monorepo tool like Nx?**
We span two languages (TypeScript + Python). Turborepo handles JS; Python services use `uv` workspaces. Each is the best tool for its language.

---

## 2.2 Complete Repository Tree

```
talksy/
│
├── apps/                          # End-user applications (deployable artifacts)
│   ├── mobile/                    # Flutter mobile (iOS + Android)
│   │   ├── lib/
│   │   │   ├── core/              # App-wide utilities, theme, routing
│   │   │   ├── features/          # Feature-sliced architecture
│   │   │   │   ├── auth/
│   │   │   │   ├── chat/
│   │   │   │   └── settings/
│   │   │   └── main.dart
│   │   ├── test/
│   │   └── pubspec.yaml
│   │
│   └── web/                       # Flutter Web (PWA)
│       └── (same structure as mobile/)
│
├── services/                      # Backend microservices
│   │
│   ├── api-gateway/               # Node.js / TypeScript — public edge
│   │   ├── src/
│   │   │   ├── config/            # Environment, constants
│   │   │   ├── middleware/        # Auth, rate limit, request ID, CORS
│   │   │   ├── routes/            # Route definitions per version
│   │   │   │   ├── v1/
│   │   │   │   └── v2/
│   │   │   ├── plugins/           # Fastify plugins (or Express middleware)
│   │   │   ├── validators/        # Zod schemas for all request bodies
│   │   │   ├── proxy/             # Service proxying logic
│   │   │   ├── health/            # Health check handlers
│   │   │   └── index.ts
│   │   ├── tests/
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── tsconfig.json
│   │
│   ├── auth-service/              # Node.js / TypeScript — identity
│   │   ├── src/
│   │   │   ├── config/
│   │   │   ├── controllers/       # HTTP handlers (thin, no logic)
│   │   │   ├── services/          # Business logic (AuthService, TokenService)
│   │   │   ├── repositories/      # DB access layer (UserRepo, SessionRepo)
│   │   │   ├── models/            # TypeScript interfaces / DTOs
│   │   │   ├── middleware/
│   │   │   ├── utils/             # Crypto helpers, validators
│   │   │   └── index.ts
│   │   ├── tests/
│   │   ├── Dockerfile
│   │   └── package.json
│   │
│   ├── notification-service/      # Node.js / TypeScript — push & email
│   │   ├── src/
│   │   │   ├── config/
│   │   │   ├── providers/         # FCM, APNS, SMTP adapters
│   │   │   ├── services/
│   │   │   ├── queues/            # Bull/BullMQ job definitions
│   │   │   ├── templates/         # Email/push message templates
│   │   │   └── index.ts
│   │   ├── Dockerfile
│   │   └── package.json
│   │
│   ├── analytics-service/         # Node.js / TypeScript — telemetry
│   │   ├── src/
│   │   │   ├── config/
│   │   │   ├── collectors/        # Event ingestion handlers
│   │   │   ├── aggregators/       # Metric aggregation pipelines
│   │   │   ├── exporters/         # Export to data warehouse
│   │   │   └── index.ts
│   │   ├── Dockerfile
│   │   └── package.json
│   │
│   ├── ai-orchestrator/           # FastAPI / Python — AI routing brain
│   │   ├── app/
│   │   │   ├── api/               # FastAPI routers (v1/, v2/)
│   │   │   ├── core/              # Config, lifespan, exceptions
│   │   │   ├── services/          # Orchestration logic
│   │   │   │   ├── engine_selector.py
│   │   │   │   ├── context_assembler.py
│   │   │   │   ├── response_merger.py
│   │   │   │   └── cost_tracker.py
│   │   │   ├── schemas/           # Pydantic request/response models
│   │   │   ├── clients/           # HTTP clients for each engine
│   │   │   └── main.py
│   │   ├── tests/
│   │   ├── Dockerfile
│   │   └── pyproject.toml
│   │
│   ├── chat-engine/               # FastAPI / Python
│   │   ├── app/
│   │   │   ├── api/
│   │   │   ├── core/
│   │   │   ├── services/
│   │   │   │   ├── inference.py   # Model inference logic
│   │   │   │   ├── prompt_builder.py
│   │   │   │   └── stream_handler.py
│   │   │   ├── models/            # Model loading & management
│   │   │   └── schemas/
│   │   ├── tests/
│   │   ├── Dockerfile
│   │   └── pyproject.toml
│   │
│   ├── tone-engine/               # FastAPI / Python — tone analysis/rewrite
│   │   └── (same structure as chat-engine/)
│   │
│   ├── memory-engine/             # FastAPI / Python — RAG + context
│   │   ├── app/
│   │   │   ├── api/
│   │   │   ├── core/
│   │   │   ├── services/
│   │   │   │   ├── short_term.py  # Sliding window manager
│   │   │   │   ├── long_term.py   # PG persistence
│   │   │   │   ├── embeddings.py  # Embedding generation
│   │   │   │   └── retriever.py   # pgvector semantic search
│   │   │   └── schemas/
│   │   └── (same structure)
│   │
│   └── translation-engine/        # FastAPI / Python — multilingual
│       └── (same structure as chat-engine/)
│
├── packages/                      # Shared libraries (not deployable alone)
│   │
│   ├── ts-types/                  # Shared TypeScript interfaces & DTOs
│   │   ├── src/
│   │   │   ├── api/               # Request/Response types
│   │   │   ├── models/            # Domain model types
│   │   │   └── errors/            # Error code enums
│   │   └── package.json
│   │
│   ├── ts-utils/                  # Shared TypeScript utilities
│   │   ├── src/
│   │   │   ├── logger/            # Winston/Pino logger factory
│   │   │   ├── validator/         # Zod helpers
│   │   │   ├── crypto/            # Hashing, encryption utilities
│   │   │   └── errors/            # Base error classes
│   │   └── package.json
│   │
│   ├── py-schemas/                # Shared Pydantic schemas (Python)
│   │   ├── talksy_schemas/
│   │   │   ├── api.py             # Common API models
│   │   │   ├── ai.py              # AI request/response models
│   │   │   └── errors.py          # Error codes
│   │   └── pyproject.toml
│   │
│   └── py-utils/                  # Shared Python utilities
│       ├── talksy_utils/
│       │   ├── logger.py          # Structured logging factory
│       │   ├── http_client.py     # Shared async HTTP client
│       │   └── tracing.py         # OpenTelemetry helpers
│       └── pyproject.toml
│
├── ai/                            # AI platform — models, prompts, training
│   │
│   ├── models/                    # Model definitions and configs
│   │   ├── registry/              # Model registry YAML files
│   │   │   ├── chat-v1.yaml
│   │   │   └── tone-v1.yaml
│   │   └── configs/               # Model hyperparameter configs
│   │
│   ├── prompts/                   # Versioned prompt templates
│   │   ├── chat/
│   │   │   ├── v1/
│   │   │   │   ├── system.txt
│   │   │   │   └── user.txt
│   │   │   └── v2/
│   │   ├── tone/
│   │   ├── memory/
│   │   └── translation/
│   │
│   ├── training/                  # Fine-tuning pipelines
│   │   ├── datasets/              # Dataset preparation scripts
│   │   ├── scripts/               # Training launcher scripts
│   │   └── configs/               # Training hyperparameters (YAML)
│   │
│   ├── evaluation/                # Model evaluation framework
│   │   ├── benchmarks/            # Benchmark datasets
│   │   ├── metrics/               # Custom metric implementations
│   │   └── reports/               # Evaluation report outputs (gitignored)
│   │
│   └── notebooks/                 # Research & experimentation (Jupyter)
│       └── experiments/
│
├── databases/                     # All database concerns
│   │
│   ├── migrations/                # Ordered SQL migration files
│   │   ├── postgresql/
│   │   │   ├── 0001_init.sql
│   │   │   └── 0002_add_pgvector.sql
│   │   └── redis/                 # Redis config / seed scripts
│   │
│   ├── seeds/                     # Development seed data
│   │
│   └── schemas/                   # Schema documentation (ERDs)
│       └── erd.md
│
├── infrastructure/                # All infrastructure-as-code
│   │
│   ├── docker/                    # Shared Dockerfiles and compose files
│   │   ├── docker-compose.yml         # Full local development stack
│   │   ├── docker-compose.test.yml    # CI/CD test environment
│   │   └── base-images/           # Custom base images
│   │
│   ├── kubernetes/                # K8s manifests (future)
│   │   ├── base/
│   │   ├── overlays/
│   │   │   ├── development/
│   │   │   ├── staging/
│   │   │   └── production/
│   │   └── helm/
│   │
│   ├── nginx/                     # NGINX config (SSL, proxy)
│   │
│   └── scripts/                   # DevOps helper scripts
│       ├── setup.sh               # Developer environment bootstrap
│       ├── migrate.sh             # Run database migrations
│       └── seed.sh                # Seed development data
│
├── docs/                          # All project documentation
│   ├── architecture/
│   ├── api/
│   ├── database/
│   ├── ai/
│   ├── deployment/
│   ├── adr/                       # Architecture Decision Records
│   └── onboarding/
│
├── tests/                         # Cross-service integration & E2E tests
│   ├── integration/
│   ├── e2e/
│   └── load/                      # k6 / Locust load test scripts
│
├── .github/                       # GitHub configuration
│   ├── workflows/                 # GitHub Actions CI/CD pipelines
│   │   ├── ci.yml                 # Runs on every PR
│   │   ├── cd-staging.yml         # Deploy to staging on main merge
│   │   └── cd-production.yml      # Deploy to production (manual approval)
│   ├── PULL_REQUEST_TEMPLATE.md
│   ├── ISSUE_TEMPLATE/
│   │   ├── bug_report.md
│   │   └── feature_request.md
│   └── CODEOWNERS
│
├── .env.example                   # Template for all environment variables
├── turbo.json                     # Turborepo pipeline config
├── package.json                   # Root workspace package.json
├── pyproject.toml                 # Root Python workspace config
└── README.md
```

---

# 3. Engineering Standards

## 3.1 Naming Conventions

### TypeScript / Node.js

| Construct | Convention | Example |
|---|---|---|
| Files | `kebab-case` | `auth-service.ts`, `rate-limiter.ts` |
| Classes | `PascalCase` | `AuthService`, `TokenRepository` |
| Interfaces | `PascalCase` prefixed with `I` | `IUser`, `ITokenPayload` |
| Types | `PascalCase` | `ApiResponse<T>`, `UserId` |
| Functions | `camelCase` | `validateToken()`, `hashPassword()` |
| Variables | `camelCase` | `userId`, `requestBody` |
| Constants | `SCREAMING_SNAKE_CASE` | `MAX_RETRY_COUNT`, `JWT_EXPIRY_SECONDS` |
| Enums | `PascalCase` members | `ErrorCode.UNAUTHORIZED` |
| Environment vars | `SCREAMING_SNAKE_CASE` | `DATABASE_URL`, `REDIS_HOST` |

### Python / FastAPI

| Construct | Convention | Example |
|---|---|---|
| Files / modules | `snake_case` | `engine_selector.py`, `prompt_builder.py` |
| Classes | `PascalCase` | `EngineSelector`, `MemoryService` |
| Functions / methods | `snake_case` | `select_engine()`, `build_prompt()` |
| Variables | `snake_case` | `user_id`, `request_body` |
| Constants | `SCREAMING_SNAKE_CASE` | `MAX_CONTEXT_TOKENS = 4096` |
| Pydantic models | `PascalCase` | `ChatRequest`, `OrchestratorResponse` |
| Type aliases | `PascalCase` | `UserId = str` |

### API Endpoints

- All lowercase, hyphenated: `/api/v1/chat-messages`
- Nouns, not verbs: `/users` not `/getUsers`
- Plural nouns for collections: `/messages`, `/conversations`
- Nested resources show relationship: `/conversations/{id}/messages`
- Actions that don't map to CRUD: POST to `/auth/refresh`, `/ai/tone-check`

---

## 3.2 Branch Strategy

**Model: GitHub Flow + Environment Branches**

```
main ──────────────────────────────────────────────► (always deployable to staging)
  └─ feature/chat-engine-streaming
  └─ fix/memory-context-overflow
  └─ chore/update-dependencies
  └─ docs/api-v2-specification

staging ◄── auto-deployed from main on merge
production ◄── promoted from staging (manual approval gate)
```

**Branch naming rules:**

| Prefix | Use Case | Example |
|---|---|---|
| `feature/` | New functionality | `feature/tone-engine-v2` |
| `fix/` | Bug fixes | `fix/jwt-expiry-race-condition` |
| `hotfix/` | Critical production fixes | `hotfix/memory-leak-in-chat-stream` |
| `chore/` | Tooling, deps, CI | `chore/upgrade-fastapi-0.115` |
| `docs/` | Documentation only | `docs/memory-engine-architecture` |
| `experiment/` | Exploratory / throwaway | `experiment/llama3-tone-benchmark` |

**Rules:**
- `main` and `production` are protected — no direct pushes
- All changes via Pull Requests
- Minimum 1 reviewer for `fix/`, `chore/`; minimum 2 reviewers for `feature/`
- CI must be green before merge
- Delete branch after merge

---

## 3.3 Commit Message Format

**Standard: Conventional Commits (enforced via commitlint)**

```
<type>(<scope>): <short summary>

[optional body — explain WHY, not WHAT]

[optional footer: BREAKING CHANGE: ..., Closes #123]
```

**Types:**

| Type | When to Use |
|---|---|
| `feat` | New feature |
| `fix` | Bug fix |
| `docs` | Documentation only |
| `style` | Formatting, no logic change |
| `refactor` | Code restructure, no feature/fix |
| `perf` | Performance improvement |
| `test` | Adding or fixing tests |
| `chore` | Dependency updates, tooling |
| `ci` | CI/CD pipeline changes |
| `revert` | Reverting a commit |

**Scope examples:** `chat-engine`, `api-gateway`, `auth`, `memory`, `orchestrator`, `infra`

**Examples:**
```
feat(chat-engine): add streaming response support via SSE
fix(memory-engine): prevent context overflow above 4096 tokens
chore(api-gateway): upgrade fastify from 4.x to 5.x
feat(orchestrator): implement model fallback chain

BREAKING CHANGE: Orchestrator v2 response schema removes `raw_tokens` field.
Closes #47
```

---

## 3.4 Environment Variables

**Strategy: Layered environment configuration**

```
.env.example        ← committed — template with ALL keys, no real values
.env.local          ← gitignored — developer local overrides
.env.test           ← gitignored — test environment values
.env.staging        ← managed by CI/CD secrets — never committed
.env.production     ← managed by CI/CD secrets — never committed
```

**Naming convention:** `SERVICE_SUBSYSTEM_VARIABLE`
```
POSTGRES_HOST
POSTGRES_PORT
POSTGRES_DB_NAME
REDIS_HOST
REDIS_PORT
JWT_SECRET_KEY
JWT_ACCESS_EXPIRY_SECONDS
CHAT_ENGINE_BASE_URL
HUGGINGFACE_API_TOKEN
```

**Validation:** All services validate environment variables at startup using:
- TypeScript: `zod` schema parsing (`z.object({ POSTGRES_HOST: z.string().min(1) })`)
- Python: `pydantic-settings` `BaseSettings` class with validators

**Rule:** Services crash-fast if required env vars are missing. Silent defaults for secrets are forbidden.

---

## 3.5 Secrets Management

**Current (MVP):** GitHub Actions Secrets + `.env` on servers via SSH deploy scripts.

**Production target:** HashiCorp Vault or AWS Secrets Manager.

**Rules:**
- Secrets are never committed to Git. Ever. No exceptions.
- `.env.example` has placeholder values: `JWT_SECRET_KEY=REPLACE_ME_IN_SECRETS_MANAGER`
- Secrets are rotated every 90 days
- Each service gets only the secrets it needs (least privilege)
- Database passwords are unique per service (separate DB users with granular permissions)
- Pre-commit hook via `gitleaks` scans every commit for accidentally committed secrets

---

## 3.6 Configuration Management

**Separation principle:**
- **Secrets** → Secret manager (JWT keys, API tokens, DB passwords)
- **Environment-specific config** → Environment variables (URLs, ports, feature flags)
- **Application config** → YAML/JSON files in `services/<name>/config/` (non-sensitive defaults)
- **AI config** → `ai/models/registry/*.yaml` and `ai/prompts/` (versioned with code)

---

## 3.7 API Versioning

- URL path versioning: `/api/v1/...`, `/api/v2/...`
- Versions are **additive** — v2 extends v1, never replaces it abruptly
- A version is deprecated with a minimum 90-day sunset period
- Deprecation communicated via `Deprecation` and `Sunset` HTTP headers
- Breaking changes always bump the major version

---

## 3.8 Error Handling

**Principle:** Errors are first-class citizens. They are typed, structured, and informative — never `500 Something went wrong`.

**TypeScript pattern:**
```typescript
// Custom error hierarchy
class TalksyError extends Error {
  constructor(
    public code: ErrorCode,
    public message: string,
    public httpStatus: number,
    public details?: unknown
  ) { super(message); }
}

class AuthenticationError extends TalksyError { ... }
class ValidationError extends TalksyError { ... }
class AIEngineError extends TalksyError { ... }
```

**Python pattern:**
```python
class TalksyException(Exception):
    def __init__(self, code: str, message: str, status_code: int, details: dict = None):
        ...

class AIEngineTimeoutError(TalksyException): ...
class ContextOverflowError(TalksyException): ...
```

**Rules:**
- Never expose internal stack traces to clients
- Always log full stack traces server-side with request ID
- Use error codes (not just HTTP status) for client-side handling
- Distinguish between client errors (4xx) and server errors (5xx) strictly

---

## 3.9 Logging

**Format:** Structured JSON logs — machine-readable, not plain text.

**Required fields on every log line:**
```json
{
  "timestamp": "2026-06-30T08:41:00.000Z",
  "level": "info",
  "service": "chat-engine",
  "requestId": "req_01j2k3m4n5",
  "userId": "usr_abc123",
  "message": "Inference completed",
  "durationMs": 342,
  "model": "llama3-8b-instruct",
  "tokens": { "input": 512, "output": 128 }
}
```

**Log levels:**
- `error` — Service-impacting failures requiring immediate attention
- `warn` — Degraded behavior (fallback used, retry occurred)
- `info` — Normal operational events (request received, response sent)
- `debug` — Verbose diagnostic info (disabled in production)

**Rules:**
- Never log PII (user message content, email addresses, tokens) to application logs
- Log IDs, not data
- Logs are shipped to a central collector (Loki + Grafana stack, or CloudWatch)

---

## 3.10 Testing Strategy

| Level | Tool (TS) | Tool (Python) | What's Tested | Coverage Target |
|---|---|---|---|---|
| **Unit** | Vitest | pytest | Single functions, no I/O | > 80% |
| **Integration** | Supertest | pytest + httpx | Service internals with real DB | > 70% |
| **Contract** | Pact | Pact | Service-to-service API contracts | 100% of inter-service APIs |
| **E2E** | Playwright | — | Full user journeys | Critical paths only |
| **Load** | k6 | Locust | Performance under traffic | Pre-release gate |
| **AI Eval** | Custom | pytest + custom | Model quality metrics | Per-engine benchmark |

**CI requirement:** Unit + Integration + Contract tests run on every PR. E2E runs on staging deploy.

---

## 3.11 Code Review Checklist

**Every PR must confirm:**

```
Architecture
□ Does this PR respect service boundaries?
□ Does it add any inappropriate cross-service dependencies?
□ Is any business logic accidentally placed in controllers/routes?

Security
□ Are all inputs validated before processing?
□ Are secrets handled correctly (not logged, not hardcoded)?
□ Does this PR introduce any new permissions or elevated access?

Testing
□ Are there unit tests covering the happy path?
□ Are there tests covering edge cases and error paths?
□ Do existing tests still pass?

Observability
□ Are meaningful log lines added?
□ Are errors properly caught and classified?
□ Is the new code traceable with the existing request ID system?

Quality
□ Does the code follow our naming conventions?
□ Are there any TODO comments that should be tracked as issues?
□ Is the PR description clear and linked to an issue?
```

---

## 3.12 Definition of Done

A feature is **Done** when:

1. ✅ Code is merged to `main` and CI passes
2. ✅ Unit tests pass with > 80% coverage on new code
3. ✅ Integration tests pass
4. ✅ API contract is documented and versioned
5. ✅ Environment variables added to `.env.example`
6. ✅ Relevant documentation updated
7. ✅ No critical or high security vulnerabilities (Snyk/Trivy scan clean)
8. ✅ Deployed to staging and smoke tested
9. ✅ Health check endpoint returns healthy
10. ✅ Product owner has accepted the feature on staging

---

# 4. Service Architecture

## 4.1 API Gateway

| | |
|---|---|
| **Language** | Node.js / TypeScript |
| **Framework** | Fastify (preferred over Express for 2x throughput) |
| **Purpose** | Single ingress point for all client traffic |

**Responsibilities:**
- Terminate TLS, enforce HTTPS
- Validate JWTs (signature, claims, expiry) — delegate to Auth Service for session validation
- Route requests to appropriate downstream service
- Enforce rate limits (in-memory + Redis for distributed state)
- Validate and sanitize all incoming payloads (Zod schemas)
- Inject `X-Request-ID` (UUID v4) on every request
- Proxy WebSocket connections for real-time chat streaming
- Aggregate health checks from all services
- Return standardized error responses for auth, rate limit, and validation failures

**Dependencies:** Redis (rate limiting), Auth Service (token introspection), all downstream services

**Public API:** `:443/api/v1/*` — all routes are proxied, not implemented here

**Scalability:** Stateless — scale horizontally. Rate limit state in Redis. No DB connection.

**Future extensibility:** Add a plugin system for per-route middleware (e.g., plan-based rate limits, feature flags). CODEOWNERS file ensures no one adds business logic here.

---

## 4.2 Auth Service

| | |
|---|---|
| **Language** | Node.js / TypeScript |
| **Framework** | Fastify |
| **Database** | PostgreSQL (users, sessions), Redis (refresh token store, blacklist) |

**Responsibilities:**
- User registration (email + password, OAuth)
- Password hashing (Argon2id — not bcrypt)
- JWT issuance (short-lived access tokens: 15 min)
- Refresh token issuance (long-lived, rotatable: 30 days)
- OAuth 2.0 / OIDC flow (Google, Apple)
- Session management and device tracking
- Token revocation and blacklisting (Redis)
- MFA (TOTP) — Phase 2
- Account lockout after failed attempts

**Token Strategy:**
```
Access Token:  JWT, 15-minute expiry, signed RS256 private key
               Contains: { sub, email, roles, device_id, iat, exp }

Refresh Token: Opaque random string (32 bytes), stored as hash in Redis
               Rotated on every use (refresh token rotation)
               Invalidated on logout/suspicious activity
```

**Public APIs:**
```
POST /v1/auth/register
POST /v1/auth/login
POST /v1/auth/refresh
POST /v1/auth/logout
POST /v1/auth/oauth/google/callback
GET  /v1/auth/me
POST /v1/auth/verify-email
POST /v1/auth/forgot-password
POST /v1/auth/reset-password
```

**Scalability:** Stateless JWT validation happens at the API Gateway. The Auth Service is only called for login, registration, token refresh, and revocation — infrequent, cacheable operations.

---

## 4.3 AI Orchestrator

| | |
|---|---|
| **Language** | Python |
| **Framework** | FastAPI |
| **Purpose** | The central brain for AI request routing and response management |

**Responsibilities:**
- Receive structured AI requests from the API Gateway
- Retrieve conversation context from the Memory Engine
- Determine which engine(s) to invoke for a given request (rule-based + configurable)
- Dispatch requests to engine(s) in parallel or sequentially
- Implement fallback chains with circuit breakers
- Merge and rank multi-engine responses
- Track token usage and cost per request
- Stream responses back via SSE when requested
- Enforce per-engine SLAs (timeouts, retries)

**Engine Selection Logic:**
```
Request arrives
    ↓
Intent classification (lightweight, local classifier)
    ↓
Is translation needed?    → dispatch to Translation Engine
Is tone check requested?  → dispatch to Tone Engine (parallel with Chat)
Is memory lookup needed?  → dispatch to Memory Engine (always, before Chat)
    ↓
Dispatch to Chat Engine with assembled context
    ↓
Post-process → log → return
```

**Dependencies:** All AI Engines, Memory Engine, Redis (circuit breaker state), PostgreSQL (cost log)

**Public APIs (internal — not client-facing):**
```
POST /v1/orchestrate          — Standard request
POST /v1/orchestrate/stream   — SSE streaming request
GET  /v1/engines/status       — Health of all engines
GET  /v1/cost/summary         — Token cost aggregation
```

**Scalability:** Stateless. Can be scaled horizontally. Circuit breaker state in Redis.

**Future extensibility:** New engines self-register via config. The `EngineSelector` reads from a YAML registry — adding a new engine requires zero code changes in the Orchestrator.

---

## 4.4 Chat Engine

| | |
|---|---|
| **Language** | Python |
| **Framework** | FastAPI |
| **Purpose** | Core conversational AI — generates chat responses |

**Responsibilities:**
- Accept assembled prompts from the Orchestrator
- Load the appropriate model via the Model Router
- Run inference (streaming or batch)
- Handle multi-turn conversation formatting
- Return structured response with token counts and latency metrics

**Internal Modules:**
- `inference.py` — Model inference logic, streaming token iterator
- `prompt_builder.py` — Assembles system + context + user message into model-specific format
- `stream_handler.py` — SSE streaming response management
- `model_loader.py` — Lazy model loading, VRAM management

**Public API (internal):**
```
POST /v1/chat/complete     — Blocking completion
POST /v1/chat/stream       — SSE streaming completion
GET  /v1/health
```

**Scalability:** Stateless. Scales based on GPU availability. Multiple instances share no state.

---

## 4.5 Tone Engine

**Purpose:** Analyze the emotional tone of a message and optionally rewrite it to a desired tone (e.g., "make this sound more professional", "soften this message").

**Responsibilities:**
- Classify message tone (positive, negative, aggressive, formal, casual, etc.)
- Rewrite messages to a target tone on request
- Return confidence scores for each detected tone

**Model Strategy:** A fine-tuned, lightweight classification model (DistilBERT or similar) for tone detection. A generative model (distilled) for rewriting. Keeps latency < 200ms.

**Public API (internal):**
```
POST /v1/tone/analyze    — Returns tone classification
POST /v1/tone/rewrite    — Returns tone-adjusted message
GET  /v1/health
```

---

## 4.6 Memory Engine

**Purpose:** The persistence and retrieval layer for conversational context. Makes Talksy contextually aware across sessions.

**Responsibilities:**
- Manage a sliding window of recent messages (short-term memory)
- Persist conversation summaries and key facts to PostgreSQL (long-term memory)
- Generate embeddings for message content and store in pgvector
- Perform semantic similarity search to retrieve relevant past context
- Prune and summarize context when approaching token limits
- Provide assembled context package to the Orchestrator on demand

**Memory Architecture:**
```
Short-term: Last N messages (Redis, fast, ephemeral)
Long-term:  Summarized facts + embeddings (PostgreSQL + pgvector, persistent)
Retrieval:  Top-K semantic search from pgvector on every request
Assembly:   Short-term window + retrieved long-term context = context package
```

**Public API (internal):**
```
POST /v1/memory/context      — Get assembled context for a conversation
POST /v1/memory/store        — Persist new message to memory
POST /v1/memory/summarize    — Trigger context summarization
DELETE /v1/memory/{conv_id}  — Clear memory for a conversation
GET  /v1/health
```

---

## 4.7 Translation Engine

**Purpose:** Detect and translate message content between languages, enabling global reach.

**Responsibilities:**
- Detect source language
- Translate text to target language
- Support real-time streaming translation (character-by-character output)
- Track supported language pairs

**Model Strategy:** NLLB-200 (Meta's No Language Left Behind) — supports 200 languages, fully open-weight, runs locally.

**Public API (internal):**
```
POST /v1/translate           — Translate text
POST /v1/translate/detect    — Detect language only
GET  /v1/translate/languages — List supported language pairs
GET  /v1/health
```

---

## 4.8 Notification Service

**Purpose:** Reliable, multi-channel notification delivery.

**Responsibilities:**
- Deliver push notifications (FCM for Android, APNS for iOS)
- Send transactional emails (welcome, password reset, verification)
- Queue and retry failed notifications
- Manage user notification preferences
- Rate limit notifications per user

**Architecture:** Event-driven. Other services publish events (e.g., `user.message.received`) to a queue (Redis Streams or BullMQ). The Notification Service consumes events and dispatches notifications. Decoupled — no direct service-to-service calls for notifications.

---

## 4.9 Analytics Service

**Purpose:** Internal telemetry — not product analytics for users, but engineering metrics for the platform.

**Responsibilities:**
- Ingest usage events (requests, errors, latency, token costs)
- Aggregate metrics for dashboards
- Export data for business intelligence
- Track per-engine performance benchmarks
- Monitor cost trends

**Architecture:** Event-driven ingestion (lightweight event bus). Writes to a time-series store (PostgreSQL with TimescaleDB extension, or a dedicated TSDB like InfluxDB in later phases).

---

# 5. API Design

## 5.1 REST API Conventions

All public APIs follow REST semantics with pragmatic exceptions for AI operations.

**Base URL:**
```
https://api.talksy.ai/v1/
```

**HTTP Methods:**

| Method | Use Case | Idempotent? |
|---|---|---|
| `GET` | Retrieve resources | Yes |
| `POST` | Create resources, non-idempotent actions | No (unless Idempotency-Key provided) |
| `PUT` | Full resource replacement | Yes |
| `PATCH` | Partial resource update | No (by default) |
| `DELETE` | Remove resources | Yes |

---

## 5.2 Standard Response Envelope

**Success:**
```json
{
  "success": true,
  "data": { ... },
  "meta": {
    "requestId": "req_01j2k3m4n5",
    "timestamp": "2026-06-30T08:41:00.000Z",
    "version": "v1"
  },
  "pagination": {
    "page": 1,
    "perPage": 20,
    "total": 143,
    "hasNext": true,
    "hasPrev": false
  }
}
```

**Error:**
```json
{
  "success": false,
  "error": {
    "code": "RATE_LIMIT_EXCEEDED",
    "message": "You have exceeded the request limit. Retry after 60 seconds.",
    "details": {
      "limit": 100,
      "window": "60s",
      "retryAfter": 60
    }
  },
  "meta": {
    "requestId": "req_01j2k3m4n5",
    "timestamp": "2026-06-30T08:41:00.000Z"
  }
}
```

**Error Code Taxonomy:**

| HTTP Status | Code Prefix | Examples |
|---|---|---|
| 400 | `VALIDATION_*` | `VALIDATION_MISSING_FIELD`, `VALIDATION_INVALID_FORMAT` |
| 401 | `AUTH_*` | `AUTH_TOKEN_EXPIRED`, `AUTH_TOKEN_INVALID` |
| 403 | `PERMISSION_*` | `PERMISSION_DENIED`, `PERMISSION_PLAN_LIMIT` |
| 404 | `NOT_FOUND_*` | `NOT_FOUND_CONVERSATION`, `NOT_FOUND_USER` |
| 409 | `CONFLICT_*` | `CONFLICT_EMAIL_EXISTS` |
| 422 | `SEMANTIC_*` | `SEMANTIC_INVALID_LANGUAGE_PAIR` |
| 429 | `RATE_LIMIT_*` | `RATE_LIMIT_EXCEEDED`, `RATE_LIMIT_DAILY_QUOTA` |
| 500 | `SERVER_*` | `SERVER_AI_ENGINE_ERROR`, `SERVER_DATABASE_ERROR` |
| 503 | `UNAVAILABLE_*` | `UNAVAILABLE_AI_ENGINE`, `UNAVAILABLE_MAINTENANCE` |

---

## 5.3 Authentication Flow

```
1. Login → POST /v1/auth/login → { accessToken, refreshToken }
2. Include: Authorization: Bearer <accessToken> on all subsequent requests
3. On 401 AUTH_TOKEN_EXPIRED → POST /v1/auth/refresh → new { accessToken, refreshToken }
4. On logout → POST /v1/auth/logout (blacklists refresh token)
```

**Token lifetimes:**
- Access token: 15 minutes
- Refresh token: 30 days (rolling — reset on use)

---

## 5.4 Rate Limiting

**Tiered rate limiting:**

| Tier | Endpoint Group | Limit |
|---|---|---|
| Global | All endpoints | 1000 req/min per IP |
| Auth | `/v1/auth/*` | 10 req/min per IP |
| AI | `/v1/ai/*` | Plan-based (100/day free, 1000/day paid) |
| Read | GET endpoints | 500 req/min per user |

**Headers returned:**
```
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 47
X-RateLimit-Reset: 1719734400
Retry-After: 60   (only on 429)
```

---

## 5.5 Idempotency

For POST requests that must not be executed twice (payments, message sends):

```
POST /v1/conversations/{id}/messages
Idempotency-Key: <client-generated UUID>
```

The server stores the request hash + response for 24 hours. Duplicate requests with the same key return the cached response immediately.

---

## 5.6 Pagination

**Cursor-based pagination** (preferred for real-time data):
```
GET /v1/conversations/{id}/messages?cursor=msg_xyz&limit=20&direction=before
```

**Offset pagination** (for admin/analytics endpoints):
```
GET /v1/admin/users?page=3&perPage=50
```

---

## 5.7 Validation Rules

- All request bodies validated against Zod (TS) / Pydantic (Python) schemas at the API boundary
- Unknown fields are **stripped** (not rejected) to allow forward compatibility
- Required fields return `VALIDATION_MISSING_FIELD` with the field name in `details`
- String lengths, numeric ranges, enum values — all enforced at schema level

---

# 6. Database Design

## 6.1 PostgreSQL

**Role:** Source of truth for all relational, persistent data.

**Connection strategy:** Connection pooling via PgBouncer (transaction mode). Services never open raw connections to PostgreSQL — all connections go through PgBouncer.

**Logical separation:** Each service domain owns its schema:
```
Schema: auth         → users, sessions, oauth_providers
Schema: messaging    → conversations, messages, participants
Schema: memory       → conversation_summaries, long_term_memories
Schema: analytics    → events, usage_logs
Schema: ai           → model_runs, prompt_logs, cost_ledger
```

**Why schemas over separate databases?** Atomic transactions across domains are possible. Schema-level separation still enforces ownership without the operational overhead of managing 5+ databases.

**Migrations:** Flyway or custom ordered SQL files (`0001_init.sql`, `0002_...`). Migrations are forward-only; rollbacks require a new migration.

**Access pattern:** Every service uses a dedicated PostgreSQL user with permissions limited to its own schema only.

---

## 6.2 Redis

**Role:** High-speed ephemeral store for everything that doesn't need durability.

**Data stored:**

| Key Pattern | Purpose | TTL |
|---|---|---|
| `session:{userId}:{deviceId}` | Session state | 30 days (rolling) |
| `refresh_token:{hash}` | Refresh token store | 30 days |
| `rate_limit:{ip}:{endpoint}` | Rate limit counters | 60 seconds |
| `context:{conversationId}` | Short-term message buffer | 24 hours |
| `circuit:{engineName}` | Circuit breaker state | 30 seconds |
| `cost:{userId}:{date}` | Daily token cost counter | 1 day |

**Pub/Sub channels:**
- `notifications:{userId}` — Real-time notification delivery
- `stream:{conversationId}` — AI streaming token relay

**Redis configuration:** Persistence disabled on the cache instance. A separate Redis instance with AOF persistence for session/token storage (critical data).

---

## 6.3 pgvector

**Role:** Store and query high-dimensional vector embeddings for semantic memory search.

**Embedding model:** `text-embedding-3-small` (OpenAI) for bootstrap; migrate to a local `all-MiniLM-L6-v2` or BGE model for independence.

**Dimension:** 1536 (OpenAI) → 384 (local models)

**Index type:** HNSW (Hierarchical Navigable Small World) — best balance of query speed and recall for ANN search.

**Usage pattern:**
```
1. New message arrives → generate embedding → store in pgvector
2. New request arrives → generate embedding of current message
3. ANN query: top-5 semantically similar past messages
4. Retrieved messages injected into context
```

**Backup:** pgvector is part of PostgreSQL — standard PostgreSQL backup procedures apply.

---

## 6.4 Object Storage

**Role:** Store binary blobs that don't belong in a relational database.

**Stored assets:**

| Asset Type | Usage |
|---|---|
| Media attachments | User-uploaded images, voice notes |
| Model artifacts | Trained model weights, LoRA adapters |
| Export archives | User data exports (GDPR compliance) |
| Backup archives | Database dumps |

**Interface:** S3-compatible API. Use MinIO for local/self-hosted deployment; AWS S3 or Cloudflare R2 for production. Zero code changes required to switch.

**Access pattern:** Services never expose object storage URLs directly. Presigned URLs (15-minute expiry) are generated by the API Gateway and returned to clients.

---

## 6.5 Caching Strategy

```
L1: In-process cache (LRU, per-service, 1,000 entries)
    → Model configurations, static prompt templates
    → TTL: service restart

L2: Redis (distributed, shared)
    → Session data, rate limit counters, short-term context
    → TTL: data-specific (minutes to days)

L3: CDN (Cloudflare)
    → Static assets, presigned media URLs
    → TTL: 1 hour

Cache invalidation: Event-driven — when data changes, publish invalidation event.
Read strategy: Cache-aside (read from cache, on miss read DB and populate cache).
Write strategy: Write-through for critical data (sessions, tokens).
```

---

## 6.6 Backup Strategy

| Store | Method | Frequency | Retention |
|---|---|---|---|
| PostgreSQL | pg_dump to encrypted S3 | Every 6 hours | 30 days |
| PostgreSQL | WAL archiving (PITR) | Continuous | 7 days |
| Redis (persistent instance) | RDB snapshots to S3 | Every 1 hour | 7 days |
| Object Storage | Cross-region replication | Real-time | Indefinite |

**Recovery Time Objective (RTO):** < 1 hour
**Recovery Point Objective (RPO):** < 1 hour

---

# 7. AI Platform Design

## 7.1 Philosophy

> The AI platform is designed with a **zero-lock-in** principle. Every external dependency (model provider, embedding API, evaluation tool) is abstracted behind an interface. Swapping providers requires config changes, not code rewrites.

---

## 7.2 Prompt Management

**Problem:** Prompts hardcoded in application code become unmaintainable and unversioned.

**Solution:** Prompts are first-class versioned artifacts stored in `ai/prompts/`.

**Structure:**
```
ai/prompts/
└── chat/
    ├── v1/
    │   ├── system.txt          # System prompt
    │   ├── context_prefix.txt  # How to inject memory context
    │   └── metadata.yaml       # Author, date, model targets, token estimate
    └── v2/
        └── ...
```

**Prompt template syntax:** Jinja2-style `{{ variable }}` placeholders.

**Prompt loading:** At service startup, prompts are loaded into the in-process L1 cache. Hot-reload is supported (watch for file changes in dev; reload from prompt registry in prod).

**Prompt Registry:** A database table (`ai.prompt_versions`) tracks which prompt version is active for which engine + model combination. This enables A/B testing prompts without deployments.

**Prompt evaluation:** Every prompt change triggers an automated evaluation run (see Section 7.6).

---

## 7.3 Inference Pipeline

```
Request → Prompt Builder → Token Counter → Context Fitter → Model Router
           ↓                                                    ↓
    (Jinja2 render)                              (Select model + provider)
                                                              ↓
                                                        Model Inference
                                                   (local / HF / cloud)
                                                              ↓
                                                   Response Post-Processor
                                                   (validation, filtering)
                                                              ↓
                                                       Return to Orchestrator
```

**Token Counter:** Before dispatching, count estimated prompt tokens. If over the model's context window, invoke the Context Fitter.

**Context Fitter:** Truncation strategy:
1. Remove oldest messages first (preserve system prompt and recent context)
2. Replace old messages with their summaries
3. If still over limit, reject with `CONTEXT_OVERFLOW` error

**Response Post-Processor:**
- Strip model artifacts (e.g., `<|endoftext|>` tokens)
- Safety filter (content moderation, configurable per deployment)
- JSON schema validation (for structured output engines)

---

## 7.4 Model Router

**Purpose:** Abstract the model selection decision so engines don't hard-code model names.

**Selection logic:**
```yaml
# ai/models/registry/chat-v1.yaml
engine: chat
routes:
  - priority: 1
    model: llama3-8b-instruct
    provider: local
    maxTokens: 8192
    condition: "request.tokens < 4096 AND server.vram > 10GB"
  - priority: 2
    model: mistral-7b-instruct
    provider: huggingface_inference
    maxTokens: 32768
    condition: "request.tokens >= 4096"
  - priority: 3
    model: gpt-4o-mini
    provider: openai_api
    maxTokens: 128000
    condition: "FALLBACK"
```

**Fallback chain:** If priority 1 fails (circuit open, timeout), try priority 2, then 3. Client never sees the fallback — it just gets a response.

**Circuit breaker:** Per-model circuit breakers in Redis. If a model fails 5 times in 30 seconds, the circuit opens for 60 seconds. Health checks attempt to restore the circuit.

---

## 7.5 Embeddings

**Embedding generation triggers:**
- Every new user message → generate and store embedding
- Every AI response → generate and store embedding
- On conversation summarization → generate summary embedding

**Embedding pipeline:**
```
Text → Tokenize → Embedding Model → Normalize (L2) → Store (pgvector)
```

**Provider abstraction:**
```python
class EmbeddingProvider(Protocol):
    async def embed(self, texts: list[str]) -> list[list[float]]: ...

class LocalEmbeddingProvider(EmbeddingProvider): ...     # SentenceTransformers
class OpenAIEmbeddingProvider(EmbeddingProvider): ...   # text-embedding-3-small
class HFEmbeddingProvider(EmbeddingProvider): ...       # HuggingFace Inference
```

Configuration selects the provider. Code never changes.

---

## 7.6 Evaluation Framework

**Purpose:** Systematically measure model and prompt quality. Required before any model or prompt goes to production.

**Evaluation types:**

| Type | What's Measured | When Run |
|---|---|---|
| **Factuality** | Does the model answer correctly? | On model upgrade |
| **Tone accuracy** | Does the Tone Engine classify correctly? | On Tone Engine change |
| **Translation quality** | BLEU/COMET scores | On Translation Engine change |
| **Latency** | p50, p95, p99 inference time | Every release |
| **Safety** | Does the model refuse harmful content correctly? | Every release |
| **Regression** | Do known-good responses still pass? | Every PR that touches AI |

**Evaluation pipeline:** Runs as a GitHub Actions job. Failures block deployment.

**Golden dataset:** A curated dataset of inputs and expected outputs in `ai/evaluation/benchmarks/`. This dataset is version-controlled and grows over time.

---

## 7.7 Fine-tuning Pipeline

**When to fine-tune:**
- Base model doesn't follow Talksy's tone/persona consistently
- Specialized domain knowledge needed
- Significant latency improvement available via smaller distilled model

**Pipeline:**
```
Dataset Preparation (ai/training/datasets/)
    ↓ (data cleaning, formatting, deduplication)
Training Config (ai/training/configs/lora-chat-v2.yaml)
    ↓ (LoRA / QLoRA for efficiency)
Training Run (ai/training/scripts/train.py)
    ↓ (on GPU server or cloud)
Evaluation (automated benchmark run)
    ↓ (must pass quality gates)
Model Registry (register new version in ai/models/registry/)
    ↓ (staged rollout: 5% → 25% → 100%)
Production
```

**Technique:** LoRA (Low-Rank Adaptation) — fine-tunes a fraction of parameters, preserves base model weights, dramatically reduces compute requirements.

**Data governance:** User data is **never** used for fine-tuning without explicit consent. Training data is sourced from curated public datasets + synthetic data generation.

---

## 7.8 Model Registry

**A YAML-based model catalog** (`ai/models/registry/`) describing every model in the system.

**Registry entry fields:**
```yaml
id: llama3-8b-instruct-chat-v1
displayName: "LLaMA 3 8B Instruct (Chat Engine v1)"
engine: chat
baseModel: meta-llama/Llama-3-8B-Instruct
fineTuned: false
parameters: 8B
quantization: Q4_K_M
contextWindow: 8192
maxOutputTokens: 2048
vramRequired: 6GB
languages: [en, es, fr, de]
benchmarks:
  latencyP50Ms: 180
  latencyP95Ms: 420
  qualityScore: 0.87
deployedEnvironments: [staging, production]
status: active
createdAt: "2026-05-01"
```

**Model lifecycle states:** `experimental` → `staging` → `production` → `deprecated` → `retired`

---

## 7.9 Future Proprietary Model Migration

**The migration path from open-weight → proprietary is designed from day one:**

1. **Provider abstraction** — All engines call `ModelRouter`, not model APIs directly
2. **Prompt portability** — Prompts are in Jinja2 templates, not hardcoded to any model format
3. **Evaluation baselines** — Before migrating, have benchmark scores for current models. Proprietary model must match or exceed these scores on the golden dataset
4. **Shadow mode deployment** — Run both models in parallel, compare outputs, before switching traffic
5. **Gradual rollout** — 1% → 5% → 25% → 100% with automated rollback triggers

**When is a proprietary model ready?**
- Outperforms the best open-weight model on our evaluation benchmarks
- Latency is within acceptable bounds for our SLAs
- Cost per token is lower than the equivalent cloud API at our volume

---

# 8. DevOps

## 8.1 Docker Strategy

**Principle:** Every service is a self-contained Docker image. The same image runs in dev, staging, and production. No environment-specific images.

**Dockerfile standards:**
```dockerfile
# Multi-stage build — production image contains no build tools
FROM python:3.12-slim AS builder
WORKDIR /app
COPY pyproject.toml .
RUN pip install uv && uv pip install --system .

FROM python:3.12-slim AS production
WORKDIR /app
COPY --from=builder /usr/local/lib/python3.12/site-packages /usr/local/lib/python3.12/site-packages
COPY app/ ./app/
# Run as non-root user — mandatory
RUN useradd -m appuser && chown -R appuser /app
USER appuser
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s CMD curl -f http://localhost:8000/health || exit 1
ENTRYPOINT ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

**Image tagging strategy:**
```
registry.io/talksy/chat-engine:latest           ← never use in production
registry.io/talksy/chat-engine:v1.4.2           ← semantic version tag
registry.io/talksy/chat-engine:sha-a1b2c3d      ← Git SHA tag (used in deployments)
```

**Local development stack:** `docker-compose.yml` brings up all services, databases, and Redis with a single `docker compose up`. `.env.local` provides developer secrets.

---

## 8.2 CI/CD Pipeline

**Tool:** GitHub Actions

**Pipeline stages:**

```
Push to branch
    ↓
[CI] Lint + Type Check (parallel)
    ↓
[CI] Unit Tests (parallel per service)
    ↓
[CI] Integration Tests
    ↓
[CI] Security Scan (Trivy for containers, Snyk for dependencies)
    ↓
[CI] Build Docker Images
    ↓
PR Required → Code Review → Approve → Merge to main
    ↓
[CD] Deploy to Staging (automatic)
    ↓
[CD] Run E2E Tests on Staging
    ↓
[CD] Notify Slack → Manual Approval Gate
    ↓
[CD] Deploy to Production (blue-green)
    ↓
[CD] Smoke Tests on Production
    ↓
[CD] Monitor for 15 min → Auto-rollback if error rate spikes
```

---

## 8.3 GitHub Actions Workflow Files

| File | Trigger | Purpose |
|---|---|---|
| `ci.yml` | Every push to any branch | Lint, test, security scan |
| `cd-staging.yml` | Merge to `main` | Deploy to staging + E2E |
| `cd-production.yml` | Manual trigger (after staging sign-off) | Deploy to production |
| `security-scan.yml` | Nightly | Full dependency + container scan |
| `ai-evaluation.yml` | Changes to `ai/` directory | Run model evaluation benchmarks |
| `cleanup.yml` | Weekly | Delete stale branches, old Docker images |

---

## 8.4 Development Workflow

```bash
# 1. Clone and bootstrap
git clone git@github.com:talkai/talksy.git
cd talksy
./infrastructure/scripts/setup.sh   # Installs all dependencies, sets up .env.local

# 2. Start development stack
docker compose up -d postgres redis minio
npm run dev  # or turbo dev for all JS services

# 3. Run migrations
./infrastructure/scripts/migrate.sh

# 4. Run seed data
./infrastructure/scripts/seed.sh

# 5. Make changes → commit following Conventional Commits
# 6. CI runs automatically on push
# 7. Open PR → review → merge
```

---

## 8.5 Production Deployment — Blue-Green Strategy

```
Load Balancer
     │
     ├── BLUE (current production)   ← 100% traffic
     │
     └── GREEN (new version)         ← 0% traffic (warm up)

Deploy new version to GREEN
    ↓
Run smoke tests on GREEN (internal traffic only)
    ↓
Shift 10% traffic to GREEN → monitor
    ↓
Shift 100% traffic to GREEN
    ↓
Keep BLUE warm for 15 minutes → monitor error rates
    ↓
If error rate < threshold: decommission BLUE
If error rate > threshold: instant rollback (shift 100% back to BLUE)
```

---

## 8.6 Monitoring & Observability

**The three pillars:**

| Pillar | Tool | What's Collected |
|---|---|---|
| **Logs** | Loki + Grafana | Structured JSON logs from all services |
| **Metrics** | Prometheus + Grafana | Request rate, error rate, latency, resource usage |
| **Traces** | Jaeger / OpenTelemetry | Distributed traces across service boundaries |

**Golden signals (monitored for every service):**

| Signal | Alert Threshold |
|---|---|
| Error Rate | > 1% for 5 minutes |
| Latency p95 | > 2s for 5 minutes |
| Saturation | CPU > 80% for 10 minutes |
| Availability | < 99.9% in 1 hour |

**AI-specific metrics:**
- Token usage per engine per hour
- Inference latency p50/p95/p99
- Model fallback rate
- Circuit breaker open events
- Cost per request (USD)

---

## 8.7 Health Checks

Every service exposes:
```
GET /health          — Shallow check (service is up)
GET /health/live     — Kubernetes liveness probe (process alive)
GET /health/ready    — Kubernetes readiness probe (all dependencies connected)
```

**Readiness check verifies:**
- Database connectivity
- Redis connectivity
- Required env vars present
- Model loaded (for AI engines)

The API Gateway aggregates all health checks and exposes:
```
GET /health          — Returns status of all services
```

---

# 9. Security

## 9.1 Authentication Architecture

**Multi-layer authentication:**
1. **TLS 1.3** — All traffic encrypted in transit. HTTP is redirected to HTTPS.
2. **JWT** — Short-lived access tokens for API authentication
3. **Refresh tokens** — Long-lived, rotatable, stored as hashed values in Redis
4. **mTLS** — Internal service-to-service communication (future phase, with Istio)

**JWT specifics:**
- Algorithm: `RS256` (asymmetric — public key can be distributed; private key never leaves Auth Service)
- Access token payload: `{ sub, email, roles, deviceId, iat, exp, jti }`
- `jti` (JWT ID) enables token-level revocation without blacklisting entire users

---

## 9.2 Authorization

**Model: RBAC (Role-Based Access Control) + Resource Ownership**

**Roles:**
```
user          → Standard user, owns their own data
premium       → Extended AI access, additional features
admin         → Internal admin dashboard access
service       → Machine-to-machine service accounts
```

**Resource ownership:** Every resource (conversation, message) has an `owner_id`. Users can only access resources they own, or resources explicitly shared with them.

**Enforcement:** Authorization checks happen in the service layer, not just at the API Gateway. Defense in depth — the gateway filters roles, but each service re-validates ownership.

---

## 9.3 Secrets Management

**Hierarchy:**
```
Development:  .env.local files (gitignored)
CI/CD:        GitHub Actions Secrets
Staging:      Vault dev instance or environment secrets
Production:   HashiCorp Vault (dedicated cluster)
```

**Secret rotation:** Automated every 90 days. Services reload secrets without restart via Vault's dynamic secrets.

**Secret access audit:** Every secret access is logged in Vault's audit log. Anomalous access patterns trigger alerts.

---

## 9.4 Input Validation

**Three layers of validation:**
1. **Client-side** (Flutter) — UX validation, not trusted
2. **API Gateway** — Zod schema validation, reject malformed requests early
3. **Service layer** — Business rule validation (e.g., conversation must belong to user)

**Sanitization rules:**
- Strip HTML from all user-generated text before storage (prevents stored XSS)
- Enforce max length on all string inputs
- Reject non-UTF-8 content
- Rate limit burst input (protect AI engines from prompt injection attempts)

**Prompt injection defense:**
- System prompts are always injected server-side, never from user input
- User input is clearly delimited in the model context (`<user_message>` tags)
- Output is post-processed to detect instruction-following attempts

---

## 9.5 Encryption

| Data | Encryption |
|---|---|
| Passwords | Argon2id hash (memory-hard, GPU-resistant) |
| Refresh tokens in DB | SHA-256 hash of token (store hash, never plaintext) |
| Data in transit | TLS 1.3 |
| Backups | AES-256-GCM encrypted before upload to S3 |
| PII fields (future) | Application-level encryption with field-level keys |
| Secrets | Vault encryption-as-a-service (transit secret engine) |

---

## 9.6 Rate Limiting (Security Context)

**Auth endpoint hardening:**
- `/auth/login`: 10 attempts per IP per minute. Exponential backoff on consecutive failures.
- `/auth/register`: 5 per IP per minute.
- `/auth/forgot-password`: 3 per email per hour (prevents email enumeration + spam)
- Account lockout after 10 failed login attempts in 15 minutes (with CAPTCHA prompt)

---

## 9.7 Audit Logs

**Every security-relevant event is recorded:**
```json
{
  "timestamp": "2026-06-30T08:41:00Z",
  "event": "user.login",
  "userId": "usr_abc123",
  "ip": "203.0.113.42",
  "userAgent": "Talksy/2.0 Flutter/3.22 Android/14",
  "deviceId": "dev_xyz789",
  "success": true,
  "requestId": "req_01j2k3m4n5"
}
```

**Audited events:**
- Login / Logout / Failed login attempts
- Password changes
- Token refresh
- Account changes (email, MFA)
- Data exports
- Admin actions
- AI content safety flag triggers

**Audit logs:** Write-only, append-only, shipped to tamper-evident storage. Never deleted.

---

## 9.8 Privacy by Design

- User message content is never logged in application logs
- PII fields are minimized — collect only what is needed
- GDPR/data export: users can request all their data at any time
- GDPR/right to erasure: conversation data can be deleted, embeddings purged
- Data retention policies defined per data type in `docs/privacy/retention-policy.md`
- Privacy Impact Assessment required for every new data collection

---

# 10. Documentation Structure

```
docs/
│
├── architecture/
│   ├── overview.md                  # This document (high-level)
│   ├── system-architecture.md       # Layer-by-layer deep dive
│   ├── data-flow.md                 # Request lifecycle diagrams
│   └── decision-log.md              # Summary of key technical decisions
│
├── api/
│   ├── v1/
│   │   ├── openapi.yaml             # OpenAPI 3.1 spec (machine-readable)
│   │   ├── auth.md                  # Auth endpoints narrative
│   │   ├── chat.md                  # Chat endpoints narrative
│   │   └── ai.md                    # AI endpoints narrative
│   └── changelog.md                 # API change log per version
│
├── database/
│   ├── schema-overview.md           # High-level data model explanation
│   ├── erd.md                       # Entity-relationship diagrams
│   ├── migrations.md                # How to run migrations
│   └── performance.md               # Query optimization notes, indexes
│
├── ai/
│   ├── platform-overview.md         # AI platform architecture
│   ├── model-registry.md            # How to add/update models
│   ├── prompt-guide.md              # How to write and version prompts
│   ├── evaluation-guide.md          # How to run evaluations
│   └── fine-tuning-guide.md         # Step-by-step fine-tuning
│
├── deployment/
│   ├── local-setup.md               # Developer environment setup
│   ├── staging-deployment.md        # Staging deployment runbook
│   ├── production-deployment.md     # Production deployment runbook
│   ├── rollback-runbook.md          # How to execute a rollback
│   ├── disaster-recovery.md         # Full DR procedures
│   └── monitoring-guide.md          # Grafana dashboards, alert runbooks
│
├── adr/                             # Architecture Decision Records
│   ├── 0001-monorepo-vs-polyrepo.md
│   ├── 0002-fastify-over-express.md
│   ├── 0003-argon2id-for-passwords.md
│   ├── 0004-rs256-jwt-algorithm.md
│   ├── 0005-pgvector-for-embeddings.md
│   ├── 0006-lora-finetuning-strategy.md
│   └── TEMPLATE.md                  # ADR template for new decisions
│
└── onboarding/
    ├── README.md                    # Start here
    ├── day-1-checklist.md           # Day 1 access and setup
    ├── architecture-primer.md       # 30-minute architecture walkthrough
    ├── engineering-standards.md     # Link to this document
    ├── first-pr-guide.md            # How to make your first contribution
    └── contacts.md                  # Who to ask for what
```

## 10.1 ADR Format

Every Architecture Decision Record follows this template:

```markdown
# ADR-XXXX: [Short Title]

**Date:** YYYY-MM-DD
**Status:** [Proposed | Accepted | Deprecated | Superseded by ADR-XXXX]
**Deciders:** [Names of people involved]

## Context
What is the problem or situation that led to this decision?

## Decision
What was decided? Be specific.

## Rationale
Why was this chosen over alternatives?

## Alternatives Considered
| Alternative | Why Rejected |
|---|---|
| Option A | ... |
| Option B | ... |

## Consequences
What are the implications of this decision? What becomes easier or harder?

## Review Date
When should this decision be revisited?
```

---

# 11. Development Roadmap

## Milestone Overview

| # | Milestone | Duration | Goal |
|---|---|---|---|
| M0 | Foundation | 2 weeks | Infra, standards, local dev environment |
| M1 | Core Platform | 6 weeks | API Gateway, Auth, basic Chat Engine |
| M2 | AI Platform v1 | 6 weeks | All 4 engines, Orchestrator, Memory |
| M3 | Production Hardening | 4 weeks | Security, observability, load testing |
| M4 | Scale & Polish | 4 weeks | Notifications, Analytics, performance |
| M5 | AI Independence | Ongoing | Fine-tuning, proprietary model foundations |

---

## M0: Foundation (Weeks 1–2)

**Goal:** Every engineer can clone the repo and have a fully running local environment in under 30 minutes.

**Deliverables:**
- Monorepo structure created with all directories
- `docker-compose.yml` running PostgreSQL, Redis, MinIO
- All engineering standards documented (this document)
- CI pipeline running (lint, test, security scan)
- All `packages/` (ts-types, ts-utils, py-schemas, py-utils) bootstrapped
- `.env.example` with all variables
- Database migration tooling working
- `infrastructure/scripts/setup.sh` validated on macOS and Linux

**Dependencies:** None

**Risks:**
- Tooling incompatibilities across macOS/Linux → Mitigate: Test setup script on both platforms on Day 1
- Scope creep (temptation to start building features) → Mitigate: Strict scope lockdown for M0

**Success Criteria:**
- `./infrastructure/scripts/setup.sh` completes without errors
- `docker compose up` starts all infrastructure
- CI pipeline passes on first PR
- Any engineer can onboard in < 30 minutes

**Timeline:** 2 weeks

---

## M1: Core Platform (Weeks 3–8)

**Goal:** A working API Gateway + Auth Service that can authenticate users and route requests.

**Deliverables:**
- API Gateway: JWT validation, routing, rate limiting, request ID
- Auth Service: register, login, refresh, logout, JWT issuance (RS256)
- Basic health check aggregation
- OpenAPI spec for all auth endpoints
- Unit + integration tests for Auth Service (> 80% coverage)
- Staging deployment working

**Dependencies:** M0 complete, PostgreSQL schema for auth

**Risks:**
- JWT security misconfiguration → Mitigate: Use established libraries (jsonwebtoken, python-jose), security review on auth PR
- OAuth complexity for MVP → Mitigate: Defer OAuth (Google/Apple) to M1.5; email/password first
- Rate limiting edge cases → Mitigate: Use proven Redis sliding window algorithm; test under load

**Success Criteria:**
- User can register, login, receive JWT, use JWT on protected endpoints
- Refresh token rotation works correctly
- Rate limiting blocks > configured threshold
- Auth service achieves > 80% test coverage
- Staging deployment is stable

**Timeline:** 6 weeks (Weeks 3–8)

---

## M2: AI Platform v1 (Weeks 9–14)

**Goal:** All 4 AI engines operational, integrated through the Orchestrator, with Memory Engine providing context.

**Deliverables:**
- AI Orchestrator with engine selection and fallback
- Chat Engine with streaming SSE support
- Tone Engine (analysis only; rewrite in M2.5)
- Memory Engine (short-term context only; long-term memory in M3)
- Translation Engine (NLLB-200)
- Prompt management system (file-based)
- Model Registry (YAML)
- End-to-end: User sends message → gets AI response (streaming)
- AI evaluation framework with initial golden dataset
- Cost tracking per request

**Dependencies:** M1 complete, GPU server provisioned for local model inference

**Risks:**
- GPU availability / provisioning delays → Mitigate: Use HuggingFace Inference Endpoints as fallback during development; parallel-track GPU server setup
- Model quality below bar → Mitigate: Evaluation framework gates deployment; swap model if benchmarks fail
- Memory Engine context assembly complexity → Mitigate: Ship short-term only first; long-term in next iteration
- Streaming SSE reliability → Mitigate: Implement reconnection and heartbeats; load test streaming paths

**Success Criteria:**
- All 4 engines passing their evaluation benchmarks
- Streaming response latency p50 < 500ms (time to first token)
- Orchestrator fallback chain successfully handles engine failure
- Memory provides context across at least 10 turns of conversation
- Zero third-party cloud AI calls in the happy path

**Timeline:** 6 weeks (Weeks 9–14)

---

## M3: Production Hardening (Weeks 15–18)

**Goal:** The platform is ready for real users. Security, observability, and reliability are at production standards.

**Deliverables:**
- Grafana dashboards (request rate, error rate, AI latency, cost)
- Loki log aggregation
- Prometheus metrics for all services
- Distributed tracing with Jaeger (OpenTelemetry instrumented)
- Alert rules for golden signals
- Security audit (penetration testing or structured review)
- Audit logging for all security events
- Load testing (k6) — define and validate performance targets
- Long-term Memory Engine (PostgreSQL + pgvector)
- Database backup and restore validated
- Disaster recovery runbook written and tested

**Dependencies:** M2 complete

**Risks:**
- Performance targets not met → Mitigate: Load test early (Week 15), optimize iteratively
- Security vulnerabilities found late → Mitigate: Security scanning in CI from M0; formal review in M3

**Success Criteria:**
- System handles 100 concurrent users with p95 latency < 2s
- All golden signal alerts are configured and tested
- Security audit has no Critical or High findings
- Database restore tested successfully from backup
- Observability dashboards are usable by the on-call engineer

**Timeline:** 4 weeks (Weeks 15–18)

---

## M4: Scale & Polish (Weeks 19–22)

**Goal:** The platform is feature-complete for the v1 launch.

**Deliverables:**
- Notification Service (FCM + APNS push notifications)
- Analytics Service (usage metrics, cost reporting)
- OAuth 2.0 (Google + Apple sign-in)
- MFA (TOTP)
- API documentation site (hosted OpenAPI docs)
- Developer onboarding guide validated with a new hire
- Kubernetes manifests (base layer — not yet in production)
- Tone Engine rewrite feature
- Memory Engine: automatic context summarization

**Dependencies:** M3 complete

**Risks:**
- App Store review delays for Flutter app → Mitigate: Submit early, parallel-track
- Notification delivery reliability → Mitigate: Use retry queues (BullMQ), test on real devices

**Success Criteria:**
- Push notifications delivered in < 2 seconds
- OAuth login works on iOS + Android
- OpenAPI docs are accurate and browsable
- New engineer onboarded in < 30 minutes using the guide

**Timeline:** 4 weeks (Weeks 19–22)

---

## M5: AI Independence (Ongoing, starting Week 23)

**Goal:** Achieve independence from all third-party AI providers. Build proprietary model foundations.

**Deliverables (phased):**
- All cloud API fallbacks eliminated from happy path (local-first 100%)
- Fine-tuning pipeline operational (LoRA on Chat Engine)
- First fine-tuned model deployed to production
- Embedding model migrated from OpenAI to local (BGE or similar)
- Model evaluation benchmarks established for each engine
- AI platform evaluation running on every PR
- Research team infrastructure (notebooks, experiment tracking, MLflow)
- Shadow mode deployment infrastructure for A/B testing models
- Training data collection pipeline (with user consent framework)

**Dependencies:** M4 complete, GPU cluster provisioned

**Risks:**
- Fine-tuned model quality regression → Mitigate: Never deploy without passing evaluation benchmarks; maintain base model as fallback
- GPU compute costs → Mitigate: LoRA reduces compute dramatically; spot/preemptible instances for training
- Data quality for fine-tuning → Mitigate: Start with curated public datasets; proprietary data only after consent framework

**Success Criteria:**
- 0% of production inference uses third-party cloud AI APIs
- Fine-tuned Chat Engine outperforms base model on Talksy-specific benchmarks
- Local embedding model achieves > 95% of OpenAI embedding quality on our retrieval benchmark
- Training pipeline runs end-to-end on new data within 24 hours

**Timeline:** Ongoing — major checkpoints at +4 weeks, +12 weeks, +24 weeks from start

---

## Risk Register

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| GPU supply delays | Medium | High | Use HF Inference Endpoints as bridge; plan GPU procurement at M1 |
| AI model quality insufficient | Medium | High | Evaluation gates at every deployment; model swap protocol ready |
| Key engineer departure | Low | High | Document everything; architecture docs are the institutional memory |
| Data breach | Low | Critical | Defense in depth; security scanning from Day 1; audit logs |
| Third-party API deprecation | Low | Medium | Zero-lock-in architecture; abstraction layers |
| Performance targets not met | Medium | Medium | Load test early; iterative optimization; horizontal scaling |
| Scope creep | High | Medium | Strict milestone gates; Product Owner approval required |

---

## Technology Decisions Summary

| Decision | Choice | Rationale |
|---|---|---|
| API Framework (TS) | Fastify | 2x throughput vs Express; TypeScript-first; plugin ecosystem |
| API Framework (Python) | FastAPI | Native async; Pydantic integration; OpenAPI auto-generation |
| Password hashing | Argon2id | Winner of the Password Hashing Competition; GPU-resistant |
| JWT algorithm | RS256 | Asymmetric; public key distributable without exposing signing key |
| Embedding search | pgvector (HNSW) | No separate vector DB to operate; HNSW gives <10ms ANN queries |
| Fine-tuning technique | LoRA / QLoRA | 90%+ compute reduction; quality comparable to full fine-tune |
| Container base images | python:3.12-slim / node:22-alpine | Minimal attack surface; smaller images |
| Monorepo tool | Turborepo (JS) + uv (Python) | Best-in-class per language; not one-size-fits-all |
| CI/CD | GitHub Actions | Already using GitHub; no additional tooling |

---

*Document version: 1.0*
*Authors: Engineering Leadership, TalkAI*
*Review date: Q3 2026*
*Status: Approved — Implementation pending*
