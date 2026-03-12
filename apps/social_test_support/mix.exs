defmodule SocialTestSupport.MixProject do
  use Mix.Project

  def project do
    [
      app: :social_test_support,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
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
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Mocking library for contract tests
      {:mox, "~> 1.0"},

      # Property-based testing
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},

      # All social apps for testing
      {:prismatic_social_core, in_umbrella: true},
      {:app_social_driver, in_umbrella: true},
      {:social_vault, in_umbrella: true},
      {:app_social_agents, in_umbrella: true},
      {:app_social_fb, in_umbrella: true}
    ]
  end
end
