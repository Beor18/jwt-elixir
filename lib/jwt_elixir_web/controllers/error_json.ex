defmodule JwtElixirWeb.ErrorJSON do
  @moduledoc """
  Renders errors raised outside controller actions (unknown routes,
  unhandled exceptions) with the same Problem Details shape as every other
  error. Configured as `render_errors` in `config/config.exs`.
  """

  alias JwtElixirWeb.ProblemDetails

  @doc false
  def render(template, assigns) do
    code =
      case assigns do
        %{status: status} when is_integer(status) -> status
        _ -> template |> Path.rootname() |> String.to_integer()
      end

    ProblemDetails.build(assigns[:conn], code)
  end
end
