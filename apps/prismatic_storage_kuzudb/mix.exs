defmodule PrismaticStorageKuzudb.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_storage_kuzudb,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Specifies which paths to compile per environment
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticStorageKuzudb.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core storage traits and protocols
      {:prismatic_storage_core, in_umbrella: true},

      # KuzuDB dependencies (using HTTP interface)
      {:req, "~> 0.5"},
      {:jason, "~> 1.2"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end
end
