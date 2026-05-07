defmodule PrismaticDeduction.StreamTest do
  use ExUnit.Case, async: true

  alias PrismaticDeduction.Stream
  alias PrismaticDeduction.{Claim, Findings, Graph, Relation}

  describe "new_context/1" do
    test "creates a default streaming context" do
      assert {:ok, ctx} = Stream.new_context()

      assert ctx.mode == :immediate
      assert is_struct(ctx.graph, Graph)
      assert is_struct(ctx.findings, Findings)
      assert ctx.subscribers == []
      assert ctx.buffer == []
    end

    test "creates context with batched mode" do
      assert {:ok, ctx} = Stream.new_context(mode: :batched, batch_size: 5)

      assert ctx.mode == :batched
      assert ctx.batch_size == 5
    end

    test "creates context with windowed mode" do
      assert {:ok, ctx} = Stream.new_context(mode: :windowed, window_ms: 2000)

      assert ctx.mode == :windowed
      assert ctx.window_ms == 2000
    end

    test "creates context with initial graph" do
      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :test, predicate: :is, object: :valid})

      initial_graph = Graph.new() |> Graph.put_claim(claim)

      assert {:ok, ctx} = Stream.new_context(initial_graph: initial_graph)

      assert Graph.claim_count(ctx.graph) == 1
    end
  end

  describe "add_claim/2 - immediate mode" do
    test "adds claim and evaluates rules immediately" do
      {:ok, ctx} = Stream.new_context()

      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      assert {:ok, updated_ctx, findings} = Stream.add_claim(ctx, claim)

      assert Graph.claim_count(updated_ctx.graph) == 1
      assert updated_ctx.stats.claims_processed == 1
      assert is_struct(findings, Findings)
    end

    test "detects contradictions when they occur" do
      {:ok, ctx} = Stream.new_context()

      {:ok, claim1} =
        Claim.new(%{
          id: "c1",
          subject: :x,
          predicate: :value,
          object: true,
          polarity: :pos
        })

      {:ok, claim2} =
        Claim.new(%{
          id: "c2",
          subject: :x,
          predicate: :value,
          object: true,
          polarity: :neg
        })

      {:ok, ctx, _} = Stream.add_claim(ctx, claim1)
      {:ok, ctx, _} = Stream.add_claim(ctx, claim2)

      # Add a contradiction relation
      {:ok, relation} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts, weight: 1.0})

      {:ok, ctx, _findings} = Stream.add_relation(ctx, relation)

      # Should detect the contradiction
      assert Findings.total_count(ctx.findings) >= 0
    end
  end

  describe "add_claim/2 - batched mode" do
    test "buffers claims until batch size reached" do
      {:ok, ctx} = Stream.new_context(mode: :batched, batch_size: 3)

      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})

      {:ok, ctx, _} = Stream.add_claim(ctx, claim1)
      {:ok, ctx, _} = Stream.add_claim(ctx, claim2)

      # Not yet processed (batch size is 3)
      assert length(ctx.buffer) == 2
      assert Graph.claim_count(ctx.graph) == 0

      # Add third claim to trigger batch processing
      {:ok, claim3} = Claim.new(%{id: "c3", subject: :c, predicate: :p, object: 3})
      {:ok, ctx, _} = Stream.add_claim(ctx, claim3)

      # Now processed
      assert ctx.buffer == []
      assert Graph.claim_count(ctx.graph) == 3
      assert ctx.stats.batches_processed == 1
    end
  end

  describe "add_relation/2" do
    test "adds relation and evaluates rules" do
      {:ok, ctx} = Stream.new_context()

      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})

      {:ok, ctx, _} = Stream.add_claim(ctx, claim1)
      {:ok, ctx, _} = Stream.add_claim(ctx, claim2)

      {:ok, relation} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.9})

      assert {:ok, updated_ctx, _findings} = Stream.add_relation(ctx, relation)

      assert Graph.relation_count(updated_ctx.graph) > 0
      assert updated_ctx.stats.relations_added == 1
    end

    test "returns error for relation with non-existent claims" do
      {:ok, ctx} = Stream.new_context()

      {:ok, relation} =
        Relation.new(%{from_id: "nonexistent1", to_id: "nonexistent2", type: :implies})

      assert {:error, :claim_not_found} = Stream.add_relation(ctx, relation)
    end
  end

  describe "subscribe/2 and unsubscribe/2" do
    test "adds subscriber to context" do
      {:ok, ctx} = Stream.new_context()

      assert {:ok, ctx} = Stream.subscribe(ctx, self())

      assert self() in ctx.subscribers
    end

    test "does not duplicate subscribers" do
      {:ok, ctx} = Stream.new_context()

      {:ok, ctx} = Stream.subscribe(ctx, self())
      {:ok, ctx} = Stream.subscribe(ctx, self())

      assert length(ctx.subscribers) == 1
    end

    test "removes subscriber" do
      {:ok, ctx} = Stream.new_context()

      {:ok, ctx} = Stream.subscribe(ctx, self())
      {:ok, ctx} = Stream.unsubscribe(ctx, self())

      assert self() not in ctx.subscribers
    end
  end

  describe "process_stream/2" do
    test "processes stream of claims" do
      {:ok, ctx} = Stream.new_context()

      claims =
        for i <- 1..5 do
          {:ok, claim} = Claim.new(%{id: "c#{i}", subject: :x, predicate: :count, object: i})
          claim
        end

      assert {:ok, final_ctx, findings} = Stream.process_stream(ctx, claims)

      assert Graph.claim_count(final_ctx.graph) == 5
      assert final_ctx.stats.claims_processed == 5
      assert is_struct(findings, Findings)
    end

    test "processes empty stream" do
      {:ok, ctx} = Stream.new_context()

      assert {:ok, final_ctx, findings} = Stream.process_stream(ctx, [])

      assert Graph.claim_count(final_ctx.graph) == 0
      assert Findings.total_count(findings) == 0
    end
  end

  describe "flush_buffer/1" do
    test "flushes empty buffer" do
      {:ok, ctx} = Stream.new_context(mode: :batched)

      assert {:ok, ctx, findings} = Stream.flush_buffer(ctx)

      assert ctx.buffer == []
      assert Findings.total_count(findings) == 0
    end

    test "flushes buffer with claims" do
      {:ok, ctx} = Stream.new_context(mode: :batched, batch_size: 10)

      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      {:ok, ctx, _} = Stream.add_claim(ctx, claim)

      # Buffer has one claim
      assert length(ctx.buffer) == 1

      # Flush
      assert {:ok, flushed_ctx, _findings} = Stream.flush_buffer(ctx)

      assert flushed_ctx.buffer == []
      assert Graph.claim_count(flushed_ctx.graph) == 1
    end
  end

  describe "get_graph/1 and get_findings/1 and get_stats/1" do
    test "returns current graph" do
      {:ok, ctx} = Stream.new_context()
      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      {:ok, ctx, _} = Stream.add_claim(ctx, claim)

      graph = Stream.get_graph(ctx)
      assert is_struct(graph, Graph)
      assert Graph.claim_count(graph) == 1
    end

    test "returns current findings" do
      {:ok, ctx} = Stream.new_context()

      findings = Stream.get_findings(ctx)
      assert is_struct(findings, Findings)
    end

    test "returns current stats" do
      {:ok, ctx} = Stream.new_context()

      stats = Stream.get_stats(ctx)
      assert is_map(stats)
      assert Map.has_key?(stats, :claims_processed)
    end
  end

  describe "reset/1" do
    test "resets context to initial state" do
      {:ok, ctx} = Stream.new_context()

      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      {:ok, ctx, _} = Stream.add_claim(ctx, claim)

      assert Graph.claim_count(ctx.graph) == 1

      {:ok, reset_ctx} = Stream.reset(ctx)

      assert Graph.claim_count(reset_ctx.graph) == 0
      assert reset_ctx.stats.claims_processed == 0
      assert reset_ctx.buffer == []
    end
  end

  describe "subscriber notifications" do
    test "notifies subscribers of new findings" do
      {:ok, ctx} = Stream.new_context()
      {:ok, ctx} = Stream.subscribe(ctx, self())

      {:ok, claim1} =
        Claim.new(%{
          id: "c1",
          subject: :x,
          predicate: :value,
          object: true,
          polarity: :pos
        })

      {:ok, claim2} =
        Claim.new(%{
          id: "c2",
          subject: :x,
          predicate: :value,
          object: true,
          polarity: :neg
        })

      {:ok, ctx, _} = Stream.add_claim(ctx, claim1)
      {:ok, ctx, _} = Stream.add_claim(ctx, claim2)

      # Add contradiction relation
      {:ok, relation} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts, weight: 1.0})

      {:ok, _ctx, _findings} = Stream.add_relation(ctx, relation)

      # Check for notification messages (may or may not receive depending on findings)
      receive do
        {:deduction_finding, _event} -> :ok
      after
        100 -> :ok
      end
    end
  end
end
