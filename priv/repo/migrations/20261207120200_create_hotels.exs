defmodule JwtElixir.Repo.Migrations.CreateHotels do
  use Ecto.Migration

  def change do
    create table(:hotels) do
      add :name, :string, size: 120, null: false
      # Money is never a float.
      add :price, :numeric, precision: 10, scale: 2, null: false
      add :owner_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create index(:hotels, [:owner_id])
    create index(:hotels, [:inserted_at, :id])
    create constraint(:hotels, :price_must_not_be_negative, check: "price >= 0")
  end
end
