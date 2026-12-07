defmodule JwtElixirWeb.Schemas.PaginationMeta do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "PaginationMeta",
    type: :object,
    properties: %{
      page: %Schema{type: :integer, minimum: 1, example: 1},
      page_size: %Schema{type: :integer, minimum: 1, maximum: 100, example: 20},
      total_entries: %Schema{type: :integer, minimum: 0, example: 42},
      total_pages: %Schema{type: :integer, minimum: 0, example: 3}
    },
    required: [:page, :page_size, :total_entries, :total_pages],
    additionalProperties: false
  })
end
