defmodule PrismaticVault.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_vault,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticVault.Application, []}
    ]
  end

  defp deps do
    [
      {:vault, "~> 0.2.0"},
      {:jason, "~> 1.2"},
      {:cachex, "~> 3.6"}
    ]
  end
end
