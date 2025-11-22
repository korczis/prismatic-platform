defmodule PrismaticStorageEcto.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_storage_ecto,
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
      extra_applications: [:logger, :ecto, :postgrex]
    ]
  end

  defp deps do
    [
      {:ecto, "~> 3.13"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, "~> 0.19"},
      {:jason, "~> 1.2"},
      {:prismatic_storage_core, in_umbrella: true}
    ]
  end
end