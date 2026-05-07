defmodule Darwinization.Test.IRFixtures do
  @moduledoc """
  Shared test fixtures for IR/PVM testing.

  Provides properly structured IR.Case, IR.Node, IR.Edge instances
  that comply with enforce_keys and type specifications.
  """

  alias IR.Case, as: IRCase
  alias IR.Edge, as: IREdge
  alias IR.Node, as: IRNode

  @doc """
  Creates a sample IR.Case with all required fields for testing.
  """
  def sample_ir_case(opts \\ []) do
    case_id = Keyword.get(opts, :case_id, "ir-case-2025-12-10-test-001")
    version = Keyword.get(opts, :version, "1.0.0")
    pilot_scenario = Keyword.get(opts, :pilot_scenario, "test_osint_investigation")

    nodes = Keyword.get(opts, :nodes, [
      sample_node("n1_fetch", :input, "fetch_data"),
      sample_node("n2_transform", :transform, "parse_json"),
      sample_node("n3_analyze", :transform, "extract_entities"),
      sample_node("n4_store", :side_effect, "store_results")
    ])

    edges = Keyword.get(opts, :edges, [
      sample_edge("n1_fetch", "n2_transform", ["raw_data"]),
      sample_edge("n2_transform", "n3_analyze", ["parsed_data"]),
      sample_edge("n3_analyze", "n4_store", ["entities"])
    ])

    outputs = Keyword.get(opts, :outputs, [
      %{from: "n4_store", artifact: "stored_results", as: "results"}
    ])

    %IRCase{
      case_id: case_id,
      version: version,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      pilot_scenario: pilot_scenario,
      metadata: %{
        author: :llm,
        source: "test_fixture_generator",
        tags: ["test", "osint", "fixtures"]
      },
      nodes: nodes,
      edges: edges,
      outputs: outputs
    }
  end

  @doc """
  Creates a sample IR.Node with all required fields.
  """
  def sample_node(id, kind \\ :transform, op \\ "process_data") do
    %IRNode{
      id: id,
      kind: kind,
      name: "#{id} operation",
      description: "Test node for #{id}",
      op: op,
      params: %{test_param: true},
      inputs: [%{from: "previous", artifact: "input_data"}],
      outputs: [%{artifact: "output_data", type: :json}],
      constraints: %{
        required: true,
        max_retries: 2,
        timeout_ms: 30_000,
        idempotent: true
      },
      guards: %{
        when: [],
        on_failure: :skip
      },
      tags: ["test:fixture"]
    }
  end

  @doc """
  Creates a sample IR.Edge with all required fields.
  """
  def sample_edge(from, to, artifacts \\ ["data"]) do
    %IREdge{
      from: from,
      to: to,
      artifacts: artifacts,
      kind: :data,
      conditions: nil
    }
  end

  @doc """
  Creates a sample genome map for genetic algorithm testing.
  """
  def sample_genome(opts \\ []) do
    id = Keyword.get(opts, :id, "genome_test_001")
    ir_case = Keyword.get(opts, :ir_case, sample_ir_case())
    fitness_score = Keyword.get(opts, :fitness_score, 0.75)
    generation = Keyword.get(opts, :generation, 5)

    %{
      id: id,
      ir_case: ir_case,
      fitness: %{
        score: fitness_score,
        components: %{
          performance: 0.8,
          quality: 0.7,
          correctness: 0.75
        }
      },
      lineage: %{
        generation: generation,
        mutations: [],
        parent_ids: []
      },
      metadata: %{
        mutable: true,
        created_at: DateTime.utc_now(),
        tags: ["test"]
      }
    }
  end

  @doc """
  Creates a population of genomes for evolution testing.
  """
  def sample_population(size \\ 10) do
    for i <- 1..size do
      sample_genome(
        id: "genome_pop_#{String.pad_leading(to_string(i), 3, "0")}",
        fitness_score: :rand.uniform() * 0.5 + 0.5,
        generation: :rand.uniform(10)
      )
    end
  end

  @doc """
  Creates a hotspot map for mutation targeting.
  """
  def sample_hotspot_map do
    %{
      "n1_fetch" => %{mutation_count: 10, improvement_rate: 0.8},
      "n2_transform" => %{mutation_count: 5, improvement_rate: 0.3},
      "n3_analyze" => %{mutation_count: 15, improvement_rate: 0.9},
      "n4_store" => %{mutation_count: 2, improvement_rate: 0.1}
    }
  end

  @doc """
  Creates sample objectives for multi-objective optimization.
  """
  def sample_objectives do
    [
      %{
        name: :performance,
        weight: 0.4,
        direction: :maximize,
        evaluator: fn genome -> genome.fitness.components.performance end
      },
      %{
        name: :quality,
        weight: 0.3,
        direction: :maximize,
        evaluator: fn genome -> genome.fitness.components.quality end
      },
      %{
        name: :correctness,
        weight: 0.3,
        direction: :maximize,
        evaluator: fn genome -> genome.fitness.components.correctness end
      }
    ]
  end

  @doc """
  Creates sample swarm configuration.
  """
  def sample_swarm_config do
    %{
      algorithm: :pso,
      swarm_size: 20,
      max_iterations: 100,
      cognitive_weight: 2.0,
      social_weight: 2.0,
      inertia_weight: 0.7,
      convergence_threshold: 0.001
    }
  end

  @doc """
  Creates a minimal valid IR.Case for basic testing.
  """
  def minimal_ir_case do
    %IRCase{
      case_id: "ir-case-minimal",
      version: "1.0.0",
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      pilot_scenario: "minimal_test",
      metadata: %{author: :llm, source: "test", tags: ["minimal"]},
      nodes: [
        %IRNode{
          id: "n1",
          kind: :input,
          name: "Input",
          op: "input",
          inputs: [],
          outputs: [%{artifact: "data", type: :any}],
          constraints: %{required: true, max_retries: 1, timeout_ms: 5000}
        }
      ],
      edges: [],
      outputs: [%{from: "n1", artifact: "data", as: "output"}]
    }
  end

  @doc """
  Creates a complex IR.Case with many nodes for stress testing.
  """
  def complex_ir_case(node_count \\ 20) do
    nodes = for i <- 1..node_count do
      kind = case rem(i, 4) do
        0 -> :side_effect
        1 -> :input
        2 -> :transform
        3 -> :transform
      end
      sample_node("n#{i}", kind, "op_#{i}")
    end

    edges = for i <- 1..(node_count - 1) do
      sample_edge("n#{i}", "n#{i + 1}", ["data_#{i}"])
    end

    sample_ir_case(
      case_id: "ir-case-complex-#{node_count}",
      pilot_scenario: "stress_test",
      nodes: nodes,
      edges: edges,
      outputs: [%{from: "n#{node_count}", artifact: "output_data", as: "final_output"}]
    )
  end
end
