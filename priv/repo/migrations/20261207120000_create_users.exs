defmodule JwtElixir.Repo.Migrations.CreateUsers do
  use Ecto.Migration

  def change do
    # Case-insensitive text: "Ada@Example.com" and "ada@example.com" collide.
    execute "CREATE EXTENSION IF NOT EXISTS citext", ""

    create table(:users) do
      add :email, :citext, null: false
      add :password_hash, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:email])
  end
end
