defmodule PrismaticAcademy.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_academy,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      aliases: aliases(),
      docs: docs(),
      dialyzer: [
        plt_add_deps: :app_tree,
        plt_add_apps: [:mix],
        check_plt: true,
        ignore_warnings: ".dialyzer_ignore.exs"
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticAcademy.Application, []}
    ]
  end

  # Run "mix help deps" to get examples of dependencies.
  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:ecto_sql, "~> 3.11"},
      {:postgrex, ">= 0.0.0"},

      # Umbrella dependencies
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ecto, in_umbrella: true},
      {:prismatic_labs, in_umbrella: true},
      {:prismatic, in_umbrella: true},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "compile"],
      test: ["test --warnings-as-errors"],
      "test.watch": ["test.watch --warnings-as-errors"],
      quality: ["compile --warnings-as-errors", "format --check-formatted", "credo", "dialyzer"],
      "quality.fix": ["format", "credo --strict --fix"]
    ]
  end

  defp docs do
    [
      name: "Prismatic Academy",
      source_url: "https://github.com/korczis/prismatic-platform",
      main: "PrismaticAcademy",
      extras: ["README.md", "CLAUDE.md"]
    ]
  end
end
