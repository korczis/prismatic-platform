defmodule AppSocialFb.MixProject do
  use Mix.Project

  def project do
    [
      app: :app_social_fb,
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
      {:prismatic_core, in_umbrella: true},
      # HTTP client
      {:req, "~> 0.5"},

      # JSON encoding/decoding
      {:jason, "~> 1.4"},

      # Core behaviors and protocols
      {:prismatic_social_core, in_umbrella: true},

      # Browser automation driver
      {:app_social_driver, in_umbrella: true},

      # Testing
      {:mox, "~> 1.0", only: :test}
    ]
  end
end
