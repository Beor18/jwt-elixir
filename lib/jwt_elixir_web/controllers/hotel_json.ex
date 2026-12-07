defmodule JwtElixirWeb.HotelJSON do
  @moduledoc false

  alias JwtElixir.Hotels.Hotel

  @doc "Renders a page of hotels with its pagination metadata."
  def index(%{page: page}) do
    %{
      data: Enum.map(page.entries, &data/1),
      meta: Map.take(page, [:page, :page_size, :total_entries, :total_pages])
    }
  end

  @doc "Renders a single hotel."
  def show(%{hotel: hotel}), do: %{data: data(hotel)}

  defp data(%Hotel{} = hotel) do
    %{
      id: hotel.id,
      name: hotel.name,
      price: Decimal.to_string(hotel.price, :normal),
      owner_id: hotel.owner_id,
      inserted_at: hotel.inserted_at,
      updated_at: hotel.updated_at
    }
  end
end
