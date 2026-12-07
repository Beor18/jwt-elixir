defmodule JwtElixirWeb.Schemas.User do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "User",
    type: :object,
    properties: %{
      id: %Schema{type: :string, format: :uuid},
      email: %Schema{type: :string, format: :email},
      inserted_at: %Schema{type: :string, format: :"date-time"}
    },
    required: [:id, :email, :inserted_at],
    additionalProperties: false,
    example: %{
      "id" => "0194f1c2-7d3a-7c55-b0a4-5f1e8f2b9a10",
      "email" => "ada@example.com",
      "inserted_at" => "2026-12-07T12:00:00Z"
    }
  })
end
