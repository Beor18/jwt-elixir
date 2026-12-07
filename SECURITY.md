# Security policy

## Supported versions

| Version | Supported |
|---|---|
| 2.x | ✓ |
| 1.x (2018 tutorial) | ✗ |

## Reporting a vulnerability

Please report vulnerabilities privately through GitHub:
**Security → Report a vulnerability** on this repository
([direct link](https://github.com/Beor18/jwt-elixir/security/advisories/new)).

Include the affected endpoint or module, steps to reproduce and the impact you
expect. You will get an answer within a week. Please give us a reasonable time
to release a fix before disclosing the issue.

## Scope

This project is a reference implementation. If you deploy it, you are
responsible for your secrets (`SECRET_KEY_BASE`, `JWT_SECRET`), TLS, and the
items listed as out of scope in [docs/authentication.md](docs/authentication.md).
