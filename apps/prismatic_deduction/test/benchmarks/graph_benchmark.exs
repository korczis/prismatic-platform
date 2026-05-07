defmodule PrismaticDeduction.Benchmarks.GraphBenchmark do
  @moduledoc """
  Benchee benchmarks for PrismaticDeduction.Graph operations.

  Run with: mix run test/benchmarks/graph_benchmark.exs
  """

  alias PrismaticDeduction.{Claim, Graph, Relation}

  def run do
    IO.puts("\n=== PrismaticDeduction Graph Benchmarks ===\n")

    # Generate test data
    small_claims = generate_claims(100)
    medium_claims = generate_claims(1_000)
    large_claims = generate_claims(10_000)

    small_graph = build_graph(small_claims)
    medium_graph = build_graph(medium_claims)
    large_graph = build_graph(large_claims)

    # Run benchmarks
    Benchee.run(
      %{
        "put_claim (empty graph)" => fn ->
          {:ok, claim} =
            Claim.new(%{id: "new_claim", subject: :test, predicate: :value, object: 1})

          Graph.new() |> Graph.put_claim(claim)
        end,
        "put_claim (100 claims)" => fn ->
          {:ok, claim} =
            Claim.new(%{id: "new_claim", subject: :test, predicate: :value, object: 1})

          Graph.put_claim(small_graph, claim)
        end,
        "put_claim (1K claims)" => fn ->
          {:ok, claim} =
            Claim.new(%{id: "new_claim", subject: :test, predicate: :value, object: 1})

          Graph.put_claim(medium_graph, claim)
        end,
        "put_claim (10K claims)" => fn ->
          {:ok, claim} =
            Claim.new(%{id: "new_claim", subject: :test, predicate: :value, object: 1})

          Graph.put_claim(large_graph, claim)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/graph_put_claim.html"}
      ]
    )

    # Query benchmarks
    Benchee.run(
      %{
        "get_claim (100 claims)" => fn ->
          Graph.get_claim(small_graph, "c50")
        end,
        "get_claim (1K claims)" => fn ->
          Graph.get_claim(medium_graph, "c500")
        end,
        "get_claim (10K claims)" => fn ->
          Graph.get_claim(large_graph, "c5000")
        end,
        "has_claim? (100 claims)" => fn ->
          Graph.has_claim?(small_graph, "c50")
        end,
        "has_claim? (1K claims)" => fn ->
          Graph.has_claim?(medium_graph, "c500")
        end,
        "has_claim? (10K claims)" => fn ->
          Graph.has_claim?(large_graph, "c5000")
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/graph_queries.html"}
      ]
    )

    # Filter benchmarks
    Benchee.run(
      %{
        "filter_claims (100 claims)" => fn ->
          Graph.filter_claims(small_graph, fn c -> c.confidence > 0.5 end)
        end,
        "filter_claims (1K claims)" => fn ->
          Graph.filter_claims(medium_graph, fn c -> c.confidence > 0.5 end)
        end,
        "filter_claims (10K claims)" => fn ->
          Graph.filter_claims(large_graph, fn c -> c.confidence > 0.5 end)
        end,
        "all_claims (100 claims)" => fn ->
          Graph.all_claims(small_graph)
        end,
        "all_claims (1K claims)" => fn ->
          Graph.all_claims(medium_graph)
        end,
        "all_claims (10K claims)" => fn ->
          Graph.all_claims(large_graph)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "test/benchmarks/results/graph_filters.html"}
      ]
    )

    IO.puts("\n=== Benchmarks Complete ===\n")
  end

  defp generate_claims(count) do
    for i <- 1..count do
      {:ok, claim} =
        Claim.new(%{
          id: "c#{i}",
          subject: :"entity_#{rem(i, 100)}",
          predicate: :"pred_#{rem(i, 20)}",
          object: i,
          confidence: :rand.uniform()
        })

      claim
    end
  end

  defp build_graph(claims) do
    Enum.reduce(claims, Graph.new(), fn claim, graph ->
      Graph.put_claim(graph, claim)
    end)
  end
end

# Create results directory
File.mkdir_p!("test/benchmarks/results")

# Run benchmarks
PrismaticDeduction.Benchmarks.GraphBenchmark.run()
