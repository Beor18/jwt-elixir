# Authentication design

This document explains how the API authenticates requests, why it is built
this way, and what it does and does not protect against.

## Two tokens, two jobs

| | Access token | Refresh token |
|---|---|---|
| Format | JWT, HS512 | Opaque: `rt_` + base64url(session id ‖ 256 random bits) |
| Lifetime | 15 minutes | 7 days idle, 30 days absolute (the session) |
| Sent to | every protected endpoint | only `POST /api/v1/auth/refresh` |
| Stored by the server | nothing (stateless signature) | SHA-256 of the secret, in `user_sessions` |
| Reusable | yes, until it expires | **no**, every use returns a new one |

The access token is a JWT because any request can verify its signature and
claims without a lookup. The refresh token is *not* a JWT on purpose: it
must be revocable, which needs server-side state anyway, and an opaque value
reveals nothing if it leaks.

Lifetimes are configured in `config/config.exs`:

```elixir
config :jwt_elixir, :auth,
  access_token_ttl: 15 * 60,
  refresh_token_ttl: 7 * 24 * 60 * 60,
  session_ttl: 30 * 24 * 60 * 60
```

## Access token claims

```jsonc
{
  "sub": "5b8f0c1e-…",   // user id
  "sid": "0e9a4b72-…",   // session id
  "typ": "access",
  "iss": "jwt_elixir",
  "aud": "jwt_elixir",
  "iat": 1796654834,
  "nbf": 1796654833,
  "exp": 1796655734,
  "jti": "6dd9658e-…"
}
```

`JwtElixirWeb.AuthPipeline` checks, in this order:

1. the header is `Authorization: Bearer <token>`;
2. the signature is HS512 with `JWT_SECRET` (`allowed_algos` rejects
   `alg: none` and algorithm confusion);
3. `exp`, `nbf` and `iss` are valid and `typ` is `"access"`;
4. the user exists **and** the session in `sid` is neither revoked nor
   expired. This is one indexed query that joins `users` and `user_sessions`.

Step 4 makes the API slightly less "stateless" than a pure JWT design,
and that is the point: logout, "log out everywhere" and theft detection take
effect on the next request instead of up to 15 minutes later. The request
already loads the user from the database, so the cost is a join, not a new
round trip.

## Sessions and rotation

Each login creates a row in `user_sessions` holding the hash of the current
refresh token. A refresh:

1. decodes the session id from the token and locks that row (`FOR UPDATE`);
2. compares the SHA-256 of the presented secret with the stored hash in
   constant time;
3. if they match, stores the hash of a brand new secret and returns a new
   access token and refresh token.

```mermaid
stateDiagram-v2
    [*] --> Active: login / register
    Active --> Active: refresh with the current token (rotate)
    Active --> Revoked: logout
    Active --> Revoked: logout everywhere
    Active --> Revoked: an old token is replayed (reuse detected)
    Active --> Expired: 7 days without refresh, or 30 days in total
    Revoked --> [*]: pruned after 1 day
    Expired --> [*]: pruned
```

### Reuse detection

If a refresh token for a valid session does not match the stored hash, it is
either forged or **an older token that was already rotated**. Both mean
someone other than the legitimate client may hold a token, and the server
cannot tell which party is the attacker. So it revokes the whole session:

- the stolen token stops working;
- the token the legitimate client holds stops working too, so the user logs
  in again and the attacker is locked out;
- a warning is logged and a `[:jwt_elixir, :auth, :refresh_token_reuse]`
  telemetry event is emitted (counted in `JwtElixirWeb.Telemetry`), ready to
  feed an alert.

**Trade-off:** a client that sends two refresh requests in parallel with the
same token will trip this protection. Clients should refresh once and share
the result (a single in-flight refresh promise is the usual pattern). If your
clients cannot guarantee it, a short grace period for the previous token is
the common relaxation; it is deliberately not implemented here.

### Pruning

`JwtElixir.Accounts.SessionPruner` deletes expired sessions, and those revoked
more than a day ago, every hour. Disable it with
`session_prune_interval: false` if you prefer an external job.

## Passwords

- Hashed with **Argon2id** (`argon2_elixir`), the first choice of the OWASP
  Password Storage Cheat Sheet.
- Minimum length **15**, maximum 128, no composition rules: NIST SP 800-63B-4
  for passwords used as a single factor.
- Login takes the same time whether the email exists or not
  (`Argon2.no_user_verify/0`) and returns the same error, so it cannot be used
  to discover accounts.
- Emails are trimmed and lowercased, and the column is `citext`.

Registration does reveal that an email is taken (`422`). That is the usual
trade-off for a good sign-up experience; the rate limit makes enumeration
slow.

## Threat model

| Threat | Mitigation |
|---|---|
| Stolen access token | Valid for at most 15 minutes, and dies at once if its session is revoked. |
| Stolen refresh token | Single use: the first replay after a rotation revokes the session. |
| Database leak | Refresh tokens are hashed (SHA-256 of 256 random bits) and passwords use Argon2id. Neither can be used directly. |
| Leaked `JWT_SECRET` | Rotate it: all access tokens die, and clients get new ones through their refresh token. |
| Brute force and credential stuffing | Per IP rate limit on register, login and refresh (10 per minute by default). |
| Forged or downgraded JWT | Fixed algorithm list (HS512), issuer and `typ` checks, `alg: none` rejected (tested). |
| Token in logs | `password`, `token` and `secret` parameters are filtered from logs. |
| XSS reading responses as HTML | JSON responses carry `content-security-policy: default-src 'none'` and `nosniff`. |
| Cross-origin abuse | CORS allow-list; credentials (cookies) are never accepted. |

### Storing tokens on the client

- **Browser apps:** keep the access token in memory. For the refresh token,
  prefer a backend-for-frontend that stores it in a `Secure`, `HttpOnly`,
  `SameSite` cookie. `localStorage` is readable by any script that runs
  through an XSS bug.
- **Mobile apps:** use the platform keystore (Keychain, Android Keystore).

## Out of scope

This repository focuses on token handling. A production system usually also
needs email verification, password reset, multi-factor authentication or
passkeys, and audit logs. For server-rendered Phoenix apps with browser
sessions, `mix phx.gen.auth` is the better starting point. If other services
must verify tokens without sharing a secret, switch to asymmetric keys
(EdDSA or ES256) and publish them as a JWKS.
