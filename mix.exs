defmodule JwtElixir.MixProject do
  use Mix.Project

  @version "2.0.0"
  @source_url "https://github.com/Beor18/jwt-elixir"

  def project do
    [
      app: :jwt_elixir,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      elixirc_options: [warnings_as_errors: ci?()],
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      listeners: [Phoenix.CodeReloader],
      test_coverage: test_coverage(),
      dialyzer: dialyzer(),
      name: "JwtElixir",
      source_url: @source_url,
      docs: docs()
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {JwtElixir.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test, check: :test, "test.cover": :test]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp ci?, do: System.get_env("CI") in ~w(true 1)

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      # Web
      {:phoenix, "~> 1.8.17"},
      {:bandit, "~> 1.15"},
      {:jason, "~> 1.4"},
      {:corsica, "~> 2.1"},

      # Data
      {:phoenix_ecto, "~> 4.7"},
      {:ecto_sql, "~> 3.15"},
      {:postgrex, "~> 0.23"},

      # Auth & security
      {:guardian, "~> 2.5"},
      {:argon2_elixir, "~> 5.0"},
      {:hammer, "~> 7.6"},

      # API documentation (OpenAPI 3)
      {:open_api_spex, "~> 3.22"},

      # Observability
      {:telemetry_metrics, "~> 1.2"},
      {:telemetry_poller, "~> 1.3"},

      # Tooling (never shipped to production)
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.14", only: [:dev, :test], runtime: false},
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.40", only: :dev, runtime: false}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  #
  #     $ mix setup   # install deps and prepare the database
  #     $ mix check   # run every quality gate that CI runs
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "openapi.export": [
        "openapi.spec.json --spec JwtElixirWeb.ApiSpec --pretty --no-vendor-extensions docs/openapi.json"
      ],
      precommit: [
        "compile --warnings-as-errors",
        "deps.unlock --unused",
        "format",
        "test"
      ],
      check: [
        "compile --warnings-as-errors --force",
        "deps.unlock --check-unused",
        "format --check-formatted",
        "credo --strict",
        "sobelow --config",
        "deps.audit",
        "test --cover --warnings-as-errors"
      ]
    ]
  end

  defp test_coverage do
    [
      summary: [threshold: 90],
      ignore_modules: [
        JwtElixir.Release,
        JwtElixirWeb.Telemetry,
        ~r/^JwtElixirWeb\.Schemas\./,
        ~r/^Inspect\./
      ]
    ]
  end

  defp dialyzer do
    [
      plt_local_path: "priv/plts",
      plt_core_path: "priv/plts",
      plt_add_apps: [:mix, :ex_unit],
      flags: [:error_handling, :extra_return, :missing_return, :unknown]
    ]
  end

  defp docs do
    [
      main: "readme",
      source_ref: "v#{@version}",
      extras: [
        "README.md": [title: "Overview"],
        "docs/authentication.md": [title: "Authentication design"],
        "CHANGELOG.md": [title: "Changelog"]
      ],
      # The README links to repository files (LICENSE, Dockerfile...) that
      # resolve on GitHub but are not pages of the generated docs.
      skip_undefined_reference_warnings_on: ["README.md"],
      groups_for_modules: [
        Accounts: [~r/^JwtElixir\.Accounts/, JwtElixir.Guardian],
        Hotels: [~r/^JwtElixir\.Hotels/],
        Web: [~r/^JwtElixirWeb\.(?!Schemas)/],
        "OpenAPI schemas": [~r/^JwtElixirWeb\.Schemas/]
      ]
    ]
  end
end
