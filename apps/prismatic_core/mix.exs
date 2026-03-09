defmodule PrismaticCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
test_coverage: [
  tool: ExCoveralls,
  minimum_coverage: 100,
  output: "cover",
  html_output: "cover",
  export: "none",
  fail_on_minimum: true
],
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {PrismaticCore.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      # Database and persistence
      {:ecto, "~> 3.13"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, ">= 0.0.0"},

      # Serialization and data handling
      {:jason, "~> 1.2"},

      # Web and HTTP support
      {:plug, "~> 1.15"},
      {:plug_crypto, "~> 2.0"},

      # JWT support
      {:joken, "~> 2.6"},

      # Distributed systems support
      {:phoenix_pubsub, "~> 2.1"},

      # Caching and performance
      {:ets, "~> 0.9.0"},

      # Streaming and parallel processing
      {:flow, "~> 1.2"},
      {:gen_stage, "~> 1.2"},

      # Documentation and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},

      # Code quality (required for custom Credo checks)
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  defp aliases do
    [
      # NMND: Coverage enforcement aliases
"test.coverage": ["coveralls.html --warnings-as-errors"],
"test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
"test.enforce": ["test --cover --warnings-as-errors", "coveralls"],

      setup: ["deps.get"],
      test: ["test"]
    ]
  end
end
