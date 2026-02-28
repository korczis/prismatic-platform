defmodule PrismaticOverride.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_override,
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
      name: "Prismatic Override",
      description: description(),
      docs: docs(),
      dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}]
    ]
  end

  def application do
    [
      mod: {PrismaticOverride.Application, []},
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
    Moral Disengagement Detection Layer - Detection and Analysis Only

    Detects and exposes moral disengagement patterns, rationalization mechanisms,
    and guilt displacement strategies in decision-making systems. This module
    exists to EXPOSE these patterns so they can be PREVENTED, not to generate
    or provide rationalizations.

    WARNING: This is a detection tool. It does NOT provide moral comfort or
    rationalization generation. It forces visibility of moral compromise.
    """
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core Prismatic Dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_evil, in_umbrella: true},
      {:prismatic_dark, in_umbrella: true},
      {:prismatic_deduction, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_audit, in_umbrella: true},
      {:prismatic_traits, in_umbrella: true},

      # Graph Analysis for Pattern Networks
      {:libgraph, "~> 0.16"},

      # JSON Serialization
      {:jason, "~> 1.4"},

      # Temporal Analysis
      {:timex, "~> 3.7"},

      # Statistics for drift measurement
      {:statistics, "~> 0.6"},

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
      quality: ["format --check-formatted", "credo --strict", "dialyzer"],
      "detect.analyze": ["run -e 'PrismaticOverride.Detection.analyze_all()'"],
      "detect.report": ["run -e 'PrismaticOverride.Detection.generate_report()'"]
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
        "Core API": [PrismaticOverride],
        "Detection": [~r/^PrismaticOverride\.DisengagementDetector/],
        "Analysis": [~r/^PrismaticOverride\.RationalizationAnalyzer/],
        "Tracing": [~r/^PrismaticOverride\.GuiltTracer/],
        "Measurement": [~r/^PrismaticOverride\.MoralDrift/],
        "Audit": [~r/^PrismaticOverride\.DecisionAuditor/],
        "Ethics": [~r/^PrismaticOverride\.Ethics/]
      ],
      source_url: @source_url,
      source_ref: "v#{@version}",
      api_reference: true
    ]
  end
end
