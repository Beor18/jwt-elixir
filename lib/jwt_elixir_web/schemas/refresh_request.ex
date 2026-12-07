defmodule JwtElixirWeb.Schemas.RefreshRequest do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "RefreshRequest",
    type: :object,
    properties: %{
      refresh_token: %Schema{
        type: :string,
        pattern: "^rt_[A-Za-z0-9_-]+$",
        description: "The refresh token from the last register, login or refresh call."
      }
    },
    required: [:refresh_token],
    example: %{
      "refresh_token" => "rt_l2y5mY0x0kq3p3m5nQh4Vw8rA1b2c3d4e5f6g7h8i9j0k1l2m3n4o5p6q7r8s9t0u"
    }
  })
end
