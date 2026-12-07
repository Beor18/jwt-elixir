# JWT Elixir

[![CI](https://github.com/Beor18/jwt-elixir/actions/workflows/ci.yml/badge.svg)](https://github.com/Beor18/jwt-elixir/actions/workflows/ci.yml)
[![Elixir](https://img.shields.io/badge/Elixir-1.20-4B275F?logo=elixir)](https://elixir-lang.org)
[![Phoenix](https://img.shields.io/badge/Phoenix-1.8-FD4F00?logo=phoenixframework&logoColor=white)](https://www.phoenixframework.org)
[![OpenAPI](https://img.shields.io/badge/OpenAPI-3.0-6BA539?logo=openapiinitiative&logoColor=white)](docs/openapi.json)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**JWT authentication for Elixir and Phoenix, done the way you would ship it in 2026.**
Short-lived access tokens, rotating refresh tokens with theft detection, logout that
takes effect immediately, and an OpenAPI contract that the test suite enforces.

[Leer en español](README.es.md)

```sh
docker compose up --build      # API + PostgreSQL on http://localhost:4000
./scripts/demo.sh              # watch the whole token flow in your terminal
```

Open [localhost:4000](http://localhost:4000) for the interactive API docs.

> This repository started in 2018 as a tutorial for Elixir 1.7 and Phoenix 1.4.
> Version 2 is a full rewrite. The original code is kept at tag
> [`v1.0.0`](https://github.com/Beor18/jwt-elixir/tree/v1.0.0); see
> [upgrading from v1](#upgrading-from-v1).

## Contents

- [Features](#features)
- [How it works](#how-it-works)
- [API](#api)
- [Running locally](#running-locally)
- [Configuration](#configuration)
- [Project layout](#project-layout)
- [Quality gates](#quality-gates)
- [Deploying](#deploying)
- [Upgrading from v1](#upgrading-from-v1)

## Features

| | |
|---|---|
| **Access tokens** | JWT (HS512) signed by [Guardian](https://hexdocs.pm/guardian), valid for 15 minutes. The `typ`, `iss`, `exp` and signature are verified, and `alg: none` is rejected. |
| **Refresh tokens** | Opaque `rt_…` strings, single use, rotated on every refresh. Only a SHA-256 hash is stored. |
| **Theft detection** | Replaying a rotated refresh token revokes the whole session and emits a telemetry event. |
| **Instant logout** | Access tokens carry a session id (`sid`) checked on every request, so `logout` and `logout everywhere` work immediately. |
| **Passwords** | Argon2id (OWASP's first choice), 15 character minimum per NIST SP 800-63B-4, constant-time login that doesn't reveal which emails exist. |
| **Rate limiting** | Register, login and refresh are limited per IP with [Hammer](https://hexdocs.pm/hammer). |
| **Errors** | Every error is [RFC 9457](https://www.rfc-editor.org/rfc/rfc9457) Problem Details (`application/problem+json`) with a `request_id`. |
| **OpenAPI 3** | Swagger UI at `/api/docs`, spec at `/api/openapi` and [`docs/openapi.json`](docs/openapi.json). Every test response is validated against it. |
| **Authorization** | Phoenix 1.8 scopes: any user can read hotels, only the owner can change them (`403` otherwise). |
| **Security headers** | Strict CSP on JSON (`default-src 'none'`) and a nonce-based CSP for Swagger UI, HSTS in production, CORS allow-list. |
| **Operations** | Health check, OTP release, multi-stage Docker image with a healthcheck, telemetry metrics. |
| **Quality** | 100+ tests at 95% coverage, Credo strict, Sobelow, Dialyzer, dependency audits, CI with actions pinned by SHA, Dependabot. |

## How it works

```mermaid
sequenceDiagram
    autonumber
    participant C as Client
    participant A as API
    participant DB as PostgreSQL

    C->>A: POST /auth/login {email, password}
    A->>DB: verify Argon2id hash, create session
    A-->>C: access_token (JWT, 15 min) + refresh_token (rt_…, single use)

    C->>A: GET /me  Authorization: Bearer <access_token>
    A->>A: verify signature, exp, iss, typ
    A->>DB: user + session (sid) still active?
    A-->>C: 200 {data: user}

    Note over C,A: 15 minutes later the access token expires
    C->>A: POST /auth/refresh {refresh_token}
    A->>DB: lock session, compare hash, rotate
    A-->>C: new access_token + new refresh_token

    Note over C,A: someone replays the old refresh token
    C->>A: POST /auth/refresh {old refresh_token}
    A->>DB: hash mismatch: revoke the session
    A-->>C: 401, every token of that session is now dead
```

The design, its trade-offs and the threat model are explained in
[docs/authentication.md](docs/authentication.md).

## API

All routes live under `/api`. Protected routes need `Authorization: Bearer <access_token>`.

| Method | Path | Auth | Description |
|---|---|---|---|
| `POST` | `/v1/auth/register` | | Create an account and sign in (`201`) |
| `POST` | `/v1/auth/login` | | Exchange email and password for a token pair |
| `POST` | `/v1/auth/refresh` | | Exchange a refresh token for a new pair |
| `POST` | `/v1/auth/logout` | ✓ | End this session, or all with `{"everywhere": true}` |
| `GET` | `/v1/me` | ✓ | The signed-in user |
| `GET` | `/v1/hotels` | ✓ | List hotels (`?page=1&page_size=20`) |
| `POST` | `/v1/hotels` | ✓ | Create a hotel (you become the owner) |
| `GET` | `/v1/hotels/:id` | ✓ | Get a hotel |
| `PATCH` | `/v1/hotels/:id` | ✓ | Update a hotel (owner only) |
| `DELETE` | `/v1/hotels/:id` | ✓ | Delete a hotel (owner only) |
| `GET` | `/health` | | Health check with database status |
| `GET` | `/openapi` | | OpenAPI 3 document |
| `GET` | `/docs` | | Swagger UI |

### Example

```sh
curl -s localhost:4000/api/v1/auth/register \
  -H 'content-type: application/json' \
  -d '{"email":"ada@example.com","password":"correct horse battery staple"}'
```

```json
{
  "data": {
    "token_type": "Bearer",
    "access_token": "eyJhbGciOiJIUzUxMiIsInR5cCI6IkpXVCJ9…",
    "expires_in": 900,
    "refresh_token": "rt_8m3Jx…",
    "refresh_token_expires_in": 604800,
    "user": { "id": "5b8f…", "email": "ada@example.com", "inserted_at": "2026-12-07T12:00:00Z" }
  }
}
```

Errors look like this, whatever the endpoint:

```json
{
  "type": "about:blank",
  "title": "Unprocessable Content",
  "status": 422,
  "detail": "The request is invalid. See `errors` for details.",
  "instance": "/api/v1/auth/register",
  "request_id": "GO8AFFyzobotf70AACNG",
  "errors": { "password": ["should be at least 15 character(s)"] }
}
```

[`scripts/demo.sh`](scripts/demo.sh) runs the complete flow (register, read,
refresh, theft detection, logout) and CI runs it against the Docker image on
every push.

## Running locally

**With Docker only** (nothing else to install):

```sh
docker compose up --build
```

**With Elixir** (1.20 and OTP 29, see [`.tool-versions`](.tool-versions) for `asdf` or `mise`):

```sh
docker compose up -d db   # or any PostgreSQL 14+ on localhost:5432 (postgres/postgres)
mix setup                 # deps, database and migrations
mix phx.server            # http://localhost:4000
```

Run the tests with `mix test`, or the main CI checks with `mix check`.

## Configuration

Development and test work out of the box. In production these environment
variables are read by [`config/runtime.exs`](config/runtime.exs) (see also
[`.env.example`](.env.example)):

| Variable | Required | Description |
|---|---|---|
| `DATABASE_URL` | ✓ | `ecto://USER:PASS@HOST/DATABASE` |
| `SECRET_KEY_BASE` | ✓ | 64+ characters, `mix phx.gen.secret` |
| `JWT_SECRET` | ✓ | 64+ characters, different from `SECRET_KEY_BASE`. Rotating it invalidates every access token at once; clients recover with `/auth/refresh`, sessions are kept. |
| `PHX_HOST` | | Public host name (default `localhost`) |
| `PORT` | | HTTP port (default `4000`) |
| `CORS_ORIGINS` | | Comma separated browser origins, or `*` |
| `POOL_SIZE` | | Database connections (default `10`) |
| `DATABASE_SSL` | | `true` to connect to the database over TLS |
| `ECTO_IPV6` | | `true` to connect to the database over IPv6 |

Token lifetimes and rate limits live in [`config/config.exs`](config/config.exs)
under `:auth` and `:rate_limits`.

## Project layout

```
lib/
├── jwt_elixir/                 # domain: no web code in here
│   ├── accounts.ex             # register, login, refresh, logout, sessions
│   ├── accounts/               # User, Session, RefreshToken, Scope, SessionPruner
│   ├── guardian.ex             # access token claims and verification
│   ├── hotels.ex               # sample resource with owner-only writes
│   ├── pagination.ex
│   └── rate_limit.ex
└── jwt_elixir_web/             # HTTP: router, controllers, plugs
    ├── auth/                   # Guardian pipeline and 401 handler
    ├── controllers/            # one controller + JSON module per resource
    ├── schemas/                # OpenAPI schemas
    ├── plugs/rate_limit.ex
    ├── problem_details.ex      # RFC 9457 errors
    └── api_spec.ex             # OpenAPI document
```

## Quality gates

`mix check` runs the main CI checks:

| Step | Tool |
|---|---|
| Compile with warnings as errors | `mix compile` |
| Formatting | `mix format --check-formatted` |
| Static analysis | [Credo](https://hexdocs.pm/credo) (strict) |
| Security analysis | [Sobelow](https://hexdocs.pm/sobelow) |
| Vulnerable dependencies | [mix_audit](https://hexdocs.pm/mix_audit) (`mix hex.audit` for retired ones runs in CI) |
| Tests, 90% minimum coverage | ExUnit, responses validated with [OpenApiSpex](https://hexdocs.pm/open_api_spex) |

CI also runs [Dialyzer](https://hexdocs.pm/dialyxir), builds the docs with
`mix docs`, builds the Docker image and walks the whole API against it.

## Deploying

The [`Dockerfile`](Dockerfile) builds an OTP release on Debian and runs it as
an unprivileged user. Tagging `vX.Y.Z` publishes the image to the GitHub
Container Registry with an SBOM and build provenance.

```sh
docker build -t jwt-elixir .
docker run --rm --env-file .env jwt-elixir /app/bin/migrate   # once per release
docker run --init -p 4000:4000 --env-file .env jwt-elixir
```

Behind a load balancer, the health check is `GET /api/health`. If the proxy
terminates TLS, forward `x-forwarded-proto` (HTTPS is enforced in production)
and make sure the rate limiter sees the client IP: rewrite `conn.remote_ip` from
`x-forwarded-for` with a trusted proxy list (for example with the
[`remote_ip`](https://hexdocs.pm/remote_ip) package), otherwise every client
shares one bucket. See `JwtElixirWeb.Plugs.RateLimit`.

## Upgrading from v1

Version 2 is a rewrite, not an in-place upgrade. Start from a fresh database.

| v1 (2018) | v2 |
|---|---|
| `POST /api/v1/sign_up` with `{"user": {...}}` | `POST /api/v1/auth/register` with `{"email", "password"}` |
| `POST /api/v1/sign_in` | `POST /api/v1/auth/login` |
| one JWT, no expiry handling, no logout | access token + rotating refresh token, `POST /auth/refresh`, `POST /auth/logout` |
| `GET /api/v1/my_user` | `GET /api/v1/me` |
| `/api/v1/hoteles` (`price` as float) | `/api/v1/hotels` (`price` as a decimal string, owner-only writes) |
| bcrypt via Comeonin 4 | Argon2id |
| `{"error": "..."}` | RFC 9457 Problem Details |
| integer ids | UUIDs |
| Elixir 1.7, Phoenix 1.4, Cowboy | Elixir 1.20, Phoenix 1.8, Bandit |

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md),
and report vulnerabilities privately as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE) © 2018-2026 Fernando Lopez
