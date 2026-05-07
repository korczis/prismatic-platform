defmodule PrismaticDeduction.Benchmarks.RulesBenchmark do
  @moduledoc """
  Benchee benchmarks for PrismaticDeduction.Rules execution.

  Run with: mix run test/benchmarks/rules_benchmark.exs
  """

  alias PrismaticDeduction.{Claim, Graph, Relation, Rules}

  def run do
    IO.puts("\n=== PrismaticDeduction Rules Benchmarks ===\n")

    # Generate test graphs with relations
    small_graph = build_graph_with_relations(100, 50)
    medium_graph = build_graph_with_relations(500, 250)
    large_graph = build_graph_with_relations(1_000, 500)

    # Contradiction-heavy graph
    contradiction_graph = build_contradiction_graph(200)

    # Run rule execution benchmarks
    Benchee.run(
      %{
        "run (100 claims, 50 relations)" => fn ->
          Rules.run(small_graph)
        end,
        "run (500 claims, 250 relations)" => fn ->
          Rules.run(medium_graph)
        end,
        "run (1K claims, 500 relations)" => fn ->
          Rules.run(large_graph)
        end,
        "run (contradiction-heavy, 200 contradictions)" => fn ->
          Rules.run(contradiction_graph)
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/rules_execution.html"}
      ]
    )

    # Individual rule benchmarks
    Benchee.run(
      %{
        "R1 (implication contradiction)" => fn ->
          Rules.rule_implication_contradiction(
            contradiction_graph,
            [min_confidence: 0.7, min_weight: 0.5],
            PrismaticDeduction.Findings.empty()
          )
        end,
        "R2 (direct contradiction)" => fn ->
          Rules.rule_direct_contradiction(
            contradiction_graph,
            [min_confidence: 0.7, min_weight: 0.5],
            PrismaticDeduction.Findings.empty()
          )
        end,
        "R3 (missing requirement)" => fn ->
          Rules.rule_missing_requirement(
            medium_graph,
            [min_confidence: 0.7, min_weight: 0.5],
            PrismaticDeduction.Findings.empty()
          )
        end,
        "R4 (implied missing)" => fn ->
          Rules.rule_implied_missing(
            medium_graph,
            [min_confidence: 0.7, min_weight: 0.5],
            PrismaticDeduction.Findings.empty()
          )
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/rules_individual.html"}
      ]
    )

    # Threshold variation benchmarks
    Benchee.run(
      %{
        "run (min_confidence: 0.5)" => fn ->
          Rules.run(medium_graph, min_confidence: 0.5)
        end,
        "run (min_confidence: 0.7)" => fn ->
          Rules.run(medium_graph, min_confidence: 0.7)
        end,
        "run (min_confidence: 0.9)" => fn ->
          Rules.run(medium_graph, min_confidence: 0.9)
        end,
        "run (only R1 enabled)" => fn ->
          Rules.run(medium_graph, enable_r2: false, enable_r3: false, enable_r4: false)
        end,
        "run (only R2 enabled)" => fn ->
          Rules.run(medium_graph, enable_r1: false, enable_r3: false, enable_r4: false)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/rules_thresholds.html"}
      ]
    )

    IO.puts("\n=== Rules Benchmarks Complete ===\n")
  end

  defp build_graph_with_relations(claim_count, relation_count) do
    claims =
      for i <- 1..claim_count do
        {:ok, claim} =
          Claim.new(%{
            id: "c#{i}",
            subject: :"entity_#{rem(i, 50)}",
            predicate: :"pred_#{rem(i, 10)}",
            object: i,
            confidence: 0.5 + :rand.uniform() * 0.5
          })

        claim
      end

    graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

    # Add random relations
    relation_types = [:implies, :requires, :supports]

    Enum.reduce(1..relation_count, graph, fn _, acc ->
      from_idx = :rand.uniform(claim_count)
      to_idx = :rand.uniform(claim_count)

      if from_idx != to_idx do
        {:ok, relation} =
          Relation.new(%{
            from_id: "c#{from_idx}",
            to_id: "c#{to_idx}",
            type: Enum.random(relation_types),
            weight: 0.5 + :rand.uniform() * 0.5
          })

        case Graph.put_relation(acc, relation) do
          {:ok, new_graph} -> new_graph
          {:error, _} -> acc
        end
      else
        acc
      end
    end)
  end

  defp build_contradiction_graph(count) do
    # Create pairs of claims that contradict each other
    claims =
      for i <- 1..count do
        {:ok, pos_claim} =
          Claim.new(%{
            id: "pos_#{i}",
            subject: :"entity_#{i}",
            predicate: :status,
            object: :active,
            polarity: :pos,
            confidence: 0.8
          })

        {:ok, neg_claim} =
          Claim.new(%{
            id: "neg_#{i}",
            subject: :"entity_#{i}",
            predicate: :status,
            object: :active,
            polarity: :neg,
            confidence: 0.8
          })

        [pos_claim, neg_claim]
      end
      |> List.flatten()

    graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

    # Add contradiction relations
    Enum.reduce(1..count, graph, fn i, acc ->
      {:ok, relation} =
        Relation.new(%{
          from_id: "pos_#{i}",
          to_id: "neg_#{i}",
          type: :contradicts,
          weight: 0.9
        })

      case Graph.put_relation(acc, relation) do
        {:ok, new_graph} -> new_graph
        {:error, _} -> acc
      end
    end)
  end
end

# Create results directory
File.mkdir_p!("test/benchmarks/results")

# Run benchmarks
PrismaticDeduction.Benchmarks.RulesBenchmark.run()
