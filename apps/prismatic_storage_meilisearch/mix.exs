defmodule PrismaticStorageMeilisearch.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_storage_meilisearch,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticStorageMeilisearch.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core storage traits and protocols
      {:prismatic_storage_core, in_umbrella: true},

      # Meilisearch dependencies
      {:req, "~> 0.5"},
      {:jason, "~> 1.2"},

      # Testing dependencies
      {:bypass, "~> 2.1", only: :test},
      {:plug, "~> 1.15", only: :test},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end
end
