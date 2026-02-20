defmodule PrismaticDd.AiAnalysisTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.AiAnalysis

  @test_entity %{
    id: "test-entity-1",
    name: "John Doe",
    type: :person,
    identifiers: %{
      "linkedin" => "https://linkedin.com/in/johndoe",
      "twitter" => "https://twitter.com/johndoe",
      "email" => "john@example.com"
    },
    analysis: %{
      "digital_footprint" => %{
        "results" => %{
          "footprint_score" => 7,
          "platforms_found" => ["linkedin", "twitter"]
        }
      }
    },
    documents: [],
    attributes: %{},
    metadata: %{}
  }

  @test_entity_2 %{
    id: "test-entity-2",
    name: "Acme Corp",
    type: :company,
    identifiers: %{"ares" => "12345678"},
    analysis: %{},
    documents: [],
    attributes: %{},
    metadata: %{}
  }

  setup do
    # Clean up ETS table before each test
    if :ets.whereis(:dd_ai_analysis_cache) != :undefined do
      :ets.delete_all_objects(:dd_ai_analysis_cache)
    end

    :ok
  end

  describe "init/0" do
    test "creates ETS table" do
      assert :ok = AiAnalysis.init()
      assert :ets.whereis(:dd_ai_analysis_cache) != :undefined
    end

    test "is idempotent" do
      assert :ok = AiAnalysis.init()
      assert :ok = AiAnalysis.init()
    end
  end

  describe "store_analysis/2 and get_analysis/1" do
    test "stores and retrieves analysis" do
      analysis = %{content: "Test analysis", status: :complete}
      assert :ok = AiAnalysis.store_analysis("entity-1", analysis)
      assert %{content: "Test analysis"} = AiAnalysis.get_analysis("entity-1")
    end

    test "returns nil for non-existent entity" do
      assert nil == AiAnalysis.get_analysis("non-existent")
    end

    test "overwrites existing analysis" do
      AiAnalysis.store_analysis("entity-1", %{content: "First"})
      AiAnalysis.store_analysis("entity-1", %{content: "Second"})
      assert %{content: "Second"} = AiAnalysis.get_analysis("entity-1")
    end
  end

  describe "get_all_analyses/0" do
    test "returns all cached analyses" do
      AiAnalysis.store_analysis("entity-1", %{content: "Analysis 1"})
      AiAnalysis.store_analysis("entity-2", %{content: "Analysis 2"})

      all = AiAnalysis.get_all_analyses()
      assert map_size(all) == 2
      assert all["entity-1"].content == "Analysis 1"
      assert all["entity-2"].content == "Analysis 2"
    end

    test "returns empty map when no analyses" do
      assert %{} = AiAnalysis.get_all_analyses()
    end
  end

  describe "clear_analysis/1" do
    test "removes specific analysis" do
      AiAnalysis.store_analysis("entity-1", %{content: "Test"})
      assert :ok = AiAnalysis.clear_analysis("entity-1")
      assert nil == AiAnalysis.get_analysis("entity-1")
    end
  end

  describe "analyze_entity/1" do
    test "generates fallback analysis when Ollama is unavailable" do
      result = AiAnalysis.analyze_entity(@test_entity)

      assert result.entity_id == "test-entity-1"
      assert result.entity_name == "John Doe"
      assert is_binary(result.content)
      assert String.length(result.content) > 0
      assert result.status in [:complete, :fallback]
      assert is_float(result.confidence)
      assert %DateTime{} = result.analyzed_at
    end

    test "returns cached result on second call" do
      result1 = AiAnalysis.analyze_entity(@test_entity)
      result2 = AiAnalysis.analyze_entity(@test_entity)

      assert result1.content == result2.content
      assert result1.analyzed_at == result2.analyzed_at
    end
  end

  describe "refresh_entity/1" do
    test "clears cache and regenerates analysis" do
      first = AiAnalysis.analyze_entity(@test_entity)
      refreshed = AiAnalysis.refresh_entity(@test_entity)

      assert refreshed.entity_id == first.entity_id
      assert refreshed.entity_name == first.entity_name
    end
  end

  describe "analyze_entity_async/2" do
    test "sends result to caller process" do
      assert :ok = AiAnalysis.analyze_entity_async(@test_entity, self())

      assert_receive {:ai_analysis_complete, "test-entity-1", result}, 10_000
      assert result.entity_id == "test-entity-1"
      assert is_binary(result.content)
    end
  end

  describe "analyze_entities_async/2" do
    test "sends bulk results to caller process" do
      entities = [@test_entity, @test_entity_2]
      assert :ok = AiAnalysis.analyze_entities_async(entities, self())

      assert_receive {:ai_bulk_analysis_complete, results}, 30_000
      assert is_map(results)
      assert Map.has_key?(results, "test-entity-1")
      assert Map.has_key?(results, "test-entity-2")
    end
  end
end
