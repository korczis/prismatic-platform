defmodule PrismaticHawkeyeWeb.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_hawkeye_web,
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
    ]
  end

  def application do
    [
      mod: {PrismaticHawkeyeWeb.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core Phoenix dependencies - matching umbrella versions
      {:phoenix, "~> 1.8.1"},
      {:phoenix_live_view, "~> 1.1.0"},
      {:phoenix_html, "~> 4.1"},
      {:jason, "~> 1.2"},

      # HTTP server for endpoint
      {:plug_cowboy, "~> 2.5"},

      # Domain dependencies
      {:prismatic_hawkeye, in_umbrella: true},

      # Development and testing
      {:phoenix_live_reload, "~> 1.2", only: :dev}

      # Optional dependencies (add when needed):
      # {:phoenix_ecto, "~> 4.5"}
      # {:gettext, "~> 0.20"}
    ]
  end

  defp aliases do
    [
      # NMND: Coverage enforcement aliases
"test.coverage": ["coveralls.html --warnings-as-errors"],
"test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
"test.enforce": ["test --cover --warnings-as-errors", "coveralls"],

      # Available aliases (uncomment when assets pipeline is set up):
      # setup: ["deps.get", "assets.setup", "assets.build"],
      # "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      # "assets.build": ["tailwind default", "esbuild default"],
      # "assets.deploy": ["tailwind default --minify", "esbuild default --minify", "phx.digest"]
    ]
  end
end
