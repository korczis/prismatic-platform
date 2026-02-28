defmodule PrismaticEvil.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_evil,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      name: "Prismatic Evil",
      description: description(),
      docs: docs(),
      dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}]
    ]
  end

  def application do
    [
      mod: {PrismaticEvil.Application, []},
      extra_applications: [:logger, :runtime_tools]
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

  defp description do
    """
    Dark Epistemic Research Framework - Experimental/Educational

    Comprehensive study of epistemic system failure modes, cognitive warfare patterns,
    manipulation techniques, and deception protocols. Designed for psychological research
    and AI safety analysis.

    WARNING: This is a research tool for studying adversarial epistemic patterns.
    """
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core Prismatic Dependencies - Full Integration
      {:prismatic_core, in_umbrella: true},
      {:prismatic_safety, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_bifurcation, in_umbrella: true},
      # Disabled: prismatic_logic and prismatic_epistemic not yet available in umbrella
      # {:prismatic_logic, in_umbrella: true},
      # {:prismatic_epistemic, in_umbrella: true},
      {:prismatic_traits, in_umbrella: true},
      {:prismatic_algorithms, in_umbrella: true},
      {:prismatic_deduction, in_umbrella: true},
      {:prismatic_manipulation, in_umbrella: true},
      {:prismatic_audit, in_umbrella: true},

      # Cognitive & Behavioral Analysis
      {:prismatic_agents, in_umbrella: true},
      # Disabled: prismatic_cognitive not yet available in umbrella
      # {:prismatic_cognitive, in_umbrella: true},

      # Storage for Research Data
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ets, in_umbrella: true},

      # Numerical Computing for Pattern Analysis
      {:nx, "~> 0.8"},
      {:scholar, "~> 0.3", optional: true},

      # Statistics & Probability
      {:statistics, "~> 0.6"},

      # Graph Analysis for Epistemic Networks
      {:libgraph, "~> 0.16"},

      # JSON Serialization
      {:jason, "~> 1.4"},

      # Temporal Analysis
      {:timex, "~> 3.7"},

      # Development & Testing - Real Tests, No Mocks
      {:stream_data, "~> 1.1", only: [:dev, :test]},
      {:benchee, "~> 1.3", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      "test.property": ["test --only property"],
      "test.integration": ["test --only integration"],
      "test.dark": ["test --only dark_epistemic"],
      quality: ["format --check-formatted", "credo --strict", "dialyzer"],
      "research.analyze": ["run -e 'PrismaticEvil.Research.analyze_all()'"],
      "research.report": ["run -e 'PrismaticEvil.Research.generate_report()'"]
    ]
  end

  defp docs do
    [
      main: "readme",
      output: "doc",
      formatters: ["html"],
      extras: [
        "README.md",
        "CLAUDE.md",
        "CHANGELOG.md",
        "docs/dark_epistemic_framework.md",
        "docs/cognitive_warfare_taxonomy.md",
        "docs/manipulation_patterns.md",
        "docs/ethical_framework.md"
      ],
      groups_for_extras: [
        "Getting Started": ~r/README/,
        "Research Framework": ~r/dark_epistemic|cognitive_warfare|manipulation/,
        "Ethics & Safety": ~r/ethical/,
        Reference: ~r/CHANGELOG|CLAUDE/
      ],
      groups_for_modules: [
        "Core API": [PrismaticEvil],
        "Dark Epistemic": [~r/^PrismaticEvil\.DarkEpistemic\./],
        "Cognitive Warfare": [~r/^PrismaticEvil\.CognitiveWarfare\./],
        "Manipulation": [~r/^PrismaticEvil\.Manipulation\./],
        "Deception": [~r/^PrismaticEvil\.Deception\./],
        "Exploitation": [~r/^PrismaticEvil\.Exploitation\./],
        "Countermeasures": [~r/^PrismaticEvil\.Countermeasures\./],
        "Research Tools": [~r/^PrismaticEvil\.Research\./]
      ],
      source_url: @source_url,
      source_ref: "v#{@version}",
      api_reference: true
    ]
  end
end
