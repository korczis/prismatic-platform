defmodule PrismaticStorageCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_storage_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticStorageCore.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Required dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},

      # Testing dependencies
      {:stream_data, "~> 1.1", only: [:test, :dev]},

      # Documentation generation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end
end
