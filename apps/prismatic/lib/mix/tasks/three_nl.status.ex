# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — 3NL status and health monitoring interface.
defmodule Mix.Tasks.ThreeNl.Status do
  @moduledoc """
  Shows comprehensive 3NL (Three-Layer Neural Learning) system status.

  Displays status of L1 Logic, L2 Neural, L3 Linguistic layers, AIAD agent
  generations, meta-evolution integration, and fusion engine status.

  ## Usage

      mix three_nl.status                    # Full status report
      mix three_nl.status --json             # JSON output
      mix three_nl.status --layers           # Layer status only
      mix three_nl.status --agents           # Agent generation status only
      mix three_nl.status --verbose          # Detailed output

  ## Examples

      # Check all 3NL components
      mix three_nl.status

      # Get JSON status for monitoring
      mix three_nl.status --json

      # Check agent generations
      mix three_nl.status --agents --verbose
  """

  use Mix.Task

  @shortdoc "Shows 3NL system status"

  @switches [
    json: :boolean,
    layers: :boolean,
    agents: :boolean,
    fusion: :boolean,
    evolution: :boolean,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    # Start required applications
    Mix.Task.run("app.start")

    json_output = Keyword.get(opts, :json, false)

    status = gather_status(opts)

    if json_output do
      IO.puts(Jason.encode!(status, pretty: true))
    else
      print_status(status, opts)
    end
  end

  defp gather_status(opts) do
    layers_only = Keyword.get(opts, :layers, false)
    agents_only = Keyword.get(opts, :agents, false)
    fusion_only = Keyword.get(opts, :fusion, false)
    evolution_only = Keyword.get(opts, :evolution, false)

    base_status = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      version: "1.0.0",
      system: "3NL (Three-Layer Neural Learning)"
    }

    cond do
      layers_only ->
        Map.merge(base_status, %{layers: get_layer_status()})

      agents_only ->
        Map.merge(base_status, %{agents: get_agent_status()})

      fusion_only ->
        Map.merge(base_status, %{fusion: get_fusion_status()})

      evolution_only ->
        Map.merge(base_status, %{meta_evolution: get_meta_evolution_status()})

      true ->
        Map.merge(base_status, %{
          layers: get_layer_status(),
          agents: get_agent_status(),
          fusion: get_fusion_status(),
          meta_evolution: get_meta_evolution_status(),
          health: get_health_status()
        })
    end
  end

  defp get_layer_status do
    %{
      l1_logic: %{
        status: check_module_status(Prismatic3NL.Layers.L1Logic),
        capabilities: [
          "fact_extraction",
          "rule_inference",
          "prolog_reasoning",
          "logical_validation"
        ],
        description: "Symbolic reasoning, knowledge base, Prolog inference"
      },
      l2_neural: %{
        status: check_module_status(Prismatic3NL.Layers.L2Neural),
        capabilities: [
          "embedding_generation",
          "pattern_recognition",
          "classification",
          "anomaly_detection"
        ],
        description: "Pattern recognition, embeddings, ML predictions"
      },
      l3_linguistic: %{
        status: check_module_status(Prismatic3NL.Layers.L3Linguistic),
        capabilities: [
          "entity_extraction",
          "language_detection",
          "sentiment_analysis",
          "response_generation"
        ],
        description: "NLP, entity extraction, language understanding"
      },
      coordinator: %{
        status: check_module_status(Prismatic3NL.Coordinator),
        capabilities: ["pipeline_orchestration", "cross_layer_fusion", "adaptive_routing"],
        description: "Strategic coordination of all layers"
      }
    }
  end

  defp get_agent_status do
    agents = [
      {"3nl-coordinator", ".aiad/agents/3nl-coordinator.agent.md"},
      {"3nl-l1-logic", ".aiad/agents/3nl-l1-logic.agent.md"},
      {"3nl-l2-neural", ".aiad/agents/3nl-l2-neural.agent.md"},
      {"3nl-l3-linguistic", ".aiad/agents/3nl-l3-linguistic.agent.md"}
    ]

    agents_status =
      Enum.map(agents, fn {name, path} ->
        full_path = Path.join(File.cwd!(), path)
        generation = extract_generation(full_path)
        has_gen12 = has_traits?(full_path, "gen_12_traits")
        has_gen13 = has_traits?(full_path, "gen_13_traits")

        %{
          name: name,
          path: path,
          generation: generation,
          gen_12_traits: has_gen12,
          gen_13_traits: has_gen13,
          status: if(generation >= 13, do: :current, else: :outdated)
        }
      end)

    total = length(agents_status)
    at_gen_13 = Enum.count(agents_status, fn a -> a.generation >= 13 end)

    %{
      agents: agents_status,
      summary: %{
        total: total,
        at_generation_13: at_gen_13,
        upgrade_needed: total - at_gen_13,
        coverage_percentage: Float.round(at_gen_13 / total * 100, 1)
      }
    }
  end

  defp get_fusion_status do
    %{
      strategies: [
        %{name: "weighted", weights: %{l1: 0.3, l2: 0.4, l3: 0.3}, default: true},
        %{name: "consensus", threshold: 0.7, default: false},
        %{name: "cascade", order: ["l1", "l2", "l3"], default: false},
        %{name: "ensemble", voting: "majority", default: false},
        %{name: "attention", dynamic: true, default: false}
      ],
      engine: %{
        module: "Prismatic.Autonomous.ThreeNLFusionEngine",
        status: check_module_status(Prismatic.Autonomous.ThreeNLFusionEngine),
        capabilities: ["analyze_for_healing", "analyze_for_evolution", "full_analysis"]
      },
      cross_layer_integration: true
    }
  end

  defp get_meta_evolution_status do
    config_path = Path.join(File.cwd!(), ".aiad/meta-evolution/config.yaml")

    if File.exists?(config_path) do
      case YamlElixir.read_from_file(config_path) do
        {:ok, config} ->
          meta = Map.get(config, "meta_evolution", %{})
          nabla = Map.get(config, "nabla_infinity_integration", %{})
          three_nl = Map.get(nabla, "three_nested_loops", %{})

          %{
            enabled: Map.get(meta, "enabled", false),
            current_generation: Map.get(meta, "current_generation", 0),
            generation_name: Map.get(meta, "generation_name", "unknown"),
            generation_fitness: Map.get(meta, "generation_fitness", 0.0),
            consciousness_integration: Map.get(meta, "consciousness_integration", false),
            three_nl_integration: %{
              l1_logic: get_in(three_nl, ["l1_logic", "enabled"]) || false,
              l2_neural: get_in(three_nl, ["l2_neural", "enabled"]) || false,
              l3_linguistic: get_in(three_nl, ["l3_linguistic", "enabled"]) || false,
              fusion: get_in(three_nl, ["fusion", "enabled"]) || false
            },
            epistemic_pipeline: %{
              levels: 14,
              range: "L0-L∞"
            }
          }

        {:error, _} ->
          %{status: :config_error, path: config_path}
      end
    else
      %{status: :config_not_found, path: config_path}
    end
  end

  defp get_health_status do
    layers = get_layer_status()

    layer_health =
      [:l1_logic, :l2_neural, :l3_linguistic, :coordinator]
      |> Enum.map(fn layer -> layers[layer].status end)

    all_available = Enum.all?(layer_health, &(&1 == :available))
    any_unavailable = Enum.any?(layer_health, &(&1 == :unavailable))

    overall =
      cond do
        all_available -> :healthy
        any_unavailable -> :degraded
        true -> :unknown
      end

    agents = get_agent_status()

    %{
      overall: overall,
      layers: %{
        available: Enum.count(layer_health, &(&1 == :available)),
        total: length(layer_health)
      },
      agents: %{
        at_generation_13: agents.summary.at_generation_13,
        total: agents.summary.total
      }
    }
  end

  defp check_module_status(module) do
    case Code.ensure_loaded(module) do
      {:module, _} -> :available
      {:error, _} -> :unavailable
    end
  end

  defp extract_generation(file_path) do
    if File.exists?(file_path) do
      case File.read(file_path) do
        {:ok, content} ->
          case Regex.run(~r/generation:\s*(\d+)/, content) do
            [_, gen] -> String.to_integer(gen)
            nil -> 0
          end

        {:error, _} ->
          0
      end
    else
      0
    end
  end

  defp has_traits?(file_path, trait_name) do
    if File.exists?(file_path) do
      case File.read(file_path) do
        {:ok, content} -> String.contains?(content, trait_name)
        {:error, _} -> false
      end
    else
      false
    end
  end

  defp print_status(status, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    IO.puts("")
    print_header("3NL SYSTEM STATUS")
    IO.puts("Timestamp: #{status.timestamp}")
    IO.puts("Version: #{status.version}")

    # Health Overview
    if Map.has_key?(status, :health) do
      IO.puts("")
      print_section("OVERALL HEALTH")
      health = status.health
      health_color = health_to_color(health.overall)
      IO.puts("Overall: #{health_color}#{health.overall}#{IO.ANSI.reset()}")
      IO.puts("Layers: #{health.layers.available}/#{health.layers.total} available")
      IO.puts("Agents at Gen 13: #{health.agents.at_generation_13}/#{health.agents.total}")
    end

    # Layer Status
    if Map.has_key?(status, :layers) do
      IO.puts("")
      print_section("LAYER STATUS")
      layers = status.layers

      Enum.each([:l1_logic, :l2_neural, :l3_linguistic, :coordinator], fn layer ->
        layer_info = layers[layer]
        status_icon = status_to_icon(layer_info.status)
        layer_name = layer |> Atom.to_string() |> String.upcase()
        IO.puts("  #{layer_name}: #{status_icon}")

        if verbose do
          IO.puts("    Description: #{layer_info.description}")
          IO.puts("    Capabilities: #{Enum.join(layer_info.capabilities, ", ")}")
        end
      end)
    end

    # Agent Status
    if Map.has_key?(status, :agents) do
      IO.puts("")
      print_section("AIAD AGENT STATUS")
      agents = status.agents

      Enum.each(agents.agents, fn agent ->
        gen_color = if agent.generation >= 13, do: IO.ANSI.green(), else: IO.ANSI.yellow()
        status_icon = if agent.status == :current, do: "✅", else: "⚠️"

        IO.puts(
          "  #{status_icon} #{agent.name}: #{gen_color}Gen #{agent.generation}#{IO.ANSI.reset()}"
        )

        if verbose do
          IO.puts("    Gen 12 traits: #{agent.gen_12_traits}")
          IO.puts("    Gen 13 traits: #{agent.gen_13_traits}")
        end
      end)

      IO.puts("")

      IO.puts(
        "  Summary: #{agents.summary.at_generation_13}/#{agents.summary.total} at Gen 13 (#{agents.summary.coverage_percentage}%)"
      )
    end

    # Fusion Status
    if Map.has_key?(status, :fusion) && verbose do
      IO.puts("")
      print_section("FUSION ENGINE")
      fusion = status.fusion
      engine_status = status_to_icon(fusion.engine.status)
      IO.puts("  Engine: #{engine_status} #{fusion.engine.module}")
      IO.puts("  Strategies: #{length(fusion.strategies)}")

      Enum.each(fusion.strategies, fn strategy ->
        default_tag = if strategy.default, do: " (default)", else: ""
        IO.puts("    - #{strategy.name}#{default_tag}")
      end)
    end

    # Meta-Evolution Status
    if Map.has_key?(status, :meta_evolution) do
      IO.puts("")
      print_section("META-EVOLUTION INTEGRATION")
      meta = status.meta_evolution

      case meta do
        %{status: :config_error} ->
          IO.puts("  #{IO.ANSI.red()}Config Error#{IO.ANSI.reset()}: #{meta.path}")

        %{status: :config_not_found} ->
          IO.puts("  #{IO.ANSI.yellow()}Config Not Found#{IO.ANSI.reset()}: #{meta.path}")

        _ ->
          enabled_icon =
            if meta.enabled,
              do: "#{IO.ANSI.green()}✓#{IO.ANSI.reset()}",
              else: "#{IO.ANSI.red()}✗#{IO.ANSI.reset()}"

          IO.puts("  Enabled: #{enabled_icon}")
          IO.puts("  Generation: #{meta.current_generation} (#{meta.generation_name})")
          IO.puts("  Fitness: #{meta.generation_fitness}")
          IO.puts("  Consciousness: #{meta.consciousness_integration}")

          if verbose do
            IO.puts("")
            IO.puts("  3NL Integration:")
            IO.puts("    L1 Logic: #{meta.three_nl_integration.l1_logic}")
            IO.puts("    L2 Neural: #{meta.three_nl_integration.l2_neural}")
            IO.puts("    L3 Linguistic: #{meta.three_nl_integration.l3_linguistic}")
            IO.puts("    Fusion: #{meta.three_nl_integration.fusion}")
            IO.puts("")

            IO.puts(
              "  Epistemic Pipeline: #{meta.epistemic_pipeline.levels} levels (#{meta.epistemic_pipeline.range})"
            )
          end
      end
    end

    IO.puts("")
    print_footer()
  end

  defp print_header(title) do
    IO.puts("#{IO.ANSI.cyan()}#{String.duplicate("=", 60)}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.cyan()}  #{title}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.cyan()}#{String.duplicate("=", 60)}#{IO.ANSI.reset()}")
  end

  defp print_section(title) do
    IO.puts("#{IO.ANSI.yellow()}#{title}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.yellow()}#{String.duplicate("-", 40)}#{IO.ANSI.reset()}")
  end

  defp print_footer do
    IO.puts("#{IO.ANSI.cyan()}#{String.duplicate("=", 60)}#{IO.ANSI.reset()}")
  end

  defp health_to_color(:healthy), do: IO.ANSI.green()
  defp health_to_color(:degraded), do: IO.ANSI.yellow()
  defp health_to_color(:unhealthy), do: IO.ANSI.red()
  defp health_to_color(_), do: IO.ANSI.white()

  defp status_to_icon(:available), do: "#{IO.ANSI.green()}✓ Available#{IO.ANSI.reset()}"
  defp status_to_icon(:unavailable), do: "#{IO.ANSI.red()}✗ Unavailable#{IO.ANSI.reset()}"
  defp status_to_icon(_), do: "#{IO.ANSI.yellow()}? Unknown#{IO.ANSI.reset()}"
end
