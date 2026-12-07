defmodule JwtElixirWeb.Schemas.ValidationProblem do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "ValidationProblem",
    description: "A Problem with the validation errors of each field.",
    allOf: [
      JwtElixirWeb.Schemas.Problem,
      %Schema{
        type: :object,
        properties: %{
          errors: %Schema{
            type: :object,
            additionalProperties: %Schema{type: :array, items: %Schema{type: :string}},
            example: %{"email" => ["has already been taken"]}
          }
        },
        required: [:errors]
      }
    ]
  })
end
