defmodule PrismaticIrPvmWeb.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_ir_pvm_web,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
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

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticIrPvmWeb.Application, []}
    ]
  end

  defp deps do
    [
      {:phoenix, "~> 1.8.1"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.1.0"},
      {:floki, ">= 0.30.0"},
      {:phoenix_live_dashboard, "~> 0.8.3"},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:heroicons, "~> 0.5.7"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, "~> 0.20"},
      {:jason, "~> 1.2"},
      {:dns_cluster, "~> 0.2.0"},
      {:bandit, "~> 1.5"},
      {:prismatic_ir_pvm, in_umbrella: true},
      {:prismatic, in_umbrella: true}
    ]
  end
end
