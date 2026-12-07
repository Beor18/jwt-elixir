defmodule JwtElixirWeb.Schemas.HotelListResponse do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "HotelListResponse",
    type: :object,
    properties: %{
      data: %Schema{type: :array, items: JwtElixirWeb.Schemas.Hotel},
      meta: JwtElixirWeb.Schemas.PaginationMeta
    },
    required: [:data, :meta]
  })
end
