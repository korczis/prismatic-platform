defmodule PrismaticCodeComponents.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_code_components,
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

  # Configuration for the OTP application
  def application do
    [
      mod: {PrismaticCodeComponents.Application, []},
      extra_applications: [:logger]
    ]
  end

  # Specifies which paths to compile per environment
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies project dependencies
  defp deps do
    [
      # Phoenix LiveView for components
      {:phoenix, "~> 1.8.1"},
      {:phoenix_live_view, "~> 1.1.0"},
      {:phoenix_html, "~> 4.1"},

      # JSON encoding for JavaScript bridge
      {:jason, "~> 1.2"},

      # Testing dependencies
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:propcheck, "~> 1.4", only: :test},

      # Documentation generation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end

  # Aliases for common tasks
  defp aliases do
    [
      test: ["test"],
      "assets.build": ["compile"],
      "assets.deploy": ["compile"]
    ]
  end
end