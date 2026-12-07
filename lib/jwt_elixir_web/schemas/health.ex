defmodule JwtElixirWeb.Schemas.Health do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "Health",
    type: :object,
    properties: %{
      status: %Schema{type: :string, enum: ["ok", "error"]},
      checks: %Schema{
        type: :object,
        properties: %{database: %Schema{type: :string, enum: ["ok", "unreachable"]}}
      },
      version: %Schema{type: :string, example: "2.0.0"}
    },
    required: [:status, :checks, :version]
  })
end
