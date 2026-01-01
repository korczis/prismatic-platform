defmodule PrismaticPrisc.MixProject do
  @moduledoc """
  PriSC - Prismatic Succession Control
  Grand Finale Dead-Man Switch System

  A cryptographically verifiable dead-man switch with Guardian Council governance,
  controlled secret release, and NI-12 life status verdicts.
  """

  use Mix.Project

  def project do
    [
      app: :prismatic_prisc,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      elixirc_paths: elixirc_paths(Mix.env()),
      test_coverage: [tool: ExCoveralls]
    ]
  end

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

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticPrisc.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:social_vault, in_umbrella: true},

      # Database
      {:ecto_sql, "~> 3.12"},
      {:postgrex, "~> 0.19"},

      # State machine
      {:gen_state_machine, "~> 3.0"},

      # Encryption
      {:cloak, "~> 1.1"},
      {:cloak_ecto, "~> 1.2"},

      # Validation
      {:typed_struct, "~> 0.3"},

      # Testing
      {:mox, "~> 1.0", only: :test},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test --trace"]
    ]
  end
end
