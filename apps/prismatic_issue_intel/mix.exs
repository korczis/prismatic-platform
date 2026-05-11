defmodule PrismaticIssueIntel.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :prismatic_issue_intel,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description:
        "Engineering Intelligence Issue System — canonical schema, validation, scoring, KG persistence",
      package: package()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:typed_struct, "~> 0.3"},
      {:jason, "~> 1.4"},
      {:prismatic_core, in_umbrella: true}
    ]
  end

  defp package do
    [
      maintainers: ["Tomas Korcak <korcak@REDACTED>"],
      licenses: ["GHL"],
      links: %{"GitHub" => "https://github.com/korczis/prismatic-platform"}
    ]
  end
end
