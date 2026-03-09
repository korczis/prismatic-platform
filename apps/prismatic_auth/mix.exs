defmodule PrismaticAuth.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_auth,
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
      description: """
      Prismatic Authorization Engine - ACL/RBAC/ABAC authorization system.
      Absorbed from casbin-ex patterns with native Prismatic integration.
      """
    ]
  end

  def application do
    [
      mod: {PrismaticAuth.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      {:jason, "~> 1.2"},
      {:nimble_parsec, "~> 1.4"}
    ]
  end

  defp aliases do
    []
  end
end
