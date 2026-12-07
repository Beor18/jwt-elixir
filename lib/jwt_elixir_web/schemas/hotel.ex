defmodule JwtElixirWeb.Schemas.Hotel do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "Hotel",
    type: :object,
    properties: %{
      id: %Schema{type: :string, format: :uuid},
      name: %Schema{type: :string, example: "Hotel Iguazú"},
      price: %Schema{
        type: :string,
        format: :decimal,
        pattern: "^\\d+\\.\\d{2}$",
        description: "Price per night as a decimal string, to avoid floating point errors.",
        example: "129.90"
      },
      owner_id: %Schema{type: :string, format: :uuid},
      inserted_at: %Schema{type: :string, format: :"date-time"},
      updated_at: %Schema{type: :string, format: :"date-time"}
    },
    required: [:id, :name, :price, :owner_id, :inserted_at, :updated_at],
    additionalProperties: false
  })
end
