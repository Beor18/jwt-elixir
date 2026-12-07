defmodule JwtElixir.HotelsFixtures do
  @moduledoc """
  Test helpers for creating hotels through `JwtElixir.Hotels`.
  """

  alias JwtElixir.Accounts.Scope

  def valid_hotel_attributes(attrs \\ %{}) do
    Map.merge(
      %{"name" => "Hotel #{System.unique_integer([:positive])}", "price" => "129.90"},
      attrs
    )
  end

  def hotel_fixture(%Scope{} = scope, attrs \\ %{}) do
    {:ok, hotel} = JwtElixir.Hotels.create_hotel(scope, valid_hotel_attributes(attrs))
    hotel
  end
end
