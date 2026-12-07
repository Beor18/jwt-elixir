defmodule JwtElixirWeb.Schemas.HotelResponse do
  @moduledoc false
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "HotelResponse",
    type: :object,
    properties: %{data: JwtElixirWeb.Schemas.Hotel},
    required: [:data]
  })
end
