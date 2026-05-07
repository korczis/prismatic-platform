defmodule PrismaticDeduction.Benchmarks.IntegrationBenchmark do
  @moduledoc """
  Benchee benchmarks for Lean4, Prolog, and DIL integrations.

  Run with: mix run test/benchmarks/integration_benchmark.exs
  """

  alias PrismaticDeduction.{Claim, Findings, Graph, Relation, Rules}
  alias PrismaticDeduction.Lean4.TheoremGenerator
  alias PrismaticDeduction.Prolog.Exporter
  alias PrismaticDeduction.DIL.Adapter

  def run do
    IO.puts("\n=== PrismaticDeduction Integration Benchmarks ===\n")

    # Generate test data
    small_graph = build_graph_with_findings(50)
    medium_graph = build_graph_with_findings(200)
    large_graph = build_graph_with_findings(500)

    small_findings = Rules.run(small_graph)
    medium_findings = Rules.run(medium_graph)
    large_findings = Rules.run(large_graph)

    # Lean4 benchmarks
    Benchee.run(
      %{
        "Lean4 generate (50 claims)" => fn ->
          TheoremGenerator.generate(small_findings)
        end,
        "Lean4 generate (200 claims)" => fn ->
          TheoremGenerator.generate(medium_findings)
        end,
        "Lean4 generate (500 claims)" => fn ->
          TheoremGenerator.generate(large_findings)
        end,
        "Lean4 graph_to_axioms (50 claims)" => fn ->
          TheoremGenerator.graph_to_axioms(small_graph)
        end,
        "Lean4 graph_to_axioms (200 claims)" => fn ->
          TheoremGenerator.graph_to_axioms(medium_graph)
        end,
        "Lean4 proof_obligations (medium findings)" => fn ->
          TheoremGenerator.generate_proof_obligations(medium_findings)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/lean4_integration.html"}
      ]
    )

    # Prolog benchmarks
    Benchee.run(
      %{
        "Prolog export (50 claims)" => fn ->
          Exporter.export(small_graph)
        end,
        "Prolog export (200 claims)" => fn ->
          Exporter.export(medium_graph)
        end,
        "Prolog export (500 claims)" => fn ->
          Exporter.export(large_graph)
        end,
        "Prolog export_claims (200 claims)" => fn ->
          Exporter.export_claims(medium_graph)
        end,
        "Prolog export_relations (200 claims)" => fn ->
          Exporter.export_relations(medium_graph)
        end,
        "Prolog findings_to_queries (medium)" => fn ->
          Exporter.findings_to_queries(medium_findings)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/prolog_integration.html"}
      ]
    )

    # DIL benchmarks
    Benchee.run(
      %{
        "DIL to_dil_format (50 claims)" => fn ->
          Adapter.to_dil_format(small_findings)
        end,
        "DIL to_dil_format (200 claims)" => fn ->
          Adapter.to_dil_format(medium_findings)
        end,
        "DIL to_dil_format (500 claims)" => fn ->
          Adapter.to_dil_format(large_findings)
        end,
        "DIL verification_report (medium)" => fn ->
          Adapter.generate_verification_report(medium_findings)
        end,
        "DIL import_dil_data (50 events)" => fn ->
          dil_data = generate_dil_data(50)
          Adapter.import_dil_data(Graph.new(), dil_data)
        end,
        "DIL import_dil_data (200 events)" => fn ->
          dil_data = generate_dil_data(200)
          Adapter.import_dil_data(Graph.new(), dil_data)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/dil_integration.html"}
      ]
    )

    IO.puts("\n=== Integration Benchmarks Complete ===\n")
  end

  defp build_graph_with_findings(claim_count) do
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

    # Add relations to generate findings
    relation_count = div(claim_count, 4)
    relation_types = [:implies, :requires, :contradicts, :supports]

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

  defp generate_dil_data(count) do
    events =
      for i <- 1..count do
        %{
          event_id: "e#{i}",
          subject: :"entity_#{rem(i, 50)}",
          predicate: :"status_#{rem(i, 10)}",
          object: :active,
          confidence: 0.5 + :rand.uniform() * 0.5
        }
      end

    %{events: events, constraints: []}
  end
end

# Create results directory
File.mkdir_p!("test/benchmarks/results")

# Run benchmarks
PrismaticDeduction.Benchmarks.IntegrationBenchmark.run()
