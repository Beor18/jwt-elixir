defmodule JwtElixirWeb.ApiSpecTest do
  use ExUnit.Case, async: true

  alias JwtElixirWeb.ApiSpec

  doctest JwtElixirWeb.ProblemDetails

  @spec_file Path.expand("../../docs/openapi.json", __DIR__)

  test "documents every API route" do
    documented =
      for {path, item} <- ApiSpec.spec().paths,
          {method, %OpenApiSpex.Operation{}} <- Map.from_struct(item),
          into: MapSet.new(),
          do: {method, path}

    routed =
      for %{path: "/api/" <> _ = path, verb: verb, plug: plug} <- JwtElixirWeb.Router.__routes__(),
          not String.starts_with?(inspect(plug), "OpenApiSpex"),
          into: MapSet.new(),
          do: {verb, String.replace(path, ~r/:(\w+)/, "{\\1}")}

    assert documented == routed
  end

  test "every operation id is unique and every protected one documents 401" do
    operations =
      for {_path, item} <- ApiSpec.spec().paths,
          {_method, %OpenApiSpex.Operation{} = operation} <- Map.from_struct(item),
          do: operation

    ids = Enum.map(operations, & &1.operationId)
    assert ids == Enum.uniq(ids)

    for %{security: [_ | _]} = operation <- operations do
      assert Map.has_key?(operation.responses, 401), "#{operation.operationId} lacks a 401"
    end
  end

  test "docs/openapi.json is up to date (run `mix openapi.export`)" do
    current =
      ApiSpec.spec()
      |> OpenApiSpex.OpenApi.to_map(vendor_extensions: false)
      |> Jason.encode!()
      |> Jason.decode!()

    assert Jason.decode!(File.read!(@spec_file)) == current
  end
end
