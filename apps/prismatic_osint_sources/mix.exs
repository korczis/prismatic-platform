defmodule PrismaticOsintSources.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_osint_sources,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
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

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticOsintSources.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core OSINT dependencies
      {:prismatic_osint_core, in_umbrella: true},

      # PrismaticCore.Utils.EtsInfo (typed :ets.info/2 reads, GitLab #2140).
      # Already reached transitively through prismatic_osint_core and
      # prismatic_safety; declared because this app now calls it directly.
      # prismatic_core has no umbrella dependencies, so no cycle is possible.
      {:prismatic_core, in_umbrella: true},

      # Blackboard integration
      {:prismatic_blackboard, in_umbrella: true},

      # Safety infrastructure (AtomSafety for bounded atom conversion)
      {:prismatic_safety, in_umbrella: true},

      # Storage dependencies
      {:prismatic_storage_kuzudb, in_umbrella: true},
      {:prismatic_storage_meilisearch, in_umbrella: true},

      # Browser automation (Playwright bridge for authenticated scrapes)
      {:prismatic_browser, in_umbrella: true},

      # HTTP Client (Tesla - best in class)
      {:tesla, "~> 1.12"},
      {:hackney, "~> 1.20"},

      # Job processing & distributed systems
      {:oban, "~> 2.18"},
      {:horde, "~> 0.10"},

      # Required dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      {:req, "~> 0.5"},
      {:floki, "~> 0.38.0"},

      # Exact monetary amounts (ARES share capital uses ';' as decimal separator)
      {:decimal, "~> 3.1"},

      # ML dependencies
      {:axon, "~> 0.6"},
      {:nx, "~> 0.7"},

      # Testing dependencies
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},
      {:exvcr, "~> 0.13.0", only: :test},
      {:httpoison, "~> 2.2"},

      # Benchmarking (3NL Refined Performance Analysis)
      {:benchee, "~> 1.3", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]},
      {:benchee_json, "~> 1.0", only: [:dev, :test]},

      # Documentation generation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end
end
