defmodule PrismaticCredo.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_credo,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # Only compile check modules in dev/test where Credo is available
      elixirc_paths: elixirc_paths(Mix.env()),
      test_coverage: [tool: ExCoveralls],
      description: "Custom Credo regression prevention checks for Prismatic Platform",
      docs: [
        main: "readme",
        extras: ["README.md", "../../.claude/docs/CUSTOM_CREDO_REGRESSION_CHECKS.md"]
      ]
    ]
  end

  # Only include Credo check modules in dev/test
  defp elixirc_paths(:prod), do: ["lib/prismatic_credo"]
  defp elixirc_paths(_), do: ["lib"]

  def cli do
    [
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    # Only start application in dev/test where Credo is available
    if Mix.env() in [:dev, :test] do
      [
        extra_applications: [:logger],
        mod: {PrismaticCredo.Application, []}
      ]
    else
      [
        extra_applications: [:logger]
      ]
    end
  end

  defp deps do
    [
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end
end
