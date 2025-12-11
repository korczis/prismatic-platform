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
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticStorageKuzudb.Application, []}
    ]
  end

  defp deps do
    [
      # Core storage traits and protocols
      {:prismatic_storage_core, in_umbrella: true},

      # Graph database dependencies - KuzuDB NIF driver
      # PRODUCTION FIX (2025-12-11): Enable in production with optional runtime detection
      # Graceful fallback when GLIBC 2.38 not available
      {:kuzu_nif, "~> 0.10.1", optional: true},
      {:jason, "~> 1.2"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end
end
