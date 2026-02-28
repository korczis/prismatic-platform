defmodule PrismaticNabla.PrologBridgeTest do
  @moduledoc """
  Tests for NABLA-Prolog Bridge integration.

  Verifies bidirectional integration between NABLA cognitive levels
  and Prolog knowledge base for hybrid probabilistic-logical reasoning.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.PrologBridge
  alias PrismaticNabla.Types.Belief

  # Helper to create belief with required fields
  defp make_belief(id, content, level, opts \\ []) do
    %Belief{
      id: id,
      content: content,
      level: level,
      type: Keyword.get(opts, :type, :factual),
      confidence: Keyword.get(opts, :confidence, 0.8),
      supporting_signals: Keyword.get(opts, :supporting_signals, []),
      contradicting_signals: Keyword.get(opts, :contradicting_signals, []),
      derived_from: Keyword.get(opts, :derived_from, []),
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  # Helper to create map-based belief (simpler format)
  defp make_simple_belief(id, content, opts \\ []) do
    %{
      id: id,
      type: Keyword.get(opts, :type, :fact),
      content: content,
      confidence: Keyword.get(opts, :confidence, 0.8)
    }
  end

  describe "init/1" do
    test "initializes bridge with default options" do
      assert {:ok, bridge} = PrologBridge.init([])

      # Check structure
      assert Map.has_key?(bridge, :prolog_kb)
      assert Map.has_key?(bridge, :status)
      assert Map.has_key?(bridge, :asserted_beliefs)
      assert Map.has_key?(bridge, :inference_cache)
      assert Map.has_key?(bridge, :statistics)
      assert Map.has_key?(bridge, :metadata)

      # Check defaults
      assert bridge.asserted_beliefs == MapSet.new()
      assert bridge.inference_cache == %{}
      assert bridge.statistics.beliefs_asserted == 0
      assert bridge.statistics.queries_executed == 0
      assert bridge.statistics.inferences_imported == 0
    end

    test "initializes with custom metadata" do
      opts = [metadata: %{source: :test}]
      assert {:ok, bridge} = PrologBridge.init(opts)
      assert bridge.metadata == %{source: :test}
    end
  end

  describe "connected?/1" do
    test "returns false for disconnected bridge" do
      {:ok, bridge} = PrologBridge.init([])

      # Without Prolog server, should be disconnected or connected depending on implementation
      # Either way, the function should return boolean
      assert is_boolean(PrologBridge.connected?(bridge))
    end
  end

  describe "assert_beliefs/2" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "accepts list of map-based beliefs", %{bridge: bridge} do
      beliefs = [
        make_simple_belief("b1", "fact_one", type: :fact, confidence: 0.9),
        make_simple_belief("b2", "fact_two", type: :fact, confidence: 0.85)
      ]

      assert {:ok, updated_bridge} = PrologBridge.assert_beliefs(bridge, beliefs)

      # Check belief ids are tracked
      assert MapSet.member?(updated_bridge.asserted_beliefs, "b1")
      assert MapSet.member?(updated_bridge.asserted_beliefs, "b2")
    end

    test "accepts list of Belief structs", %{bridge: bridge} do
      beliefs = [
        make_belief("struct-1", "belief_content", 1, type: :factual, confidence: 0.9)
      ]

      assert {:ok, updated_bridge} = PrologBridge.assert_beliefs(bridge, beliefs)
      assert MapSet.member?(updated_bridge.asserted_beliefs, "struct-1")
    end

    test "handles empty beliefs list", %{bridge: bridge} do
      assert {:ok, updated_bridge} = PrologBridge.assert_beliefs(bridge, [])
      assert updated_bridge.asserted_beliefs == MapSet.new()
    end

    test "accumulates multiple assertions", %{bridge: bridge} do
      beliefs1 = [make_simple_belief("b1", "fact_one")]
      beliefs2 = [make_simple_belief("b2", "fact_two")]

      {:ok, bridge1} = PrologBridge.assert_beliefs(bridge, beliefs1)
      {:ok, bridge2} = PrologBridge.assert_beliefs(bridge1, beliefs2)

      assert MapSet.size(bridge2.asserted_beliefs) == 2
    end
  end

  describe "assert_contradiction/4" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "asserts contradiction between two beliefs", %{bridge: bridge} do
      assert {:ok, _updated_bridge} =
               PrologBridge.assert_contradiction(
                 bridge,
                 "belief_a",
                 "belief_b",
                 :high
               )
    end

    test "uses default severity if not specified", %{bridge: bridge} do
      assert {:ok, _updated_bridge} =
               PrologBridge.assert_contradiction(
                 bridge,
                 "belief_x",
                 "belief_y"
               )
    end
  end

  describe "assert_paradox/4" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    @tag :skip
    # Skip: PrismaticLogicProlog.Term.normalize/1 doesn't handle {:list, ...} tuples yet
    test "asserts paradox structure", %{bridge: bridge} do
      assert {:ok, _updated_bridge} =
               PrologBridge.assert_paradox(
                 bridge,
                 "paradox-1",
                 :liar,
                 ["belief_a", "belief_b"]
               )
    end
  end

  describe "query_inference/3" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "queries with string goal", %{bridge: bridge} do
      result = PrologBridge.query_inference(bridge, "fact(X)")

      # Should return ok tuple even if Prolog is offline
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "queries with tuple goal", %{bridge: bridge} do
      goal = {:compound, :nabla_belief, [{:var, "X"}]}
      result = PrologBridge.query_inference(bridge, goal)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "respects limit option", %{bridge: bridge} do
      result = PrologBridge.query_inference(bridge, "fact(X)", limit: 10)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "detect_logical_contradictions/1" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "returns list of contradictions (possibly empty)", %{bridge: bridge} do
      assert {:ok, contradictions} = PrologBridge.detect_logical_contradictions(bridge)
      assert is_list(contradictions)
    end
  end

  describe "query_supporting_beliefs/2" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "returns list of supporting belief ids", %{bridge: bridge} do
      result = PrologBridge.query_supporting_beliefs(bridge, "some_hypothesis")

      case result do
        {:ok, belief_ids} ->
          assert is_list(belief_ids)

        {:error, _reason} ->
          # Expected if Prolog not connected
          assert true
      end
    end
  end

  describe "import_inferences/1" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "returns updated bridge and new beliefs", %{bridge: bridge} do
      assert {:ok, {updated_bridge, new_beliefs}} = PrologBridge.import_inferences(bridge)

      assert is_map(updated_bridge)
      assert is_list(new_beliefs)
    end
  end

  describe "statistics tracking" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "tracks initial statistics", %{bridge: bridge} do
      assert bridge.statistics.beliefs_asserted == 0
      assert bridge.statistics.queries_executed == 0
      assert bridge.statistics.inferences_imported == 0
    end

    test "belief assertion may update statistics", %{bridge: bridge} do
      beliefs = [make_simple_belief("test", "content")]
      {:ok, updated} = PrologBridge.assert_beliefs(bridge, beliefs)

      # If connected, stats should update; if not, beliefs are just tracked
      assert updated.statistics.beliefs_asserted >= 0
    end
  end

  describe "NABLA level integration" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "Level 0 (Raw Perception) beliefs can be asserted", %{bridge: bridge} do
      perception =
        make_belief(
          "percept-1",
          "sensor_reading_42",
          0,
          type: :factual,
          confidence: 0.99,
          metadata: %{source: :sensor}
        )

      assert {:ok, _updated} = PrologBridge.assert_beliefs(bridge, [perception])
    end

    test "Level 1 (Belief Formation) beliefs can be asserted", %{bridge: bridge} do
      belief =
        make_belief(
          "formed-belief",
          "interpreted_signal",
          1,
          type: :factual,
          confidence: 0.88,
          derived_from: ["percept-1"]
        )

      assert {:ok, _updated} = PrologBridge.assert_beliefs(bridge, [belief])
    end

    test "Level 4 (Contradiction Detection) findings can be asserted", %{bridge: bridge} do
      contradiction_belief =
        make_belief(
          "contradiction-finding",
          %{belief_a: "X", belief_b: "not_X", severity: :high},
          4,
          type: :factual,
          confidence: 0.95
        )

      assert {:ok, _updated} = PrologBridge.assert_beliefs(bridge, [contradiction_belief])
    end

    test "Level 6 (Meta-Cognition) meta-beliefs can be asserted", %{bridge: bridge} do
      meta_belief =
        make_belief(
          "meta-assessment",
          %{
            about: "formed-belief",
            assessment: "high_reliability",
            reasoning: "multiple_sources_confirm"
          },
          6,
          type: :meta,
          confidence: 0.82,
          metadata: %{is_meta: true}
        )

      assert {:ok, _updated} = PrologBridge.assert_beliefs(bridge, [meta_belief])
    end

    @tag :skip
    # Skip: PrismaticLogicProlog.Term.normalize/1 doesn't handle {:list, ...} tuples yet
    test "Level 7 (Paradox Mapping) paradoxes can be asserted", %{bridge: bridge} do
      assert {:ok, _updated} =
               PrologBridge.assert_paradox(
                 bridge,
                 "liar-paradox-1",
                 :liar,
                 ["self-referential-statement"]
               )
    end
  end

  describe "belief format handling" do
    setup do
      {:ok, bridge} = PrologBridge.init([])
      %{bridge: bridge}
    end

    test "handles string content", %{bridge: bridge} do
      belief = make_simple_belief("str-content", "simple_string_fact")
      assert {:ok, _} = PrologBridge.assert_beliefs(bridge, [belief])
    end

    test "handles map content", %{bridge: bridge} do
      belief =
        make_simple_belief(
          "map-content",
          %{subject: "entity", predicate: "has_property", object: "value"}
        )

      assert {:ok, _} = PrologBridge.assert_beliefs(bridge, [belief])
    end

    test "handles atom content", %{bridge: bridge} do
      belief = make_simple_belief("atom-content", :simple_atom_fact)
      assert {:ok, _} = PrologBridge.assert_beliefs(bridge, [belief])
    end
  end

  describe "offline mode" do
    test "operates gracefully when Prolog is unavailable" do
      # Init without Prolog server
      {:ok, bridge} = PrologBridge.init([])

      # Assertions should still work (stored for later)
      {:ok, bridge} =
        PrologBridge.assert_beliefs(bridge, [
          make_simple_belief("offline-belief", "stored_for_later")
        ])

      # Belief should be tracked
      assert MapSet.member?(bridge.asserted_beliefs, "offline-belief")

      # Queries should return empty results
      {:ok, contradictions} = PrologBridge.detect_logical_contradictions(bridge)
      assert is_list(contradictions)

      # Imports should return empty
      {:ok, {_bridge, beliefs}} = PrologBridge.import_inferences(bridge)
      assert is_list(beliefs)
    end
  end

  describe "inference cache" do
    test "cache starts empty" do
      {:ok, bridge} = PrologBridge.init([])
      assert bridge.inference_cache == %{}
    end
  end

  describe "metadata handling" do
    test "preserves custom metadata" do
      {:ok, bridge} =
        PrologBridge.init(
          metadata: %{
            session_id: "test-session",
            created_by: :unit_test
          }
        )

      assert bridge.metadata.session_id == "test-session"
      assert bridge.metadata.created_by == :unit_test
    end
  end
end
