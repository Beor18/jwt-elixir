defmodule JwtElixirWeb.ApiSpec do
  @moduledoc """
  The OpenAPI 3 description of the API, built from the router and the
  `operation` specs written next to each controller action.

  Served at `/api/openapi` and rendered by Swagger UI at `/api/docs`.
  Tests validate real responses against it, so it cannot drift from the code.
  Export it with `mix openapi.export` (writes `docs/openapi.json`).
  """
  @behaviour OpenApiSpex.OpenApi

  alias OpenApiSpex.Components
  alias OpenApiSpex.Info
  alias OpenApiSpex.License
  alias OpenApiSpex.OpenApi
  alias OpenApiSpex.Paths
  alias OpenApiSpex.SecurityScheme
  alias OpenApiSpex.Server
  alias OpenApiSpex.Tag

  @impl OpenApi
  def spec do
    %OpenApi{
      info: %Info{
        title: "JWT Elixir API",
        version: to_string(Application.spec(:jwt_elixir, :vsn) || "dev"),
        description: """
        JWT authentication with rotating refresh tokens, built with Elixir and Phoenix.

        1. `POST /api/v1/auth/register` or `/auth/login` returns an access token and a refresh token.
        2. Send the access token as `Authorization: Bearer <token>` (click **Authorize**).
        3. When it expires, `POST /api/v1/auth/refresh` returns a new pair.

        Errors use RFC 9457 Problem Details (`application/problem+json`).
        """,
        license: %License{name: "MIT", url: "https://opensource.org/license/mit"}
      },
      servers: [%Server{url: "/", description: "This server"}],
      paths: Paths.from_router(JwtElixirWeb.Router),
      tags: [
        %Tag{name: "Authentication", description: "Accounts, tokens and sessions"},
        %Tag{name: "Users", description: "The signed-in user"},
        %Tag{name: "Hotels", description: "Sample protected resource"},
        %Tag{name: "Operations", description: "Health and monitoring"}
      ],
      components: %Components{
        securitySchemes: %{
          "bearerAuth" => %SecurityScheme{
            type: "http",
            scheme: "bearer",
            bearerFormat: "JWT",
            description: "The `access_token` returned by register, login or refresh."
          }
        }
      }
    }
    |> OpenApiSpex.resolve_schema_modules()
  end
end
