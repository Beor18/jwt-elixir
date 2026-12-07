# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [2.0.0] - 2026-12-07

A full rewrite for Elixir 1.20, OTP 29 and Phoenix 1.8. Not compatible with
1.x: see "Upgrading from v1" in the README.

### Added

- Short-lived access tokens (15 minutes) and opaque, single-use refresh
  tokens that rotate on every refresh (`POST /api/v1/auth/refresh`).
- Refresh token reuse detection: replaying a rotated token revokes the
  session and emits a `[:jwt_elixir, :auth, :refresh_token_reuse]` event.
- Server-side sessions checked on every request, so `POST /api/v1/auth/logout`
  (and `{"everywhere": true}`) takes effect immediately.
- Per IP rate limiting on register, login and refresh.
- RFC 9457 Problem Details for every error, with a `request_id`.
- OpenAPI 3 document (`/api/openapi`, `docs/openapi.json`) and Swagger UI
  (`/api/docs`); tests validate every response against it.
- Owner-only updates and deletes for hotels, using Phoenix 1.8 scopes.
- Pagination for `GET /api/v1/hotels`.
- Health check (`GET /api/health`), OTP release, Docker image with a
  healthcheck and a Compose file that starts everything with one command.
- `scripts/demo.sh`, an end to end walkthrough that CI runs against the image.
- CI with Credo, Sobelow, Dialyzer, dependency audits and coverage, plus
  Dependabot and an image release workflow with SBOM and provenance.
- English documentation, a Spanish README, `docs/authentication.md`,
  contributing and security policies, MIT license.

### Changed

- Passwords are hashed with Argon2id instead of bcrypt, with a 15 character
  minimum (NIST SP 800-63B-4).
- Emails are case-insensitive (`citext`) and normalized.
- Endpoints renamed: `/sign_up` to `/auth/register`, `/sign_in` to
  `/auth/login`, `/my_user` to `/me`, `/hoteles` to `/hotels`.
- Request bodies are flat JSON objects (`{"email", "password"}`).
- Prices are `numeric(10, 2)` and serialized as decimal strings.
- Primary keys are UUIDs.
- Secrets are read from the environment in production (`config/runtime.exs`).
- Bandit replaces Cowboy; the app name is `:jwt_elixir`.

### Removed

- Unused channels, sessions, cookies and Gettext.
- pgAdmin from `docker-compose.yml`.

### Security

- Secrets are no longer committed for production. The 2018 development
  secrets that remain in the git history were never valid anywhere else and
  must not be reused.

## [1.0.0] - 2021-01-05

The original tutorial (2018 to 2021): JWT login and registration with
Guardian 1, a hotels CRUD, Elixir 1.7 and Phoenix 1.4. Tag `v1.0.0` points to
its last commit.

[2.0.0]: https://github.com/Beor18/jwt-elixir/compare/v1.0.0...v2.0.0
[1.0.0]: https://github.com/Beor18/jwt-elixir/releases/tag/v1.0.0
