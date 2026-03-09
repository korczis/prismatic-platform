defmodule PrismaticTestVersioning.MixProject do
  use Mix.Project

  @version "1.0.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_test_versioning,
      version: @version,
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
      docs: docs(),
      name: "PrismaticTestVersioning",
      description: "Versioned test fixtures and enforcement tracking system for Prismatic Platform",
      package: package()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticTestVersioning.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Platform dependencies
      {:prismatic_core, in_umbrella: true},

      # YAML parsing
      {:yaml_elixir, "~> 2.9"},

      # JSON schema validation
      {:ex_json_schema, "~> 0.10"},

      # Testing
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test},

      # Documentation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end

  defp aliases do
    [
      # NMND: Coverage enforcement aliases
"test.coverage": ["coveralls.html --warnings-as-errors"],
"test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
"test.enforce": ["test --cover --warnings-as-errors", "coveralls"],

      test: ["test --trace"]
    ]
  end

  defp docs do
    [
      main: "readme",
      source_url: @source_url,
      extras: ["README.md", "CHANGELOG.md"]
    ]
  end

  defp package do
    [
      files: ~w(lib mix.exs README.md CHANGELOG.md),
      maintainers: ["Prismatic Team"],
      licenses: ["MIT"]
    ]
  end
end
