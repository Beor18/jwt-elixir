defmodule JwtElixir.Accounts.Scope do
  @moduledoc """
  Who is making the request, following the Phoenix 1.8 *scope* convention.

  The web layer builds a scope from the verified access token and passes it
  as the first argument to every context function that acts on behalf of a
  user. Contexts never read the connection, and authorization rules live next
  to the data they protect.
  """

  alias JwtElixir.Accounts.User

  @type t :: %__MODULE__{user: User.t() | nil, session_id: Ecto.UUID.t() | nil}

  defstruct user: nil, session_id: nil

  @doc "Builds the scope for `user` signed in through `session_id`."
  @spec for_user(User.t() | nil, Ecto.UUID.t() | nil) :: t() | nil
  def for_user(user, session_id \\ nil)
  def for_user(%User{} = user, session_id), do: %__MODULE__{user: user, session_id: session_id}
  def for_user(nil, _session_id), do: nil
end
