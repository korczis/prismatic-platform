defmodule PrismaticMycelialNx.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_mycelial_nx,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],

      # Documentation
      name: "Prismatic Mycelial NX",
      docs: docs(),

      # Dialyzer
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticMycelialNx.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core dependencies
      {:flow, "~> 1.2"},
      {:broadway, "~> 1.0"},
      {:gen_stage, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},

      # Umbrella dependencies
      {:prismatic_core, in_umbrella: true},

      # Testing
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:benchee_json, "~> 1.0", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test},
      {:mox, "~> 1.0", only: :test},

      # Documentation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},

      # Code quality
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      "test.all": ["test --include integration"],
      "test.property": ["test --only property"],
      "test.unit": ["test --only unit"],
      benchmark: ["run -e 'PrismaticMycelialNx.Benchmark.Suite.run_all()'"],
      "benchmark.ci": ["run -e 'PrismaticMycelialNx.Benchmark.Suite.run_ci()'"],
      quality: ["format --check-formatted", "credo --strict", "dialyzer"]
    ]
  end

  defp docs do
    [
      main: "readme",
      # logo: "../../priv/static/images/logo.png",
      output: "doc",
      formatters: ["html"],
      extras: [
        "README.md": [title: "Overview"],
        "ARCHITECTURE.md": [title: "Architecture"],
        "CLAUDE.md": [title: "Development Guide"],
        "CHANGELOG.md": [title: "Changelog"],
        "../../docs/architecture/MYCELIAL_NX_MASTER_ARCHITECTURE.md": [
          title: "Master Architecture",
          filename: "master-architecture"
        ],
        "../../docs/guides/MYCELIAL_NX_INTEGRATION_GUIDE.md": [
          title: "Integration Guide",
          filename: "integration-guide"
        ],
        "../../docs/performance/MYCELIAL_NX_PERFORMANCE.md": [
          title: "Performance Guide",
          filename: "performance-guide"
        ]
      ],
      groups_for_extras: [
        "Getting Started": ~r/README|Overview/,
        Architecture: ~r/ARCHITECTURE|architecture/i,
        Guides: ~r/guide|GUIDE/i,
        Reference: ~r/CHANGELOG|Development/
      ],
      groups_for_modules: [
        "Main API": [
          PrismaticMycelialNx
        ],
        "Core Protocols": [
          ~r/^PrismaticMycelialNx\.Core\.Protocols\./
        ],
        "Core Behaviours": [
          ~r/^PrismaticMycelialNx\.Core\.Behaviours\./
        ],
        "Graph Engine": [
          PrismaticMycelialNx.Graph.DAG,
          PrismaticMycelialNx.Graph.Node,
          PrismaticMycelialNx.Graph.Edge,
          ~r/^PrismaticMycelialNx\.Graph\./
        ],
        "Dependency Analysis": [
          PrismaticMycelialNx.DependencyGraph,
          ~r/^PrismaticMycelialNx\.DependencyGraph\./,
          ~r/^PrismaticMycelialNx\.Affected\./
        ],
        "Cache System": [
          PrismaticMycelialNx.Cache.Store,
          PrismaticMycelialNx.Cache.Hasher,
          PrismaticMycelialNx.Cache.ComputationalCache,
          ~r/^PrismaticMycelialNx\.Cache\./
        ],
        "Streaming Sync": [
          PrismaticMycelialNx.Sync,
          PrismaticMycelialNx.Sync.VectorClock,
          PrismaticMycelialNx.Sync.CRDT,
          PrismaticMycelialNx.Sync.Coordinator,
          PrismaticMycelialNx.Sync.Consensus,
          ~r/^PrismaticMycelialNx\.Sync\./
        ],
        "Flow Integration": [
          PrismaticMycelialNx.Flow.Stage,
          ~r/^PrismaticMycelialNx\.Flow\./
        ],
        "Broadway Integration": [
          PrismaticMycelialNx.Broadway.Pipeline,
          ~r/^PrismaticMycelialNx\.Broadway\./
        ],
        "Pipeline Infrastructure": [
          PrismaticMycelialNx.Pipeline.Producer,
          PrismaticMycelialNx.Pipeline.Processor,
          PrismaticMycelialNx.Pipeline.Event,
          ~r/^PrismaticMycelialNx\.Pipeline\./
        ],
        "Evolution Engine": [
          PrismaticMycelialNx.Evolution.Orchestrator,
          PrismaticMycelialNx.Evolution.Strategy,
          ~r/^PrismaticMycelialNx\.Evolution\./
        ],
        "Metaprogramming": [
          PrismaticMycelialNx.Meta.PipelineDSL,
          PrismaticMycelialNx.Meta.StageBuilder,
          PrismaticMycelialNx.Meta.Registry,
          ~r/^PrismaticMycelialNx\.Meta\./
        ],
        "Testing Utilities": [
          PrismaticMycelialNx.Testing.Generators,
          PrismaticMycelialNx.Testing.MasterRunner,
          ~r/^PrismaticMycelialNx\.Testing\./
        ],
        "Benchmarking": [
          PrismaticMycelialNx.Benchmark.Suite,
          ~r/^PrismaticMycelialNx\.Benchmark\./
        ],
        "Telemetry": [
          PrismaticMycelialNx.Telemetry.Handler,
          ~r/^PrismaticMycelialNx\.Telemetry\./
        ]
      ],
      groups_for_docs: [
        "Graph Operations": &(&1[:section] == :graph),
        "Cache Operations": &(&1[:section] == :cache),
        "Sync Operations": &(&1[:section] == :sync),
        Callbacks: &(&1[:kind] == :callback),
        Types: &(&1[:kind] == :type)
      ],
      nest_modules_by_prefix: [
        PrismaticMycelialNx.Core.Protocols,
        PrismaticMycelialNx.Core.Behaviours,
        PrismaticMycelialNx.Graph,
        PrismaticMycelialNx.Cache,
        PrismaticMycelialNx.Sync,
        PrismaticMycelialNx.Flow,
        PrismaticMycelialNx.Broadway,
        PrismaticMycelialNx.Pipeline,
        PrismaticMycelialNx.Evolution,
        PrismaticMycelialNx.Meta,
        PrismaticMycelialNx.Testing,
        PrismaticMycelialNx.Benchmark,
        PrismaticMycelialNx.DependencyGraph
      ],
      before_closing_head_tag: &before_closing_head_tag/1,
      before_closing_body_tag: &before_closing_body_tag/1,
      source_url: @source_url,
      source_ref: "v#{@version}",
      api_reference: true,
      skip_undefined_reference_warnings_on: ["CHANGELOG.md"]
    ]
  end

  defp before_closing_head_tag(:html) do
    """
    <style>
      /* Custom Mycelial NX Documentation Styles */
      .content-inner {
        max-width: 900px;
      }
      .sidebar-projectVersion {
        color: #7c3aed;
        font-weight: bold;
      }
      code.inline {
        background-color: #f3f4f6;
        padding: 2px 6px;
        border-radius: 4px;
      }
      .performance-table td:nth-child(2),
      .performance-table td:nth-child(3) {
        font-family: monospace;
        text-align: right;
      }
    </style>
    """
  end

  defp before_closing_head_tag(_), do: ""

  defp before_closing_body_tag(:html) do
    """
    <script>
      // Add copy buttons to code blocks
      document.querySelectorAll('pre code').forEach(function(codeBlock) {
        var button = document.createElement('button');
        button.className = 'copy-button';
        button.textContent = 'Copy';
        button.addEventListener('click', function() {
          navigator.clipboard.writeText(codeBlock.textContent);
          button.textContent = 'Copied!';
          setTimeout(function() { button.textContent = 'Copy'; }, 2000);
        });
        codeBlock.parentNode.insertBefore(button, codeBlock);
      });
    </script>
    """
  end

  defp before_closing_body_tag(_), do: ""
end
