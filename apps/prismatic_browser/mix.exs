defmodule PrismaticBrowser.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_browser,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
test_coverage: [
  tool: ExCoveralls,
  minimum_coverage: 100,
  output: "cover",
  html_output: "cover",
  export: "none",
  fail_on_minimum: true
],
      description: "Browser automation for Czech OSINT sources using Playwright",
      package: package()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticBrowser.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Browser automation - Using Wallaby (mature, production-ready)
      {:wallaby, "~> 0.30", runtime: false, only: :test},
      {:web_driver_client, "~> 0.2.0"},

      # HTTP client for direct API access
      {:req, "~> 0.5"},

      # JSON parsing
      {:jason, "~> 1.4"},

      # HTML parsing
      {:floki, "~> 0.36"},

      # Telemetry
      {:telemetry, "~> 1.2"},

      # Testing
      {:ex_machina, "~> 2.7", only: :test},
      {:mox, "~> 1.0", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp aliases do
    [
      # NMND: Coverage enforcement aliases
"test.coverage": ["coveralls.html --warnings-as-errors"],
"test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
"test.enforce": ["test --cover --warnings-as-errors", "coveralls"],

      test: ["test --trace"]
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => "https://github.com/your-org/prismatic-platform"}
    ]
  end
end
