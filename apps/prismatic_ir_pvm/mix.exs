defmodule PrismaticIrPvm.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_ir_pvm,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      elixirc_options: [debug_info: true],
      releases: releases()
    ]
  end

  def application do
    [
      mod: {PrismaticIrPvm.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # MCP Client and Blackboard (production implementation - replaces stubs)
      {:prismatic_mcp, in_umbrella: true},
      # Core shared modules including SessionContext.IRBridge
      {:prismatic_core, in_umbrella: true},
      # Storage layer for reasoning state and snapshots
      {:prismatic_storage, in_umbrella: true},
      {:jason, "~> 1.4"},
      {:req, "~> 0.5"},
      {:ecto_sql, "~> 3.12"},
      {:postgrex, "~> 0.19"},
      {:httpoison, "~> 2.0"},
      {:floki, "~> 0.35"},
      {:poolboy, "~> 1.5"},
      {:ex_machina, "~> 2.7", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:propcheck, "~> 1.4", only: :test}
    ]
  end

  defp aliases do
    [
      test: "test --no-start"
    ]
  end

  defp releases do
    [
      prismatic_ir_pvm: [
        include_executables_for: [:unix],
        applications: [
          prismatic_ir_pvm: :permanent
        ],
        steps: [:assemble, :tar],
        overlays: ["rel/overlays"]
      ]
    ]
  end
end
