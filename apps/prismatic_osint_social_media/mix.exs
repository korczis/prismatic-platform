defmodule PrismaticOsintSocialMedia.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_osint_social_media,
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
      mod: {PrismaticOsintSocialMedia.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Internal umbrella dependencies
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},

      # External dependencies
      {:decimal, "~> 3.1"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      # OAuth authentication for social platforms
      {:oauth2, "~> 2.1"},

      # Test dependencies
      {:ex_machina, "~> 2.7", only: :test}
    ]
  end
end
