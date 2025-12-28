# MQO Test Suite Mix Configuration
# This file defines the test project configuration for the Mycelial Quality Organism

defmodule MQO.Test.MixProject do
  use Mix.Project

  def project do
    [
      app: :mqo_test,
      version: "1.0.0",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: false,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],
      aliases: aliases()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 0.6", only: :test}
    ]
  end

  defp aliases do
    [
      test: ["test --trace"],
      "test.all": ["test --include integration"],
      "test.fast": ["test --exclude integration"],
      "test.tamper": ["test test/tamper_detection_test.exs"],
      "test.bypass": ["test test/bypass_detection_test.exs"],
      "test.signals": ["test test/weak_signal_integration_test.exs"],
      "test.debt": ["test test/quality_debt_test.exs"],
      "test.events": ["test test/mcp_events_test.exs"],
      "test.evidence": ["test test/evidence_chain_test.exs"],
      "test.authority": ["test test/authority_validation_test.exs"],
      "test.healing": ["test test/self_healing_integration_test.exs"],
      "test.e2e": ["test test/mqo_end_to_end_test.exs"]
    ]
  end
end
