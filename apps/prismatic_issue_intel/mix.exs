defmodule PrismaticIssueIntel.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :prismatic_issue_intel,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description:
        "Engineering Intelligence Issue System — canonical schema, validation, scoring, KG persistence",
      package: package()
    ]
  end

  # IINTEL pillar (#23) — Issue Intelligence Schema Doctrine.
  # Enforcement: pre-commit hook .githooks/pre-commit.d/55-iintel-schema-check (ADVISORY)
  # Policy:      .aiad/policies/iintel-issue-intelligence-schema.policy.md
  # Bypass:      [skip-iintel] commit tag / IINTEL_BYPASS=1 env / <!-- iintel-skip --> file marker
  # Escalation:  ADVISORY until 2026-07-11; then BLOCKING for P0/P1 issues scoring <75 and all <60.
  @iintel_pillar :advisory

  @doc "Returns the current IINTEL pillar enforcement level (`:advisory` or `:blocking`)."
  @spec iintel_enforcement_level() :: :advisory | :blocking
  def iintel_enforcement_level, do: @iintel_pillar

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticIssueIntel.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:typed_struct, "~> 0.3"},
      {:jason, "~> 1.4"},
      {:prismatic_core, in_umbrella: true},
      # OTEL pillar — telemetry emission surface (Phase 5 feedback loop).
      # Zero runtime cost when no handlers attached.
      {:telemetry, "~> 1.2"},
      # TACH pillar — property-based testing for canonical schema invariants
      # (Phase 3.F). Test-only; zero runtime cost.
      {:stream_data, "~> 1.0", only: [:test, :dev]}
    ]
  end

  defp package do
    [
      maintainers: ["Tomas Korcak <korcak@REDACTED>"],
      licenses: ["GHL"],
      links: %{"GitHub" => "https://github.com/korczis/prismatic-platform"}
    ]
  end
end
