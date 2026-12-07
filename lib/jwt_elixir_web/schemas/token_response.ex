defmodule JwtElixirWeb.Schemas.TokenResponse do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "TokenResponse",
    description: """
    A new token pair. Send `access_token` as `Authorization: Bearer <access_token>`.
    When it expires, exchange `refresh_token` at `/api/v1/auth/refresh`. Each
    refresh token works once: always keep the newest one.
    """,
    type: :object,
    properties: %{
      data: %Schema{
        type: :object,
        properties: %{
          token_type: %Schema{type: :string, enum: ["Bearer"]},
          access_token: %Schema{type: :string, description: "JWT signed with HS512."},
          expires_in: %Schema{
            type: :integer,
            description: "Seconds until the access token expires.",
            example: 900
          },
          refresh_token: %Schema{type: :string, pattern: "^rt_[A-Za-z0-9_-]+$"},
          refresh_token_expires_in: %Schema{
            type: :integer,
            description: "Seconds until the refresh token expires if it is not used.",
            example: 604_800
          },
          user: JwtElixirWeb.Schemas.User
        },
        required: [
          :token_type,
          :access_token,
          :expires_in,
          :refresh_token,
          :refresh_token_expires_in,
          :user
        ],
        additionalProperties: false
      }
    },
    required: [:data]
  })
end
