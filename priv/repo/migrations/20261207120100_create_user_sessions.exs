defmodule JwtElixir.Repo.Migrations.CreateUserSessions do
  use Ecto.Migration

  def change do
    create table(:user_sessions) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      # SHA-256 of the current refresh token secret. Never the token itself.
      add :refresh_token_hash, :binary, null: false
      add :refresh_token_expires_at, :utc_datetime, null: false
      add :expires_at, :utc_datetime, null: false
      add :last_refreshed_at, :utc_datetime
      add :revoked_at, :utc_datetime
      add :revoked_reason, :string

      timestamps(type: :utc_datetime)
    end

    create index(:user_sessions, [:user_id])
    create index(:user_sessions, [:refresh_token_expires_at])
    create index(:user_sessions, [:revoked_at], where: "revoked_at IS NOT NULL")
  end
end
