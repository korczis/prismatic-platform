defmodule PrismaticStats.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_stats,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticStats.Application, []}
    ]
  end

  defp deps do
    [
      {:file_system, "~> 1.0"},
      {:jason, "~> 1.4"}
    ]
  end
end