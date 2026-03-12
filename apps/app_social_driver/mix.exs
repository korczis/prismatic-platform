defmodule AppSocialDriver.MixProject do
  use Mix.Project

  def project do
    [
      app: :app_social_driver,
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
      extra_applications: [:logger],
      mod: {AppSocialDriver.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # JSON-RPC communication with Playwright CLI
      {:jason, "~> 1.4"},

      # Connection pooling for Playwright processes
      {:nimble_pool, "~> 1.0"},

      # Core behaviors and protocols
      {:prismatic_social_core, in_umbrella: true},

      # Testing
      {:mox, "~> 1.0", only: :test}
    ]
  end
end
