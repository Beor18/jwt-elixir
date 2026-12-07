defmodule JwtElixirWeb.Schemas.HotelParams do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "HotelParams",
    description: "Fields of a hotel. Every field is required on create and optional on update.",
    type: :object,
    properties: %{
      name: %Schema{type: :string, minLength: 2, maxLength: 120},
      price: %Schema{
        oneOf: [
          %Schema{type: :string, pattern: "^\\d+(\\.\\d+)?$"},
          %Schema{type: :number, minimum: 0}
        ],
        description: "Price per night. Rounded to 2 decimals. A string avoids float rounding."
      }
    },
    example: %{"name" => "Hotel Iguazú", "price" => "129.90"}
  })
end
