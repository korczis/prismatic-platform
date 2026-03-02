defmodule PrismaticPluginKit.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/korczis/prismatic-plugin-kit"
  @description "Comprehensive framework for third-party plugin development in the Prismatic Platform ecosystem"

  def project do
    [
      app: :prismatic_plugin_kit,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls],

      # Hex package configuration
      package: package(),
      description: @description,
      source_url: @source_url,

      # Documentation
      name: "PrismaticPluginKit",
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticPluginKit.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.3"},

      # Development and testing
      {:ex_doc, "~> 0.35", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.13", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      "test.watch": ["test.watch"],
      quality: ["format", "credo --strict", "dialyzer"],
      ci: ["format --check-formatted", "deps.unlock --check-unused", "credo --strict", "test"]
    ]
  end

  defp dialyzer do
    [
      plt_add_deps: :apps_direct,
      plt_add_apps: [:mix, :ex_unit],
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      flags: [:underspecs, :unknown, :unmatched_returns]
    ]
  end

  defp package do
    [
      name: "prismatic_plugin_kit",
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Documentation" => "https://hexdocs.pm/prismatic_plugin_kit",
        "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md"
      },
      maintainers: ["Tomas Korcak"],
      files: ~w[
        lib
        guides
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
        "CHANGELOG.md",
        "guides/getting-started.md",
        "guides/plugin-types.md",
        "guides/configuration.md",
        "guides/testing.md"
      ],
      groups_for_extras: [
        Guides: ~r/guides\/.?/
      ],
      groups_for_modules: [
        "Core Behaviors": [
          PrismaticPluginKit.Behaviours.Plugin,
          PrismaticPluginKit.Behaviours.Source
        ],
        "Infrastructure": [
          PrismaticPluginKit.Infrastructure.PluginManager,
          PrismaticPluginKit.Infrastructure.ConfigValidator,
          PrismaticPluginKit.Infrastructure.RateLimiter
        ],
        "Schemas": [
          PrismaticPluginKit.Schemas.PluginResult
        ],
        "Development Tools": [
          PrismaticPluginKit.Generator.PluginTemplate,
          PrismaticPluginKit.Generator.ModuleNaming,
          PrismaticPluginKit.ContractTest
        ],
        "Mix Tasks": [
          Mix.Tasks.Prismatic.Gen.Plugin
        ]
      ]
    ]
  end
end
