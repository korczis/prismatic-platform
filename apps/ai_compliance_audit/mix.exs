defmodule AiComplianceAudit.MixProject do
  use Mix.Project

  def project do
    [
      app: :ai_compliance_audit,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
      test_coverage: [
        tool: ExCoveralls,
        minimum_coverage: 100,
        output: "cover",
        html_output: "cover",
        export: "none",
        fail_on_minimum: true
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {AiComplianceAudit.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core Platform
      {:prismatic_core, in_umbrella: true},

      # AI Governance Modules (Signal Sources)
      {:app_ai_safety, in_umbrella: true},
      {:app_ai_evo_monitor, in_umbrella: true},
      {:app_ai_transparency, in_umbrella: true},
      {:app_ai_value_align, in_umbrella: true},
      {:prismatic_compliance, in_umbrella: true},
      {:prismatic_audit, in_umbrella: true},

      # Algorithm Support
      {:prismatic_algorithms, in_umbrella: true},

      # Storage & Utils
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ets, in_umbrella: true},

      # JSON & Temporal
      {:jason, "~> 1.4"},
      {:timex, "~> 3.7"},

      # Testing
      {:ex_machina, "~> 2.8", only: [:test]},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end
end
