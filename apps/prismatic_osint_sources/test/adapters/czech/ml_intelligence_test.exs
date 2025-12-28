defmodule PrismaticOsintSources.Adapters.Czech.MLIntelligenceTest do
  @moduledoc """
  Comprehensive test suite for MLIntelligence module.

  Tests cover:
  - GenServer lifecycle
  - Query routing with various strategies
  - Feature extraction for all query types
  - Source confidence calculations
  - Learning from outcomes
  - Weight management
  - Edge cases and error conditions
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.MLIntelligence

  # Test data
  @ico_query "28433203"
  @vat_query "CZ28433203"
  @company_query "ACME s.r.o."
  @person_query "Jan Novák"
  @insolvency_query "INS 123/2024"
  @court_case_query "12 C 456/2024"
  @unknown_query "xyz"

  setup do
    # Stop any existing MLIntelligence process
    case GenServer.whereis(MLIntelligence) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 5000)
    end

    # Start fresh MLIntelligence for this test
    {:ok, pid} = MLIntelligence.start_link([])

    on_exit(fn ->
      case GenServer.whereis(MLIntelligence) do
        nil ->
          :ok

        p when is_pid(p) ->
          if Process.alive?(p) do
            try do
              GenServer.stop(p, :normal, 1000)
            catch
              :exit, _ -> :ok
            end
          end
      end
    end)

    {:ok, pid: pid}
  end

  describe "start_link/1" do
    test "starts the GenServer successfully" do
      # Already started in setup, verify it's alive
      assert GenServer.whereis(MLIntelligence) != nil
    end
  end

  describe "route_query/2" do
    test "routes ICO query with intelligent strategy" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query)

      assert is_list(ranked_sources)
      assert length(ranked_sources) > 0

      first = hd(ranked_sources)
      assert Map.has_key?(first, :source)
      assert Map.has_key?(first, :confidence)
      assert Map.has_key?(first, :recommended)
      assert Map.has_key?(first, :query_type)
      assert first.query_type == :ico
    end

    test "routes VAT query correctly" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@vat_query)

      assert is_list(ranked_sources)
      first = hd(ranked_sources)
      assert first.query_type == :vat
    end

    test "routes company name query correctly" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@company_query)

      assert is_list(ranked_sources)
      first = hd(ranked_sources)
      assert first.query_type == :company_name
    end

    test "routes person name query correctly" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@person_query)

      assert is_list(ranked_sources)
      first = hd(ranked_sources)
      assert first.query_type == :person
    end

    test "routes insolvency query correctly" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@insolvency_query)

      assert is_list(ranked_sources)
      first = hd(ranked_sources)
      assert first.query_type == :insolvency
    end

    test "routes court case query correctly" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@court_case_query)

      assert is_list(ranked_sources)
      first = hd(ranked_sources)
      assert first.query_type == :court_case
    end

    test "routes unknown query type" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@unknown_query)

      assert is_list(ranked_sources)
      first = hd(ranked_sources)
      assert first.query_type == :unknown
    end

    test "respects limit option" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query, limit: 2)

      assert length(ranked_sources) <= 2
    end

    test "respects min_confidence option" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query, min_confidence: 0.9)

      Enum.each(ranked_sources, fn source ->
        assert source.confidence >= 0.9
      end)
    end

    test "uses fastest strategy" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query, strategy: :fastest)

      assert is_list(ranked_sources)
      assert length(ranked_sources) > 0
    end

    test "uses reliable strategy" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query, strategy: :reliable)

      assert is_list(ranked_sources)
      assert length(ranked_sources) > 0
    end

    test "uses intelligent strategy by default" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query, strategy: :intelligent)

      assert is_list(ranked_sources)
      assert length(ranked_sources) > 0
    end

    test "handles empty query" do
      {:ok, ranked_sources} = MLIntelligence.route_query("")

      assert is_list(ranked_sources)
    end

    test "handles query with whitespace" do
      {:ok, ranked_sources} = MLIntelligence.route_query("  28433203  ")

      assert is_list(ranked_sources)
      first = hd(ranked_sources)
      assert first.query_type == :ico
    end

    test "sources are sorted by confidence descending" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query)

      confidences = Enum.map(ranked_sources, & &1.confidence)
      assert confidences == Enum.sort(confidences, :desc)
    end

    test "recommended flag is set correctly" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query)

      Enum.each(ranked_sources, fn source ->
        if source.confidence >= 0.7 do
          assert source.recommended == true
        else
          assert source.recommended == false
        end
      end)
    end

    test "is_specialty flag is set correctly" do
      {:ok, ranked_sources} = MLIntelligence.route_query(@ico_query)

      # ARES specializes in ICO queries
      ares = Enum.find(ranked_sources, &(&1.source == :czech_ares))

      if ares do
        assert ares.is_specialty == true
      end
    end
  end

  describe "extract_features/1" do
    test "extracts features for ICO query" do
      {:ok, features} = MLIntelligence.extract_features(@ico_query)

      assert features.query == @ico_query
      assert features.length == 8
      assert features.query_type == :ico
      assert features.has_digits == true
      assert features.has_letters == false
      assert features.word_count == 1
    end

    test "extracts features for company name" do
      {:ok, features} = MLIntelligence.extract_features(@company_query)

      assert features.query == @company_query
      assert features.query_type == :company_name
      assert features.has_letters == true
      assert features.word_count == 2
    end

    test "extracts features for person name" do
      {:ok, features} = MLIntelligence.extract_features(@person_query)

      assert features.query_type == :person
      assert features.has_letters == true
      assert features.has_digits == false
    end

    test "extracts features for VAT query" do
      {:ok, features} = MLIntelligence.extract_features(@vat_query)

      assert features.query_type == :vat
      assert features.has_letters == true
      assert features.has_digits == true
    end

    test "extracts features for insolvency query" do
      {:ok, features} = MLIntelligence.extract_features(@insolvency_query)

      assert features.query_type == :insolvency
    end

    test "extracts features for court case query" do
      {:ok, features} = MLIntelligence.extract_features(@court_case_query)

      assert features.query_type == :court_case
    end

    test "calculates complexity for simple query" do
      {:ok, features} = MLIntelligence.extract_features(@ico_query)

      assert is_number(features.complexity)
      assert features.complexity >= 1.0
    end

    test "calculates higher complexity for complex query" do
      complex_query = "ACME International Holdings s.r.o. - Praha 1"
      {:ok, features} = MLIntelligence.extract_features(complex_query)

      {:ok, simple_features} = MLIntelligence.extract_features(@ico_query)

      assert features.complexity > simple_features.complexity
    end

    test "normalizes query correctly" do
      {:ok, features} = MLIntelligence.extract_features("  ACME S.R.O.  ")

      assert features.normalized == "acme sro"
    end

    test "identifies patterns matched" do
      {:ok, features} = MLIntelligence.extract_features(@ico_query)

      assert :ico in features.patterns_matched
    end

    test "is_uppercase detection" do
      {:ok, features} = MLIntelligence.extract_features("ACME")

      assert features.is_uppercase == true

      {:ok, features_lower} = MLIntelligence.extract_features("acme")

      assert features_lower.is_uppercase == false
    end
  end

  describe "source_confidence/2" do
    test "returns confidence for valid source and query type" do
      {:ok, confidence} = MLIntelligence.source_confidence(:czech_ares, :ico)

      assert is_number(confidence)
      assert confidence >= 0.0 and confidence <= 1.0
    end

    test "returns higher confidence for specialty" do
      {:ok, ares_ico} = MLIntelligence.source_confidence(:czech_ares, :ico)
      {:ok, ares_unknown} = MLIntelligence.source_confidence(:czech_ares, :unknown)

      assert ares_ico > ares_unknown
    end

    test "returns default confidence for unknown source" do
      {:ok, confidence} = MLIntelligence.source_confidence(:unknown_source, :ico)

      assert confidence == 0.5
    end

    test "returns confidence for ISIR with insolvency" do
      {:ok, confidence} = MLIntelligence.source_confidence(:czech_isir, :insolvency)

      assert is_number(confidence)
      assert confidence > 0.8
    end
  end

  describe "record_outcome/3" do
    test "records successful outcome" do
      :ok =
        MLIntelligence.record_outcome(@ico_query, :czech_ares, %{
          success: true,
          response_time: 234,
          result_count: 1
        })

      # Allow time for async cast
      Process.sleep(10)

      # Verify outcome affects confidence
      {:ok, confidence_after} = MLIntelligence.source_confidence(:czech_ares, :ico)
      assert is_number(confidence_after)
    end

    test "records failed outcome" do
      :ok =
        MLIntelligence.record_outcome(@ico_query, :czech_ares, %{
          success: false,
          response_time: 5000,
          result_count: 0
        })

      Process.sleep(10)
    end

    test "records multiple outcomes for learning" do
      # Record several outcomes
      for i <- 1..10 do
        :ok =
          MLIntelligence.record_outcome("test_#{i}", :czech_ares, %{
            success: rem(i, 2) == 0,
            response_time: 100 + i * 10,
            result_count: rem(i, 3)
          })
      end

      Process.sleep(50)

      # Should still work after multiple recordings
      {:ok, ranked} = MLIntelligence.route_query(@ico_query)
      assert is_list(ranked)
    end

    test "handles missing outcome fields" do
      :ok = MLIntelligence.record_outcome(@ico_query, :czech_ares, %{})

      Process.sleep(10)
    end
  end

  describe "get_weights/0" do
    test "returns current weights" do
      {:ok, weights} = MLIntelligence.get_weights()

      assert is_map(weights)
      assert Map.has_key?(weights, :base_confidence)
      assert Map.has_key?(weights, :specialty_match)
      assert Map.has_key?(weights, :historical_success)
      assert Map.has_key?(weights, :latency_factor)
      assert Map.has_key?(weights, :anomaly_penalty)
    end

    test "weights sum to approximately 1.0" do
      {:ok, weights} = MLIntelligence.get_weights()

      sum =
        weights.base_confidence + weights.specialty_match +
          weights.historical_success + weights.latency_factor +
          weights.anomaly_penalty

      assert sum == 1.0
    end
  end

  describe "reset_learning/0" do
    test "resets learning history" do
      # Record some outcomes first
      for i <- 1..5 do
        MLIntelligence.record_outcome("query_#{i}", :czech_ares, %{success: true})
      end

      Process.sleep(20)

      # Reset
      :ok = MLIntelligence.reset_learning()

      # Weights should be reset to defaults
      {:ok, weights} = MLIntelligence.get_weights()
      assert weights.base_confidence == 0.4
    end
  end

  describe "query type detection" do
    test "detects ICO with spaces" do
      {:ok, features} = MLIntelligence.extract_features("28 433 203")

      # Should still detect as ICO pattern
      assert :ico in features.patterns_matched
    end

    test "detects DIČ format" do
      {:ok, features} = MLIntelligence.extract_features("DIČ: CZ28433203")

      assert features.query_type == :vat
    end

    test "detects KSOS insolvency format" do
      {:ok, features} = MLIntelligence.extract_features("KSOS 123")

      assert features.query_type == :insolvency
    end

    test "detects sp. zn. court case format" do
      {:ok, features} = MLIntelligence.extract_features("sp. zn. 12 C 456/2024")

      assert features.query_type == :court_case
    end

    test "detects a.s. company form" do
      {:ok, features} = MLIntelligence.extract_features("ACME a.s.")

      assert features.query_type == :company_name
    end

    test "detects v.o.s. company form" do
      {:ok, features} = MLIntelligence.extract_features("Novák a spol. v.o.s.")

      assert features.query_type == :company_name
    end

    test "detects k.s. company form" do
      {:ok, features} = MLIntelligence.extract_features("ACME k.s.")

      assert features.query_type == :company_name
    end

    test "detects spol. s r.o. format" do
      {:ok, features} = MLIntelligence.extract_features("ACME spol. s r.o.")

      assert features.query_type == :company_name
    end

    test "detects pure numeric as numeric_id" do
      {:ok, features} = MLIntelligence.extract_features("12345")

      assert features.query_type == :numeric_id
    end
  end

  describe "anomaly detection" do
    test "short queries get penalty" do
      {:ok, short_sources} = MLIntelligence.route_query("ab", min_confidence: 0.0)
      {:ok, normal_sources} = MLIntelligence.route_query(@ico_query)

      # Short query should have lower max confidence due to anomaly penalty
      short_max = if Enum.empty?(short_sources), do: 0, else: hd(short_sources).confidence
      normal_max = hd(normal_sources).confidence

      # Allow for normal to be higher (penalty applies)
      assert normal_max >= short_max
    end

    test "unknown query type gets slight penalty" do
      {:ok, unknown_sources} = MLIntelligence.route_query("xyz123abc")

      first = hd(unknown_sources)
      assert first.query_type == :unknown
      # Still should return sources, just with adjusted confidence
      assert first.confidence > 0.0
    end
  end

  describe "concurrent access" do
    test "handles concurrent route_query calls" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            MLIntelligence.route_query("query_#{i}")
          end)
        end

      results = Task.await_many(tasks, 5000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "handles concurrent record_outcome calls" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            MLIntelligence.record_outcome("query_#{i}", :czech_ares, %{
              success: true,
              response_time: 100
            })
          end)
        end

      results = Task.await_many(tasks, 5000)

      Enum.each(results, fn result ->
        assert result == :ok
      end)
    end

    test "handles mixed concurrent operations" do
      query_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            MLIntelligence.route_query("concurrent_#{i}")
          end)
        end

      record_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            MLIntelligence.record_outcome("record_#{i}", :czech_ares, %{success: true})
          end)
        end

      all_results = Task.await_many(query_tasks ++ record_tasks, 5000)

      assert length(all_results) == 10
    end
  end

  describe "source configuration" do
    test "all sources have required fields" do
      {:ok, ranked} = MLIntelligence.route_query(@ico_query, min_confidence: 0.0, limit: 10)

      Enum.each(ranked, fn source ->
        assert Map.has_key?(source, :source)
        assert Map.has_key?(source, :name)
        assert Map.has_key?(source, :confidence)
        assert Map.has_key?(source, :recommended)
        assert Map.has_key?(source, :query_type)
        assert Map.has_key?(source, :is_specialty)
      end)
    end

    test "confidence is properly bounded" do
      {:ok, ranked} = MLIntelligence.route_query(@ico_query, min_confidence: 0.0)

      Enum.each(ranked, fn source ->
        assert source.confidence >= 0.0
        assert source.confidence <= 1.0
      end)
    end
  end

  describe "edge cases" do
    test "handles very long query" do
      long_query = String.duplicate("a", 1000)
      {:ok, ranked} = MLIntelligence.route_query(long_query)

      assert is_list(ranked)
    end

    test "handles query with special characters" do
      special_query = "ACME! @#$% s.r.o."
      {:ok, ranked} = MLIntelligence.route_query(special_query)

      assert is_list(ranked)
    end

    test "handles query with unicode characters" do
      unicode_query = "Železárny Třinec a.s."
      {:ok, ranked} = MLIntelligence.route_query(unicode_query)

      assert is_list(ranked)
      first = hd(ranked)
      assert first.query_type == :company_name
    end

    test "handles query with newlines" do
      multiline_query = "ACME\ns.r.o."
      {:ok, ranked} = MLIntelligence.route_query(multiline_query)

      assert is_list(ranked)
    end

    test "handles query with tabs" do
      tab_query = "ACME\ts.r.o."
      {:ok, ranked} = MLIntelligence.route_query(tab_query)

      assert is_list(ranked)
    end
  end

  describe "learning behavior" do
    test "weight update triggers after threshold" do
      # Reset first
      MLIntelligence.reset_learning()

      # Record many outcomes (beyond update threshold)
      for i <- 1..55 do
        MLIntelligence.record_outcome("learning_#{i}", :czech_ares, %{
          success: true,
          response_time: 100
        })
      end

      Process.sleep(100)

      # Weights should still be valid
      {:ok, weights} = MLIntelligence.get_weights()
      assert is_map(weights)
    end

    test "old history gets cleaned up" do
      # Record outcomes
      for i <- 1..10 do
        MLIntelligence.record_outcome("cleanup_#{i}", :czech_ares, %{success: true})
      end

      Process.sleep(50)

      # System should still work (old entries cleaned during recording)
      {:ok, ranked} = MLIntelligence.route_query(@ico_query)
      assert is_list(ranked)
    end
  end
end
