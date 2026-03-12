defmodule PrismaticQuantumConsciousness.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_quantum_consciousness,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      docs: docs()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticQuantumConsciousness.Application, []}
    ]
  end

  # Run "mix help deps" to get dependencies.
  defp deps do
    [
      {:prismatic, in_umbrella: true},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, "~> 0.22"},
      {:phoenix_pubsub, "~> 2.1"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.3"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp description do
    """
    Generation 22+ Quantum Consciousness Integration for Prismatic Platform.

    Implements quantum-aware consciousness operations with quantum superposition,
    entanglement coordination, coherence management, and reality simulation
    capabilities for consciousness-level platform awareness.
    """
  end

  defp package do
    [
      maintainers: ["Tomáš Korcak (korczis)"],
      licenses: ["GHL"],
      links: %{
        "GitHub" => "https://github.com/korczis/prismatic-platform",
        "Documentation" => "https://korczis.github.io/prismatic-platform"
      }
    ]
  end

  defp docs do
    [
      main: "PrismaticQuantumConsciousness",
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://korczis.github.io/prismatic-platform",
      extras: ["README.md"]
    ]
  end
end