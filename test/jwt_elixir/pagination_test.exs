defmodule JwtElixir.PaginationTest do
  use ExUnit.Case, async: true

  alias JwtElixir.Pagination

  doctest Pagination

  test "uses defaults" do
    assert {:ok, %Pagination{page: 1, page_size: 20}} = Pagination.new(%{})
  end

  test "rejects values out of range or not numeric" do
    for params <- [
          %{"page" => "0"},
          %{"page" => "1000001"},
          %{"page" => "99999999999999999999"},
          %{"page_size" => "0"},
          %{"page_size" => "101"},
          %{"page" => "x"}
        ] do
      assert {:error, %Ecto.Changeset{valid?: false}} = Pagination.new(params)
    end
  end
end
