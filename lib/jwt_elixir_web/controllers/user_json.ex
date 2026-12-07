defmodule JwtElixirWeb.UserJSON do
  @moduledoc false

  alias JwtElixir.Accounts.User

  @doc "Renders a single user."
  def show(%{user: user}), do: %{data: data(user)}

  @doc "The public fields of a user. The password hash never leaves the server."
  def data(%User{} = user) do
    %{id: user.id, email: user.email, inserted_at: user.inserted_at}
  end
end
