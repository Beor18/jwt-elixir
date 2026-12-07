# Contributing

Thanks for helping! Bug reports, docs fixes and pull requests are welcome.

## Setup

You need Elixir 1.20 and OTP 29 (`asdf install` or `mise install` reads
`.tool-versions`) and PostgreSQL. The quickest database is the Compose one:

```sh
docker compose up -d db
mix setup
mix test
```

## Before opening a pull request

```sh
mix check
```

runs everything CI runs: compilation with warnings as errors, formatting,
Credo, Sobelow, dependency audits and the tests with coverage. If you changed
an `operation` spec, also run `mix openapi.export` and commit
`docs/openapi.json`.

## Guidelines

- Code, comments and documentation in English.
- Every behaviour change comes with tests. Controller tests should use
  `api_response/2` or `problem_response/2`, which validate the response
  against the OpenAPI document.
- Keep pull requests focused, and describe the "why" in the description.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/)
  (`feat:`, `fix:`, `docs:`, `chore:`...).
- Add a line to `CHANGELOG.md` under an `Unreleased` heading.

## Reporting security issues

Please do not open public issues for vulnerabilities. See [SECURITY.md](SECURITY.md).
