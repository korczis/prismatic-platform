defmodule PrismaticBifurcation.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_bifurcation,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      docs: [
        main: "PrismaticBifurcation",
        extras: ["README.md"],
        groups_for_modules: [
          "Core Dynamics (Level 1)": [
            PrismaticBifurcation.State,
            PrismaticBifurcation.Attractor,
            PrismaticBifurcation.Types
          ],
          "Epistemic & Decision (Level 2)": [
            PrismaticBifurcation.Epistemic,
            PrismaticBifurcation.Decision,
            PrismaticBifurcation.Detection
          ],
          "System Integration (Level 3)": [
            PrismaticBifurcation.Engine,
            PrismaticBifurcation.BlackboardAdapter,
            PrismaticBifurcation.Alerting
          ],
          "Detectors": [
            PrismaticBifurcation.Detectors.SaddleNode,
            PrismaticBifurcation.Detectors.Pitchfork,
            PrismaticBifurcation.Detectors.Hopf,
            PrismaticBifurcation.Detectors.Crisis,
            PrismaticBifurcation.Detectors.Codimension2
          ],
          "Infrastructure": [
            PrismaticBifurcation.Pipeline,
            PrismaticBifurcation.Monitor
          ]
        ]
      ],
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:ex_unit, :stream_data]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticBifurcation.Application, []}
    ]
  end

  defp deps do
    [
      # Core platform dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_monte_carlo, in_umbrella: true},
      {:prismatic_logic_prolog, in_umbrella: true},

      # Elixir ecosystem
      {:flow, "~> 1.2"},
      {:gen_stage, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},
      {:jason, "~> 1.4"},

      # Numerical computation
      {:nx, "~> 0.7", optional: true},
      {:exla, "~> 0.7", optional: true},
      {:statistics, "~> 0.6"},

      # Signal processing and analysis
      {:complex, "~> 0.5"},
      # {:matrex, "~> 0.6", optional: true},  # Temporarily disabled - requires BLAS

      # Testing and development
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test},
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end
end
