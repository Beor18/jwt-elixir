defmodule JwtElixirWeb.Schemas.Problem do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "Problem",
    description: "An error, as RFC 9457 Problem Details.",
    type: :object,
    properties: %{
      type: %Schema{type: :string, example: "about:blank"},
      title: %Schema{type: :string, example: "Unauthorized"},
      status: %Schema{type: :integer, example: 401},
      detail: %Schema{type: :string, example: "Invalid email or password."},
      instance: %Schema{type: :string, example: "/api/v1/auth/login"},
      request_id: %Schema{
        type: :string,
        description: "Same value as the x-request-id response header."
      }
    },
    required: [:type, :title, :status]
  })
end
