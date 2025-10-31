defmodule PrismaticClaude.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :prismatic_claude,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env())
    ]
  end

  def cli do
    [
      preferred_envs: [
        "prismatic.claude.validate": :test,
        "prismatic.claude.import": :dev,
        "prismatic.claude.export": :dev,
        "prismatic.claude.merge": :dev
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticClaude.Application, []}
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:yaml_elixir, "~> 2.9"},
      {:ymlr, "~> 5.0"},
      {:ex_json_schema, "~> 0.10"},
      {:elixir_uuid, "~> 1.1"},
      {:telemetry, "~> 1.0"},
      {:phoenix_pubsub, "~> 2.1"},
      {:finch, "~> 0.16"},
      {:plug, "~> 1.15"}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]
end
