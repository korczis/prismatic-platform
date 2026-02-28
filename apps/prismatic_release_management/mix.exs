defmodule PrismaticReleaseManagement.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_release_management,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      elixirc_options: [warnings_as_errors: true],
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Quality
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls],

      # Documentation
      name: "PrismaticReleaseManagement",
      source_url: "https://github.com/korczis/prismatic-platform",
      docs: [
        main: "PrismaticReleaseManagement",
        extras: ["README.md", "CLAUDE.md"]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticReleaseManagement.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  defp deps do
    [
      # Internal dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},

      # Git operations - using built-in System.cmd("git", args)
      # Semantic versioning - using Version module built-in
      # Template processing - using built-in EEx module

      # JSON handling
      {:jason, "~> 1.4"},

      # HTTP client for GitHub/GitLab APIs
      {:req, "~> 0.5"},

      # Development and testing
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:stream_data, "~> 1.0", only: [:test, :dev]}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      quality: ["format", "credo --strict", "dialyzer"],
      "quality.ci": ["format --check-formatted", "credo --strict", "dialyzer"]
    ]
  end

  defp dialyzer do
    [
      plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
      plt_add_apps: [:mix, :ex_unit],
      flags: [
        :error_handling,
        :unknown,
        :unmatched_returns,
        :underspecs
      ]
    ]
  end
end