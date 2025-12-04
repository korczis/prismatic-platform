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
    if Mix.env() == :prod do
      # EMERGENCY FIX (2025-12-03): Disable in production
      # KuzuDB NIF requires GLIBC 2.38, but Debian bookworm-slim provides 2.36
      # This prevents application startup crash
      [
        extra_applications: [:logger]
        # mod: {PrismaticStorageKuzudb.Application, []} # DISABLED
      ]
    else
      [
        extra_applications: [:logger],
        mod: {PrismaticStorageKuzudb.Application, []}
      ]
    end
  end

  defp deps do
    [
      # Core storage traits and protocols
      {:prismatic_storage_core, in_umbrella: true},

      # Graph database dependencies - KuzuDB NIF driver
      # EMERGENCY FIX (2025-12-03): Only load in dev/test
      # Requires GLIBC 2.38 which Debian bookworm-slim doesn't provide
      {:kuzu_nif, "~> 0.10.1", only: [:dev, :test]},
      {:jason, "~> 1.2"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end
end
