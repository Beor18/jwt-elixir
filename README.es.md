# JWT Elixir

[![CI](https://github.com/Beor18/jwt-elixir/actions/workflows/ci.yml/badge.svg)](https://github.com/Beor18/jwt-elixir/actions/workflows/ci.yml)
[![Elixir](https://img.shields.io/badge/Elixir-1.20-4B275F?logo=elixir)](https://elixir-lang.org)
[![Phoenix](https://img.shields.io/badge/Phoenix-1.8-FD4F00?logo=phoenixframework&logoColor=white)](https://www.phoenixframework.org)
[![OpenAPI](https://img.shields.io/badge/OpenAPI-3.0-6BA539?logo=openapiinitiative&logoColor=white)](docs/openapi.json)
[![Licencia: MIT](https://img.shields.io/badge/Licencia-MIT-blue.svg)](LICENSE)

**Autenticación JWT para Elixir y Phoenix, hecha como la pondrías en producción en 2026.**
Access tokens de vida corta, refresh tokens que rotan y detectan robos, un logout
que funciona al instante y un contrato OpenAPI que los tests hacen cumplir.

[Read in English](README.md)

```sh
docker compose up --build      # API + PostgreSQL en http://localhost:4000
./scripts/demo.sh              # recorre todo el flujo de tokens en tu terminal
```

Abre [localhost:4000](http://localhost:4000) para ver la documentación interactiva.

> Este repositorio nació en 2018 como tutorial para Elixir 1.7 y Phoenix 1.4.
> La versión 2 es una reescritura completa. El código original sigue disponible
> en la etiqueta [`v1.0.0`](https://github.com/Beor18/jwt-elixir/tree/v1.0.0).
> Mira [cómo migrar desde la v1](#migrar-desde-la-v1).

## Contenido

- [Qué incluye](#qué-incluye)
- [Cómo funciona](#cómo-funciona)
- [API](#api)
- [Correrlo en tu máquina](#correrlo-en-tu-máquina)
- [Configuración](#configuración)
- [Estructura](#estructura)
- [Controles de calidad](#controles-de-calidad)
- [Despliegue](#despliegue)
- [Migrar desde la v1](#migrar-desde-la-v1)

## Qué incluye

| | |
|---|---|
| **Access tokens** | JWT (HS512) firmados con [Guardian](https://hexdocs.pm/guardian), válidos por 15 minutos. Se verifican `typ`, `iss`, `exp` y la firma, y se rechaza `alg: none`. |
| **Refresh tokens** | Cadenas opacas `rt_…` de un solo uso que rotan en cada refresh. Solo se guarda su hash SHA-256. |
| **Detección de robo** | Si alguien reutiliza un refresh token ya rotado, se revoca la sesión entera y se emite un evento de telemetría. |
| **Logout inmediato** | El access token lleva el id de sesión (`sid`), que se verifica en cada pedido: `logout` y "cerrar todas las sesiones" tienen efecto al instante. |
| **Contraseñas** | Argon2id (la primera opción de OWASP), mínimo de 15 caracteres según NIST SP 800-63B-4 y un login de tiempo constante que no revela qué emails existen. |
| **Límite de pedidos** | Registro, login y refresh tienen un límite por IP con [Hammer](https://hexdocs.pm/hammer). |
| **Errores** | Todos siguen [RFC 9457](https://www.rfc-editor.org/rfc/rfc9457) Problem Details (`application/problem+json`) e incluyen un `request_id`. |
| **OpenAPI 3** | Swagger UI en `/api/docs`, la especificación en `/api/openapi` y en [`docs/openapi.json`](docs/openapi.json). Cada respuesta de los tests se valida contra ella. |
| **Autorización** | Scopes de Phoenix 1.8: cualquier usuario lee los hoteles, solo el dueño los modifica (si no, `403`). |
| **Cabeceras de seguridad** | CSP estricta en el JSON (`default-src 'none'`), CSP con nonce para Swagger UI, HSTS en producción y lista de orígenes para CORS. |
| **Operación** | Health check, release de OTP, imagen Docker multi-stage con healthcheck y métricas de telemetría. |
| **Calidad** | Más de 100 tests con 95 % de cobertura, Credo estricto, Sobelow, Dialyzer, auditoría de dependencias, CI con acciones fijadas por SHA y Dependabot. |

## Cómo funciona

```mermaid
sequenceDiagram
    autonumber
    participant C as Cliente
    participant A as API
    participant DB as PostgreSQL

    C->>A: POST /auth/login {email, password}
    A->>DB: verifica el hash Argon2id y crea la sesión
    A-->>C: access_token (JWT, 15 min) + refresh_token (rt_…, un solo uso)

    C->>A: GET /me  Authorization: Bearer <access_token>
    A->>A: verifica firma, exp, iss y typ
    A->>DB: ¿el usuario y la sesión (sid) siguen activos?
    A-->>C: 200 {data: usuario}

    Note over C,A: 15 minutos después vence el access token
    C->>A: POST /auth/refresh {refresh_token}
    A->>DB: bloquea la sesión, compara el hash y rota
    A-->>C: nuevo access_token + nuevo refresh_token

    Note over C,A: alguien reutiliza el refresh token viejo
    C->>A: POST /auth/refresh {refresh_token viejo}
    A->>DB: el hash no coincide: revoca la sesión
    A-->>C: 401, todos los tokens de esa sesión dejan de servir
```

El diseño, sus compromisos y el modelo de amenazas están explicados (en inglés)
en [docs/authentication.md](docs/authentication.md).

## API

Todas las rutas viven bajo `/api`. Las protegidas necesitan `Authorization: Bearer <access_token>`.

| Método | Ruta | Auth | Descripción |
|---|---|---|---|
| `POST` | `/v1/auth/register` | | Crea una cuenta e inicia sesión (`201`) |
| `POST` | `/v1/auth/login` | | Cambia email y contraseña por un par de tokens |
| `POST` | `/v1/auth/refresh` | | Cambia un refresh token por un par nuevo |
| `POST` | `/v1/auth/logout` | ✓ | Cierra esta sesión, o todas con `{"everywhere": true}` |
| `GET` | `/v1/me` | ✓ | El usuario autenticado |
| `GET` | `/v1/hotels` | ✓ | Lista de hoteles (`?page=1&page_size=20`) |
| `POST` | `/v1/hotels` | ✓ | Crea un hotel (quedas como dueño) |
| `GET` | `/v1/hotels/:id` | ✓ | Un hotel |
| `PATCH` | `/v1/hotels/:id` | ✓ | Modifica un hotel (solo el dueño) |
| `DELETE` | `/v1/hotels/:id` | ✓ | Borra un hotel (solo el dueño) |
| `GET` | `/health` | | Estado de la API y de la base de datos |
| `GET` | `/openapi` | | Documento OpenAPI 3 |
| `GET` | `/docs` | | Swagger UI |

### Ejemplo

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

Los errores tienen siempre esta forma, sea cual sea el endpoint:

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

[`scripts/demo.sh`](scripts/demo.sh) recorre el flujo completo (registro,
lectura, refresh, detección de robo y logout). La CI lo corre contra la imagen
Docker en cada push.

## Correrlo en tu máquina

**Solo con Docker** (no hace falta instalar nada más):

```sh
docker compose up --build
```

**Con Elixir** (1.20 y OTP 29; [`.tool-versions`](.tool-versions) sirve para `asdf` o `mise`):

```sh
docker compose up -d db   # o cualquier PostgreSQL 14+ en localhost:5432 (postgres/postgres)
mix setup                 # dependencias, base de datos y migraciones
mix phx.server            # http://localhost:4000
```

Corre los tests con `mix test`, o los controles principales de la CI con `mix check`.

## Configuración

Desarrollo y tests funcionan sin configurar nada. En producción,
[`config/runtime.exs`](config/runtime.exs) lee estas variables de entorno
(mira también [`.env.example`](.env.example)):

| Variable | Obligatoria | Descripción |
|---|---|---|
| `DATABASE_URL` | ✓ | `ecto://USUARIO:CLAVE@HOST/BASE` |
| `SECRET_KEY_BASE` | ✓ | 64 caracteres o más, `mix phx.gen.secret` |
| `JWT_SECRET` | ✓ | 64 caracteres o más, distinto de `SECRET_KEY_BASE`. Si lo rotas, todos los access tokens dejan de valer al instante; los clientes se recuperan con `/auth/refresh` y las sesiones se mantienen. |
| `PHX_HOST` | | Nombre de host público (por defecto `localhost`) |
| `PORT` | | Puerto HTTP (por defecto `4000`) |
| `CORS_ORIGINS` | | Orígenes del navegador separados por coma, o `*` |
| `POOL_SIZE` | | Conexiones a la base (por defecto `10`) |
| `DATABASE_SSL` | | `true` para conectarse a la base por TLS |
| `ECTO_IPV6` | | `true` para conectarse a la base por IPv6 |

La duración de los tokens y los límites de pedidos están en
[`config/config.exs`](config/config.exs), en `:auth` y `:rate_limits`.

## Estructura

```
lib/
├── jwt_elixir/                 # dominio: acá no hay código web
│   ├── accounts.ex             # registro, login, refresh, logout y sesiones
│   ├── accounts/               # User, Session, RefreshToken, Scope, SessionPruner
│   ├── guardian.ex             # claims y verificación del access token
│   ├── hotels.ex               # recurso de ejemplo, solo el dueño escribe
│   ├── pagination.ex
│   └── rate_limit.ex
└── jwt_elixir_web/             # HTTP: router, controladores y plugs
    ├── auth/                   # pipeline de Guardian y respuesta 401
    ├── controllers/            # un controlador + un módulo JSON por recurso
    ├── schemas/                # esquemas OpenAPI
    ├── plugs/rate_limit.ex
    ├── problem_details.ex      # errores RFC 9457
    └── api_spec.ex             # documento OpenAPI
```

## Controles de calidad

`mix check` corre los controles principales de la CI:

| Paso | Herramienta |
|---|---|
| Compilar con advertencias como errores | `mix compile` |
| Formato | `mix format --check-formatted` |
| Análisis estático | [Credo](https://hexdocs.pm/credo) (estricto) |
| Análisis de seguridad | [Sobelow](https://hexdocs.pm/sobelow) |
| Dependencias vulnerables | [mix_audit](https://hexdocs.pm/mix_audit) (`mix hex.audit` para las retiradas corre en la CI) |
| Tests, con 90 % de cobertura mínima | ExUnit, con las respuestas validadas por [OpenApiSpex](https://hexdocs.pm/open_api_spex) |

La CI además corre [Dialyzer](https://hexdocs.pm/dialyxir), genera la
documentación con `mix docs`, construye la imagen Docker y recorre toda la API
contra ella.

## Despliegue

El [`Dockerfile`](Dockerfile) arma un release de OTP sobre Debian y lo corre con
un usuario sin privilegios. Al crear una etiqueta `vX.Y.Z` se publica la imagen
en GitHub Container Registry con SBOM y procedencia de build.

```sh
docker build -t jwt-elixir .
docker run --rm --env-file .env jwt-elixir /app/bin/migrate   # una vez por versión
docker run --init -p 4000:4000 --env-file .env jwt-elixir
```

Detrás de un balanceador, el health check es `GET /api/health`. Si el proxy
termina TLS, reenvía `x-forwarded-proto` (en producción se exige HTTPS) y
asegúrate de que el limitador vea la IP real del cliente: reescribe
`conn.remote_ip` a partir de `x-forwarded-for` con una lista de proxies de
confianza (por ejemplo con el paquete [`remote_ip`](https://hexdocs.pm/remote_ip));
si no, todos los clientes comparten el mismo límite. Mira
`JwtElixirWeb.Plugs.RateLimit`.

## Migrar desde la v1

La versión 2 es una reescritura, no una actualización en el lugar. Empieza con
una base de datos nueva.

| v1 (2018) | v2 |
|---|---|
| `POST /api/v1/sign_up` con `{"user": {...}}` | `POST /api/v1/auth/register` con `{"email", "password"}` |
| `POST /api/v1/sign_in` | `POST /api/v1/auth/login` |
| un solo JWT, sin manejo de vencimiento ni logout | access token + refresh token que rota, `POST /auth/refresh`, `POST /auth/logout` |
| `GET /api/v1/my_user` | `GET /api/v1/me` |
| `/api/v1/hoteles` (`price` como float) | `/api/v1/hotels` (`price` como decimal en texto, solo el dueño escribe) |
| bcrypt con Comeonin 4 | Argon2id |
| `{"error": "..."}` | RFC 9457 Problem Details |
| ids enteros | UUID |
| Elixir 1.7, Phoenix 1.4, Cowboy | Elixir 1.20, Phoenix 1.8, Bandit |

## Contribuir

Los issues y pull requests son bienvenidos. Lee [CONTRIBUTING.md](CONTRIBUTING.md)
y reporta las vulnerabilidades en privado como explica [SECURITY.md](SECURITY.md).

## Licencia

[MIT](LICENSE) © 2018-2026 Fernando Lopez
