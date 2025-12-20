defmodule PrismaticOsintCore.Behaviours.SourceTest do
  use ExUnit.Case, async: true

  # Doctests disabled - @moduledoc examples demonstrate implementation patterns
  # using shorthand module names for readability. These are documentation examples,
  # not executable doctests. Behaviour callbacks are tested via implementations.
  # doctest PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Behaviours.Source

  describe "behaviour definition" do
    test "defines required callbacks" do
      callbacks = PrismaticOsintCore.Behaviours.Source.behaviour_info(:callbacks)
      assert {:search, 2} in callbacks
      assert {:get_details, 2} in callbacks
      assert {:health_check, 0} in callbacks
      assert {:rate_limit_info, 0} in callbacks
    end
  end

  describe "RateLimitStatus struct" do
    test "creates valid struct with required fields" do
      status = %Source.RateLimitStatus{
        limit: 100,
        remaining: 45
      }

      assert status.limit == 100
      assert status.remaining == 45
      assert status.current_usage == 0.0
      assert status.reset_at == nil
    end

    test "creates struct with all fields" do
      reset_at = DateTime.utc_now()

      status = %Source.RateLimitStatus{
        limit: 100,
        remaining: 45,
        reset_at: reset_at,
        current_usage: 0.55
      }

      assert status.limit == 100
      assert status.remaining == 45
      assert status.reset_at == reset_at
      assert status.current_usage == 0.55
    end
  end

  describe "valid_result?/1" do
    test "returns true for valid search result" do
      result = %{
        source: :test_source,
        source_id: "item_123",
        title: "Test Result",
        url: "https://example.com",
        data: %{key: "value"},
        confidence: 0.95,
        timestamp: DateTime.utc_now(),
        metadata: %{extra: "info"}
      }

      assert Source.valid_result?(result)
    end

    test "returns true for valid result without optional url" do
      result = %{
        source: :test_source,
        source_id: "item_123",
        title: "Test Result",
        data: %{},
        confidence: 0.5,
        timestamp: DateTime.utc_now()
      }

      assert Source.valid_result?(result)
    end

    test "returns false when source is not an atom" do
      result = %{
        source: "string_source",
        source_id: "123",
        title: "Test",
        data: %{},
        confidence: 0.5,
        timestamp: DateTime.utc_now()
      }

      refute Source.valid_result?(result)
    end

    test "returns false when source_id is not a string" do
      result = %{
        source: :test,
        source_id: 123,
        title: "Test",
        data: %{},
        confidence: 0.5,
        timestamp: DateTime.utc_now()
      }

      refute Source.valid_result?(result)
    end

    test "returns false when confidence is not a float" do
      result = %{
        source: :test,
        source_id: "123",
        title: "Test",
        data: %{},
        confidence: 1,
        timestamp: DateTime.utc_now()
      }

      refute Source.valid_result?(result)
    end

    test "returns false for missing required fields" do
      result = %{
        source: :test,
        title: "Test"
      }

      refute Source.valid_result?(result)
    end
  end

  describe "validate_results/1" do
    test "returns :ok for valid results list" do
      results = [
        %{
          source: :test,
          source_id: "1",
          title: "Result 1",
          data: %{},
          confidence: 0.8,
          timestamp: DateTime.utc_now()
        },
        %{
          source: :test,
          source_id: "2",
          title: "Result 2",
          data: %{},
          confidence: 0.9,
          timestamp: DateTime.utc_now()
        }
      ]

      assert :ok = Source.validate_results(results)
    end

    test "returns :ok for empty list" do
      assert :ok = Source.validate_results([])
    end

    test "returns error for invalid result" do
      invalid = %{source: "invalid"}

      result = Source.validate_results([invalid])
      assert {:error, {:invalid_result, ^invalid}} = result
    end
  end

  describe "emit_telemetry/4" do
    test "emits telemetry for search operation with results" do
      test_pid = self()

      :telemetry.attach(
        "test-source-search",
        [:prismatic, :osint, :source, :search],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      results = [%{id: 1}, %{id: 2}, %{id: 3}]
      Source.emit_telemetry(:my_source, :search, {:ok, results}, 500)

      assert_receive {:telemetry_event, [:prismatic, :osint, :source, :search], measurements,
                      metadata}

      assert measurements.duration == 500
      assert metadata.source == :my_source
      assert metadata.result == :success
      assert metadata.result_count == 3

      :telemetry.detach("test-source-search")
    end

    test "emits telemetry for error" do
      test_pid = self()

      :telemetry.attach(
        "test-source-error",
        [:prismatic, :osint, :source, :get_details],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Source.emit_telemetry(:my_source, :get_details, {:error, :not_found}, 100)

      assert_receive {:telemetry_event, [:prismatic, :osint, :source, :get_details], measurements,
                      metadata}

      assert measurements.duration == 100
      assert metadata.source == :my_source
      assert metadata.result == :error
      assert metadata.error_reason == :not_found

      :telemetry.detach("test-source-error")
    end
  end

  describe "error_response/2" do
    test "creates structured error response" do
      {:error, response} = Source.error_response(:rate_limited, "Too many requests")

      assert response.reason == :rate_limited
      assert response.message == "Too many requests"
      assert %DateTime{} = response.timestamp
    end
  end
end
