defmodule PrismaticPerimeterCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_perimeter_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :telemetry, :public_key, :crypto],
      mod: {PrismaticPerimeterCore.Application, []}
    ]
  end

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      {:prismatic_storage, in_umbrella: true},
      {:prismatic_3nl, in_umbrella: true},
      {:prismatic_safety, in_umbrella: true},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.3"},
      {:gen_stage, "~> 1.2"},
      {:flow, "~> 1.2"},
      {:broadway, "~> 1.1"},
      {:uuid, "~> 1.1"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp aliases do
    [
      test: "test --no-start"
    ]
  end
end
