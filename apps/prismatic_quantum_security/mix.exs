defmodule PrismaticQuantumSecurity.MixProject do
  use Mix.Project

  @description "Generation 21+ Quantum Security Foundation"
  @version "1.0.0"

  # Conditional compilation mode based on environment
  @quantum_mode System.get_env("PRISMATIC_QUANTUM_MODE", "precompiled")

  def project do
    base_config = [
      app: :prismatic_quantum_security,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      description: @description,
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls, minimum_coverage: 95],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        flags: [:error_handling, :race_conditions, :underspecs, :unknown]
      ]
    ]

    # Conditionally add Rustler compilation based on mode
    case @quantum_mode do
      "source" ->
        Keyword.merge(base_config,
          compilers: [:rustler] ++ Mix.compilers(),
          rustler_crates: rustler_crates()
        )

      _ ->
        base_config
    end
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticQuantumSecurity.Application, []}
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

  defp deps do
    base_deps = [
      # Core dependencies
      {:prismatic_core, in_umbrella: true},

      # Quantum cryptography dependencies
      {:telemetry, "~> 1.2"},
      {:jason, "~> 1.4"},

      # Quality and testing
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:excoveralls, "~> 0.18", only: :test}
    ]

    # Conditionally add Rustler dependency
    case @quantum_mode do
      "source" ->
        base_deps ++
          [
            {:rustler, "~> 0.34 or ~> 0.35 or ~> 0.36 or ~> 0.37"},
            {:rustler_precompiled, "~> 0.8"}
          ]

      _ ->
        base_deps ++
          [
            {:rustler_precompiled, "~> 0.8"}
          ]
    end
  end

  defp rustler_crates do
    [
      prismatic_quantum_native: [
        path: "native/prismatic_quantum_native",
        mode: rustler_mode(Mix.env())
      ]
    ]
  end

  defp rustler_mode(:prod), do: :release
  defp rustler_mode(_), do: :debug

  defp aliases do
    [
      setup: ["deps.get", "compile"],
      quality: [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "dialyzer"
      ],
      "test.quantum": ["test --only quantum_security"],
      "bench.quantum": ["run bench/quantum_crypto_bench.exs"],
      "quantum.self_test": ["run -e 'PrismaticQuantumSecurity.self_test()'"]
    ]
  end
end
