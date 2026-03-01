defmodule PrismaticSecurity.MixProject do
  use Mix.Project

  @version "1.0.0"
  @source_url "https://github.com/korczis/prismatic-security"
  @description "Comprehensive IP protection system for selective open source releases"

  def project do
    [
      app: :prismatic_security,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        plt_add_deps: :apps_direct
      ],

      # Hex package configuration
      package: package(),
      description: @description,
      source_url: @source_url,

      # Documentation
      name: "PrismaticSecurity",
      docs: docs()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticSecurity.Application, []}
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:jason, "~> 1.4"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  defp aliases do
    [
      setup: ["deps.get", "compile"],
      test: ["test"],
      "test.watch": ["test.watch"],
      quality: ["format", "credo --strict", "dialyzer"],
      "quality.ci": ["format --check-formatted", "credo --strict", "dialyzer"]
    ]
  end

  defp package do
    [
      name: "prismatic_security",
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Documentation" => "https://hexdocs.pm/prismatic_security",
        "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md"
      },
      maintainers: ["Tomas Korcak"],
      files: ~w[
        lib
        mix.exs
        README.md
        CHANGELOG.md
        LICENSE
        .formatter.exs
      ]
    ]
  end

  defp docs do
    [
      main: "readme",
      source_ref: "v#{@version}",
      source_url: @source_url,
      extras: [
        "README.md",
        "CHANGELOG.md"
      ],
      groups_for_modules: [
        "Core": [
          PrismaticSecurity,
          PrismaticSecurity.Application
        ],
        "IP Protection": [
          PrismaticSecurity.IPLeakageScanner,
          PrismaticSecurity.ContinuousValidator
        ],
        "Alerting & Reporting": [
          PrismaticSecurity.AlertManager,
          PrismaticSecurity.ComplianceReporter
        ]
      ]
    ]
  end
end