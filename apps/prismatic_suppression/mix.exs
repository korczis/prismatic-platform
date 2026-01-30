defmodule PrismaticSuppression.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_suppression,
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
      name: "Prismatic Suppression",
      description: description(),
      docs: docs(),
      dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}]
    ]
  end

  def application do
    [
      mod: {PrismaticSuppression.Application, []},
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
    Epistemic Suppression Engine - Research and Detection Framework

    Specialized module for DETECTING and ANALYZING epistemic suppression patterns.
    Studies how alternative interpretations, bifurcations, and reality plurality
    can be suppressed or hidden, for the purpose of PREVENTION and DEFENSE.

    CRITICAL: This is a RESEARCH and DETECTION tool ONLY. It models suppression
    mechanisms to enable their detection and prevention. It does NOT perform
    actual suppression operations.

    WARNING: All operations are research-mode only with full audit trails.
    """
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core Prismatic Dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_bifurcation, in_umbrella: true},
      {:prismatic_dark, in_umbrella: true},
      {:prismatic_evil, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_deduction, in_umbrella: true},
      {:prismatic_audit, in_umbrella: true},

      # Analysis and Computation
      {:statistics, "~> 0.6"},
      {:libgraph, "~> 0.16"},

      # JSON Serialization
      {:jason, "~> 1.4"},

      # Temporal Analysis
      {:timex, "~> 3.7"},

      # Development & Testing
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
      quality: ["format --check-formatted", "credo --strict", "dialyzer"],
      "research.detect": ["run -e 'PrismaticSuppression.Research.detect_all()'"],
      "research.report": ["run -e 'PrismaticSuppression.Research.generate_report()'"]
    ]
  end

  defp docs do
    [
      main: "readme",
      output: "doc",
      formatters: ["html"],
      extras: [
        "README.md",
        "CLAUDE.md"
      ],
      groups_for_extras: [
        "Getting Started": ~r/README/,
        Reference: ~r/CLAUDE/
      ],
      groups_for_modules: [
        "Core API": [PrismaticSuppression],
        Detection: [~r/^PrismaticSuppression\.Detector/],
        Modeling: [~r/^PrismaticSuppression\.Modeler/],
        Analysis: [~r/^PrismaticSuppression\.PluralityAnalyzer/],
        Normalization: [~r/^PrismaticSuppression\.Normalization/],
        Audit: [~r/^PrismaticSuppression\.Audit/],
        Ethics: [~r/^PrismaticSuppression\.Ethics/]
      ],
      source_url: @source_url,
      source_ref: "v#{@version}",
      api_reference: true
    ]
  end
end
