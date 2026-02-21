defmodule PrismaticUI.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/korczis/prismatic-ui"

  def project do
    [
      app: :prismatic_ui,
      version: @version,
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      deps: deps(),

      # Hex
      package: package(),
      description: description(),

      # Docs
      name: "PrismaticUI",
      docs: docs(),

      # Testing
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:phoenix, "~> 1.7.0"},
      {:phoenix_live_view, "~> 0.20.0"},
      {:phoenix_html, "~> 4.0"},
      {:jason, "~> 1.4"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:floki, "~> 0.36", only: :test}
    ]
  end

  defp description do
    """
    A comprehensive Phoenix LiveView component library built on TailwindCSS and Flowbite.

    Extracted from the Prismatic Platform for community use, this library provides
    production-ready components for data-rich applications, investigation platforms,
    and business intelligence dashboards.

    Features:
    - Advanced data tables with sorting, filtering, and pagination
    - Interactive Chart.js components with real-time updates
    - Investigation timelines and evidence visualization
    - Status indicators, progress bars, and health monitoring
    - Navigation components, modals, and form elements
    - Dark mode support and accessibility compliance
    - Mobile-responsive design with Flowbite styling
    """
  end

  defp package do
    [
      maintainers: ["Tomas Korcak"],
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md",
        "Documentation" => "https://hexdocs.pm/prismatic_ui"
      },
      files: [
        "lib",
        "assets",
        "priv",
        "mix.exs",
        "README.md",
        "LICENSE",
        "CHANGELOG.md",
        "package.json",
        "tailwind.config.js"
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
        "guides/components.md",
        "guides/theming.md",
        "guides/javascript-hooks.md",
        "guides/examples.md"
      ],
      groups_for_extras: [
        Guides: ~r/guides\/.?/
      ],
      groups_for_modules: [
        Components: [
          PrismaticUI.Components,
          PrismaticUI.Components.Charts,
          PrismaticUI.Components.Tables,
          PrismaticUI.Components.Status,
          PrismaticUI.Components.Navigation,
          PrismaticUI.Components.Forms,
          PrismaticUI.Components.Modals,
          PrismaticUI.Components.Loading,
          PrismaticUI.Components.Investigation,
          PrismaticUI.Components.Agents,
          PrismaticUI.Components.Evidence
        ],
        Utilities: [
          PrismaticUI.Tailwind,
          PrismaticUI.JavaScript,
          PrismaticUI.Config
        ]
      ]
    ]
  end
end