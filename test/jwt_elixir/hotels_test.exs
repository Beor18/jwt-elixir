defmodule JwtElixir.HotelsTest do
  use JwtElixir.DataCase, async: true

  import JwtElixir.AccountsFixtures
  import JwtElixir.HotelsFixtures

  alias JwtElixir.Hotels
  alias JwtElixir.Hotels.Hotel
  alias JwtElixir.Pagination

  setup do
    %{scope: scope_fixture()}
  end

  describe "create_hotel/2" do
    test "makes the user in scope the owner", %{scope: scope} do
      assert {:ok, %Hotel{} = hotel} =
               Hotels.create_hotel(scope, %{"name" => "  Hotel Iguazú ", "price" => "129.9"})

      assert hotel.owner_id == scope.user.id
      assert hotel.name == "Hotel Iguazú"
      assert Decimal.equal?(hotel.price, Decimal.new("129.90"))
      assert Decimal.to_string(hotel.price, :normal) == "129.90"
    end

    test "ignores an owner_id sent by the client", %{scope: scope} do
      other = user_fixture()
      {:ok, hotel} = Hotels.create_hotel(scope, valid_hotel_attributes(%{"owner_id" => other.id}))

      assert hotel.owner_id == scope.user.id
    end

    test "accepts numbers and rounds to cents", %{scope: scope} do
      {:ok, hotel} = Hotels.create_hotel(scope, valid_hotel_attributes(%{"price" => 99.999}))
      assert Decimal.to_string(hotel.price, :normal) == "100.00"
    end

    test "validates the fields", %{scope: scope} do
      assert {:error, changeset} = Hotels.create_hotel(scope, %{"name" => "x", "price" => "-1"})

      assert %{
               name: ["should be at least 2 character(s)"],
               price: ["must be greater than or equal to 0"]
             } = errors_on(changeset)

      assert {:error, changeset} = Hotels.create_hotel(scope, %{"price" => "cheap"})
      assert %{name: ["can't be blank"], price: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "list_hotels/2" do
    test "returns pages, newest first", %{scope: scope} do
      hotels = for _ <- 1..3, do: hotel_fixture(scope)
      {:ok, pagination} = Pagination.new(%{"page_size" => "2"})

      page = Hotels.list_hotels(scope, pagination)

      assert %{page: 1, page_size: 2, total_entries: 3, total_pages: 2} = page
      assert length(page.entries) == 2

      {:ok, second} = Pagination.new(%{"page" => 2, "page_size" => 2})
      all_ids = Enum.map(page.entries ++ Hotels.list_hotels(scope, second).entries, & &1.id)
      assert Enum.sort(all_ids) == Enum.sort(Enum.map(hotels, & &1.id))
    end

    test "shows hotels of every user", %{scope: scope} do
      hotel_fixture(scope_fixture())
      {:ok, pagination} = Pagination.new(%{})

      assert %{total_entries: 1} = Hotels.list_hotels(scope, pagination)
    end
  end

  describe "get_hotel/2" do
    test "returns the hotel or nil", %{scope: scope} do
      hotel = hotel_fixture(scope)

      assert %Hotel{} = Hotels.get_hotel(scope, hotel.id)
      assert Hotels.get_hotel(scope, Ecto.UUID.generate()) == nil
      assert Hotels.get_hotel(scope, "1") == nil
    end
  end

  describe "update_hotel/3 and delete_hotel/2" do
    test "the owner can update and delete", %{scope: scope} do
      hotel = hotel_fixture(scope)

      assert {:ok, %Hotel{name: "Renamed"}} =
               Hotels.update_hotel(scope, hotel, %{"name" => "Renamed"})

      assert {:ok, %Hotel{}} = Hotels.delete_hotel(scope, hotel)
      assert Hotels.get_hotel(scope, hotel.id) == nil
    end

    test "other users cannot", %{scope: scope} do
      hotel = hotel_fixture(scope)
      intruder = scope_fixture()

      assert {:error, :forbidden} = Hotels.update_hotel(intruder, hotel, %{"name" => "Mine"})
      assert {:error, :forbidden} = Hotels.delete_hotel(intruder, hotel)
      assert %Hotel{name: name} = Hotels.get_hotel(scope, hotel.id)
      assert name == hotel.name
    end

    test "update validates the fields", %{scope: scope} do
      hotel = hotel_fixture(scope)
      assert {:error, %Ecto.Changeset{}} = Hotels.update_hotel(scope, hotel, %{"price" => "-5"})
    end
  end
end
