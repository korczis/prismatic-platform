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
      deps: deps()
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

      # TODO: Add when needed:
      # {:phoenix_ecto, "~> 4.5"} (when database integration needed)
      # {:gettext, "~> 0.20"} (when internationalization needed)
    ]
  end

  defp aliases do
    [
      # TODO: Add aliases when needed:
      # setup: ["deps.get", "assets.setup", "assets.build"],
      # "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      # "assets.build": ["tailwind default", "esbuild default"],
      # "assets.deploy": ["tailwind default --minify", "esbuild default --minify", "phx.digest"]
    ]
  end
end