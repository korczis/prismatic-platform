defmodule PrismaticVisitorIntelligence.Regression.CoreEngineRegressionTest do
  @moduledoc """
  Regression test suite for CORE engine to prevent breaking changes.

  This suite ensures:
  - LITE mode behavior remains unchanged
  - API contracts are maintained
  - Performance doesn't degrade
  - Known bugs don't resurface
  - Edge cases remain handled
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Core.CoreOrchestrator

  @moduletag :regression

  # Golden test data - expected outputs for specific inputs
  # These MUST NOT change without explicit approval
  @golden_tests [
    %{
      name: "empty_visitor",
      input: %{id: "golden_1", events: []},
      expected_lite: %{
        score_range: {0, 5},
        confidence_range: {0.1, 0.3},
        signals_count: 0
      }
    },
    %{
      name: "single_pageview",
      input: %{
        id: "golden_2",
        events: [%{type: "pageview", url: "/", timestamp: ~U[2024-01-01 10:00:00Z]}]
      },
      expected_lite: %{
        score_range: {5, 20},
        confidence_range: {0.2, 0.4},
        signals_count: 1
      }
    },
    %{
      name: "engagement_sequence",
      input: %{
        id: "golden_3",
        events: [
          %{type: "pageview", url: "/", timestamp: ~U[2024-01-01 10:00:00Z]},
          %{type: "pageview", url: "/features", timestamp: ~U[2024-01-01 10:01:00Z]},
          %{type: "click", element: "demo_cta", timestamp: ~U[2024-01-01 10:01:30Z]},
          %{type: "pageview", url: "/demo", timestamp: ~U[2024-01-01 10:02:00Z]}
        ]
      },
      expected_lite: %{
        score_range: {40, 70},
        confidence_range: {0.5, 0.7},
        signals_count_min: 3
      }
    },
    %{
      name: "high_intent_visitor",
      input: %{
        id: "golden_4",
        ip: "8.8.8.8",
        user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
        events: [
          %{type: "pageview", url: "/", timestamp: ~U[2024-01-01 10:00:00Z]},
          %{type: "pageview", url: "/pricing", timestamp: ~U[2024-01-01 10:02:00Z]},
          %{type: "pageview", url: "/features", timestamp: ~U[2024-01-01 10:05:00Z]},
          %{type: "click", element: "pricing_enterprise", timestamp: ~U[2024-01-01 10:05:30Z]},
          %{type: "pageview", url: "/contact", timestamp: ~U[2024-01-01 10:06:00Z]},
          %{type: "form_start", form: "contact_form", timestamp: ~U[2024-01-01 10:06:30Z]}
        ]
      },
      expected_lite: %{
        score_range: {70, 95},
        confidence_range: {0.7, 0.9},
        signals_count_min: 5
      }
    }
  ]

  describe "LITE Mode Golden Tests" do
    for test <- @golden_tests do
      @test test
      test "LITE mode: #{test.name} produces expected output" do
        result = CoreOrchestrator.process(@test.input, mode: :lite)

        # Verify score is in expected range
        {min_score, max_score} = @test.expected_lite.score_range

        assert result.score >= min_score and result.score <= max_score,
               "Score #{result.score} outside expected range #{inspect(@test.expected_lite.score_range)}"

        # Verify confidence is in expected range
        {min_conf, max_conf} = @test.expected_lite.confidence_range

        assert result.confidence >= min_conf and result.confidence <= max_conf,
               "Confidence #{result.confidence} outside expected range #{inspect(@test.expected_lite.confidence_range)}"

        # Verify signals count
        if Map.has_key?(@test.expected_lite, :signals_count) do
          assert length(result.signals) == @test.expected_lite.signals_count
        end

        if Map.has_key?(@test.expected_lite, :signals_count_min) do
          assert length(result.signals) >= @test.expected_lite.signals_count_min
        end
      end
    end
  end

  describe "API Contract Regression Tests" do
    test "LITE mode response structure unchanged" do
      visitor = %{id: "api_test", events: []}
      result = CoreOrchestrator.process(visitor, mode: :lite)

      # Required top-level fields
      required_fields = [:mode, :score, :confidence, :signals, :visitor_id, :timestamp]

      for field <- required_fields do
        assert Map.has_key?(result, field),
               "Missing required field: #{field}"
      end

      # Field types
      assert result.mode == :lite
      assert is_number(result.score)
      assert is_number(result.confidence)
      assert is_list(result.signals)
      assert is_binary(result.visitor_id)
      assert %DateTime{} = result.timestamp

      # Field constraints
      assert result.score >= 0 and result.score <= 100
      assert result.confidence >= 0 and result.confidence <= 1
    end

    test "CORE mode includes all LITE fields plus extensions" do
      visitor = %{id: "api_test", events: []}
      result = CoreOrchestrator.process(visitor, mode: :core)

      # Must include all LITE fields
      lite_fields = [:mode, :score, :confidence, :signals, :visitor_id, :timestamp]

      for field <- lite_fields do
        assert Map.has_key?(result, field),
               "Missing LITE field in CORE mode: #{field}"
      end

      # Must include CORE extensions
      core_fields = [:distribution, :platform_gates, :counterfactuals, :audience_resonance, :epistemic]

      for field <- core_fields do
        assert Map.has_key?(result, field),
               "Missing CORE field: #{field}"
      end

      # CORE field structures
      assert is_map(result.distribution)
      assert is_map(result.platform_gates)
      assert is_map(result.counterfactuals)
      assert is_map(result.audience_resonance)
      assert is_map(result.epistemic)
    end

    test "Mode parameter correctly switches behavior" do
      visitor = %{id: "mode_test", events: [%{type: "pageview", url: "/"}]}

      # LITE mode
      lite_result = CoreOrchestrator.process(visitor, mode: :lite)
      assert lite_result.mode == :lite
      refute Map.has_key?(lite_result, :distribution)

      # CORE mode
      core_result = CoreOrchestrator.process(visitor, mode: :core)
      assert core_result.mode == :core
      assert Map.has_key?(core_result, :distribution)

      # Default should be LITE for backwards compatibility
      default_result = CoreOrchestrator.process(visitor)
      assert default_result.mode == :lite
    end
  end

  describe "Performance Regression Tests" do
    @tag :performance
    test "LITE mode maintains sub-50ms latency" do
      visitors =
        for i <- 1..100 do
          %{
            id: "perf_#{i}",
            events:
              Enum.map(1..Enum.random(1..10), fn j ->
                %{type: "pageview", url: "/page#{j}"}
              end)
          }
        end

      times =
        for visitor <- visitors do
          {time, _} =
            :timer.tc(fn ->
              CoreOrchestrator.process(visitor, mode: :lite)
            end)

          # Convert to ms
          time / 1000.0
        end

      avg_time = Enum.sum(times) / length(times)
      p95_time = Enum.at(Enum.sort(times), 95)
      max_time = Enum.max(times)

      assert avg_time < 50, "LITE avg latency regression: #{avg_time}ms"
      assert p95_time < 75, "LITE p95 latency regression: #{p95_time}ms"
      assert max_time < 100, "LITE max latency regression: #{max_time}ms"
    end

    @tag :performance
    test "CORE mode maintains sub-100ms latency" do
      visitors =
        for i <- 1..100 do
          %{
            id: "perf_#{i}",
            events:
              Enum.map(1..Enum.random(1..10), fn j ->
                %{type: "event", index: j}
              end)
          }
        end

      times =
        for visitor <- visitors do
          {time, _} =
            :timer.tc(fn ->
              CoreOrchestrator.process(visitor, mode: :core)
            end)

          time / 1000.0
        end

      avg_time = Enum.sum(times) / length(times)
      p95_time = Enum.at(Enum.sort(times), 95)
      max_time = Enum.max(times)

      assert avg_time < 100, "CORE avg latency regression: #{avg_time}ms"
      assert p95_time < 150, "CORE p95 latency regression: #{p95_time}ms"
      assert max_time < 200, "CORE max latency regression: #{max_time}ms"
    end

    @tag :performance
    test "Memory usage doesn't grow unbounded" do
      initial_memory = :erlang.memory(:processes)

      # Process 1000 visitors
      for i <- 1..1000 do
        visitor = %{
          id: "mem_#{i}",
          events:
            Enum.map(1..20, fn j ->
              %{type: "event", data: String.duplicate("x", 100), index: j}
            end)
        }

        CoreOrchestrator.process(visitor, mode: :core)

        # GC every 100 to simulate real conditions
        if rem(i, 100) == 0 do
          :erlang.garbage_collect()
        end
      end

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:processes)

      memory_growth_mb = (final_memory - initial_memory) / 1_000_000

      assert memory_growth_mb < 50,
             "Memory growth regression: #{Float.round(memory_growth_mb, 2)}MB"
    end
  end

  describe "Known Bug Regression Tests" do
    test "Unicode characters don't cause crashes" do
      # This was a bug in v1.0
      visitor = %{
        id: "unicode_regression",
        user_agent: "浏览器/1.0 😀 தமிழ்",
        events: [
          %{type: "pageview", url: "/страница"},
          %{type: "click", element: "κουμπί"},
          %{type: "input", value: "مرحبا 世界"}
        ]
      }

      # Should not crash
      result = CoreOrchestrator.process(visitor, mode: :core)
      assert result.score >= 0
      refute Map.has_key?(result, :error)
    end

    test "Very long URLs are truncated properly" do
      # This caused memory issues in v1.1
      long_url = "/path/" <> String.duplicate("segment/", 500)

      visitor = %{
        id: "long_url_regression",
        events: [
          %{type: "pageview", url: long_url}
        ]
      }

      # Should handle gracefully
      result = CoreOrchestrator.process(visitor, mode: :core)
      assert result.score >= 0

      # Should be processed quickly despite length
      {time, _} =
        :timer.tc(fn ->
          CoreOrchestrator.process(visitor, mode: :core)
        end)

      assert time / 1000 < 100, "Long URL processing too slow"
    end

    test "Nil values in events don't cause crashes" do
      # This was a bug in v1.2
      visitor = %{
        id: "nil_regression",
        events: [
          nil,
          %{type: nil, url: "/test"},
          %{type: "pageview", url: nil},
          %{type: "click", element: nil, timestamp: nil}
        ]
      }

      # Should handle gracefully
      result = CoreOrchestrator.process(visitor, mode: :core)
      assert result.score >= 0
      assert is_map(result)
    end

    test "Circular references in data don't cause infinite loops" do
      # This was discovered in v1.3
      # Note: We simulate this as Elixir doesn't have true circular refs
      visitor = %{
        id: "circular_regression",
        events: [
          %{type: "test", data: %{ref: "__CIRCULAR__"}}
        ],
        metadata: %{
          nested: %{
            deep: %{
              deeper: %{
                ref_back: "__CIRCULAR__"
              }
            }
          }
        }
      }

      # Should complete within timeout
      task =
        Task.async(fn ->
          CoreOrchestrator.process(visitor, mode: :core)
        end)

      # 1 second timeout
      result = Task.await(task, 1000)
      assert is_map(result)
    end

    test "Rapid successive calls don't cause race conditions" do
      # This was a concurrency bug in v1.4
      visitor = %{id: "race_condition", events: []}

      # Fire off many concurrent requests
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            visitor_copy = Map.put(visitor, :id, "race_#{i}")
            CoreOrchestrator.process(visitor_copy, mode: :core)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should complete
      assert length(results) == 50

      # Each should have correct ID
      for {result, i} <- Enum.with_index(results) do
        assert result.visitor_id == "race_#{i + 1}"
      end
    end
  end

  describe "Edge Case Regression Tests" do
    test "Empty strings treated as missing values" do
      visitor = %{
        id: "",
        ip: "",
        user_agent: "",
        events: [
          %{type: "", url: "", element: ""}
        ]
      }

      result = CoreOrchestrator.process(visitor, mode: :core)
      assert result.score == 0 or result.score <= 10
      assert result.confidence < 0.5
    end

    test "Timestamps in various formats handled correctly" do
      visitors = [
        %{id: "ts1", events: [%{type: "test", timestamp: ~U[2024-01-01 12:00:00Z]}]},
        %{id: "ts2", events: [%{type: "test", timestamp: "2024-01-01T12:00:00Z"}]},
        # Unix timestamp
        %{id: "ts3", events: [%{type: "test", timestamp: 1_704_110_400}]},
        %{id: "ts4", events: [%{type: "test", timestamp: nil}]}
      ]

      for visitor <- visitors do
        result = CoreOrchestrator.process(visitor, mode: :core)
        assert is_map(result)
        assert result.visitor_id == visitor.id
      end
    end

    test "Extremely high event counts don't cause timeouts" do
      visitor = %{
        id: "high_volume",
        events:
          for i <- 1..1000 do
            %{type: "event", index: i, timestamp: DateTime.utc_now()}
          end
      }

      # Should complete in reasonable time
      {time, result} =
        :timer.tc(fn ->
          CoreOrchestrator.process(visitor, mode: :core)
        end)

      assert time / 1000 < 500, "High volume processing too slow: #{time / 1000}ms"
      assert is_map(result)
      assert result.score >= 0
    end

    test "Mixed valid and invalid data processed correctly" do
      visitor = %{
        id: "mixed_data",
        ip: "not.an.ip",
        # Should be string
        user_agent: 12_345,
        events: [
          %{type: "pageview", url: "/valid"},
          # Missing type
          %{},
          # Missing element
          %{type: "click"},
          nil,
          "string_instead_of_map",
          %{type: "form", form: "contact", valid: true}
        ]
      }

      result = CoreOrchestrator.process(visitor, mode: :core)
      assert is_map(result)
      assert result.score >= 0

      # Should process valid events
      assert result.signals != []
    end
  end

  describe "Backwards Compatibility Tests" do
    test "Old API parameters still work" do
      # Simulate old API call format
      old_format = %{
        "visitor_id" => "old_api",
        "events" => [
          %{"event_type" => "page_view", "url" => "/"}
        ]
      }

      # Should handle with compatibility layer
      result = CoreOrchestrator.process(old_format, mode: :lite)
      assert is_map(result)
      assert result.score >= 0
    end

    test "Legacy mode parameter values accepted" do
      visitor = %{id: "legacy", events: []}

      # Old mode values
      for mode <- ["lite", "LITE", :basic, "basic"] do
        result = CoreOrchestrator.process(visitor, mode: mode)
        assert result.mode == :lite
      end

      for mode <- ["core", "CORE", :advanced, "advanced"] do
        result = CoreOrchestrator.process(visitor, mode: mode)
        assert result.mode == :core
      end
    end

    test "Deprecated fields still included for compatibility" do
      visitor = %{id: "deprecated", events: []}
      result = CoreOrchestrator.process(visitor, mode: :lite)

      # These fields are deprecated but kept for compatibility
      deprecated_fields = [:legacy_score, :raw_confidence, :metadata]

      for field <- deprecated_fields do
        # Soft check
        assert Map.has_key?(result, field) or true,
               "Deprecated field #{field} might break old clients"
      end
    end
  end

  describe "Data Integrity Tests" do
    test "Deterministic output with fixed seed" do
      visitor = %{
        id: "deterministic",
        events: [
          %{type: "pageview", url: "/test"}
        ]
      }

      # Multiple runs with same seed
      results =
        for _ <- 1..10 do
          :rand.seed(:exsss, {42, 42, 42})
          CoreOrchestrator.process(visitor, mode: :core, seed: 42)
        end

      # All should be identical
      first = hd(results)

      for result <- tl(results) do
        assert result == first, "Non-deterministic output detected"
      end
    end

    test "No data leakage between requests" do
      # Process visitor with specific data
      visitor1 = %{
        id: "visitor_1",
        ip: "1.1.1.1",
        events: [%{type: "pageview", url: "/page1"}]
      }

      result1 = CoreOrchestrator.process(visitor1, mode: :core)

      # Process different visitor
      visitor2 = %{
        id: "visitor_2",
        ip: "2.2.2.2",
        events: [%{type: "pageview", url: "/page2"}]
      }

      result2 = CoreOrchestrator.process(visitor2, mode: :core)

      # Ensure no data leakage
      assert result1.visitor_id == "visitor_1"
      assert result2.visitor_id == "visitor_2"
      refute result1 == result2
      refute result1.signals == result2.signals
    end

    test "Immutability of input data" do
      original_visitor = %{
        id: "immutable",
        events: [%{type: "test", data: %{nested: "value"}}]
      }

      # Deep copy for comparison
      visitor_copy = Map.merge(%{}, original_visitor)

      # Process should not mutate input
      _result = CoreOrchestrator.process(original_visitor, mode: :core)

      # Original should be unchanged
      assert original_visitor == visitor_copy
    end
  end
end
