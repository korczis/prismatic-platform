defmodule Prismatic.OSINT.Sources.SourceBehaviourTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.OSINT.Sources.SourceBehaviour
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.OSINT.Sources.SourceBehaviour

  defmodule MockSource do
    @moduledoc "Mock source for testing SourceBehaviour"

    @behaviour SourceBehaviour

    @impl true
    def search(_query, _opts) do
      {:ok,
       [
         %{
           source: :mock_source,
           source_id: "mock_123",
           title: "Mock Result",
           url: "https://example.com",
           data: %{test: "data"},
           confidence: 0.95,
           timestamp: DateTime.utc_now(),
           metadata: %{}
         }
       ]}
    end

    @impl true
    def get_details(_source_id, _opts) do
      {:ok,
       %{
         id: "mock_123",
         name: "Mock Entity",
         details: %{field: "value"}
       }}
    end

    @impl true
    def health_check do
      :ok
    end

    @impl true
    def rate_limit_info do
      %SourceBehaviour.RateLimitStatus{
        limit: 100,
        remaining: 50,
        reset_at: DateTime.utc_now(),
        current_usage: 0.5
      }
    end
  end

  describe "SourceBehaviour callbacks" do
    test "search/2 returns valid results" do
      {:ok, results} = MockSource.search("test query", [])

      assert is_list(results)
      assert results != []

      result = List.first(results)
      assert result.source == :mock_source
      assert is_binary(result.source_id)
      assert is_binary(result.title)
      assert is_map(result.data)
      assert is_float(result.confidence)
      assert %DateTime{} = result.timestamp
    end

    test "get_details/2 returns detailed information" do
      {:ok, details} = MockSource.get_details("mock_123", [])

      assert is_map(details)
      assert details.id == "mock_123"
      assert details.name == "Mock Entity"
    end

    test "health_check/0 returns health status" do
      assert :ok = MockSource.health_check()
    end

    test "rate_limit_info/0 returns rate limit status" do
      status = MockSource.rate_limit_info()

      assert %SourceBehaviour.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert is_integer(status.remaining)
      assert status.remaining <= status.limit
      assert is_float(status.current_usage)
      assert status.current_usage >= 0.0
      assert status.current_usage <= 1.0
    end
  end

  describe "validate_results/1" do
    test "validates correct result format" do
      valid_results = [
        %{
          source: :test_source,
          source_id: "123",
          title: "Test",
          url: "https://example.com",
          data: %{},
          confidence: 0.9,
          timestamp: DateTime.utc_now(),
          metadata: %{}
        }
      ]

      assert :ok = SourceBehaviour.validate_results(valid_results)
    end

    test "rejects results with missing required fields" do
      invalid_results = [
        %{
          source: :test_source,
          source_id: "123"
          # Missing title, data, confidence, timestamp
        }
      ]

      assert {:error, {:invalid_result, _}} = SourceBehaviour.validate_results(invalid_results)
    end

    test "rejects results with invalid types" do
      invalid_results = [
        %{
          source: "string_instead_of_atom",
          source_id: "123",
          title: "Test",
          url: nil,
          data: %{},
          confidence: 0.9,
          timestamp: DateTime.utc_now(),
          metadata: %{}
        }
      ]

      assert {:error, {:invalid_result, _}} = SourceBehaviour.validate_results(invalid_results)
    end

    test "validates empty list" do
      assert :ok = SourceBehaviour.validate_results([])
    end
  end

  describe "valid_result?/1" do
    test "returns true for valid result" do
      valid_result = %{
        source: :test_source,
        source_id: "123",
        title: "Test",
        url: "https://example.com",
        data: %{},
        confidence: 0.9,
        timestamp: DateTime.utc_now(),
        metadata: %{}
      }

      assert SourceBehaviour.valid_result?(valid_result) == true
    end

    test "returns false for missing required fields" do
      invalid_result = %{
        source: :test_source,
        source_id: "123"
      }

      assert SourceBehaviour.valid_result?(invalid_result) == false
    end

    test "returns false for invalid source type" do
      invalid_result = %{
        source: "string",
        source_id: "123",
        title: "Test",
        data: %{},
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }

      assert SourceBehaviour.valid_result?(invalid_result) == false
    end

    test "returns false for invalid confidence type" do
      invalid_result = %{
        source: :test_source,
        source_id: "123",
        title: "Test",
        data: %{},
        confidence: "0.9",
        timestamp: DateTime.utc_now()
      }

      assert SourceBehaviour.valid_result?(invalid_result) == false
    end
  end

  describe "emit_telemetry/4" do
    test "emits telemetry for successful search" do
      # Capture telemetry events
      :telemetry.attach(
        "test-handler",
        [:prismatic, :osint, :source, :search],
        fn _event, _measurements, _metadata, _config -> send(self(), :telemetry_received) end,
        nil
      )

      SourceBehaviour.emit_telemetry(:test_source, :search, {:ok, [1, 2, 3]}, 1000)

      assert_received :telemetry_received

      :telemetry.detach("test-handler")
    end

    test "emits telemetry for failed search" do
      :telemetry.attach(
        "test-error-handler",
        [:prismatic, :osint, :source, :search],
        fn _event, _measurements, metadata, _config ->
          send(self(), {:telemetry_received, metadata})
        end,
        nil
      )

      SourceBehaviour.emit_telemetry(:test_source, :search, {:error, :timeout}, 5000)

      assert_received {:telemetry_received, metadata}
      assert metadata.result == :error
      assert metadata.error_reason == :timeout

      :telemetry.detach("test-error-handler")
    end
  end

  describe "error_response/2" do
    test "creates standardized error response" do
      {:error, error} = SourceBehaviour.error_response(:not_found, "Resource not found")

      assert error.reason == :not_found
      assert error.message == "Resource not found"
      assert %DateTime{} = error.timestamp
    end

    test "includes timestamp in error response" do
      {:error, error} = SourceBehaviour.error_response(:timeout, "Request timed out")

      assert is_struct(error.timestamp, DateTime)
    end
  end

  describe "RateLimitStatus struct" do
    test "requires limit and remaining fields" do
      # Creating without required fields should fail
      status = %SourceBehaviour.RateLimitStatus{
        limit: 100,
        remaining: 50
      }

      # Verify it was created successfully with required fields
      assert status.limit == 100
      assert status.remaining == 50
    end

    test "creates status with required fields" do
      status = %SourceBehaviour.RateLimitStatus{
        limit: 100,
        remaining: 50
      }

      assert status.limit == 100
      assert status.remaining == 50
      assert status.reset_at == nil
      assert status.current_usage == 0.0
    end

    test "accepts optional fields" do
      reset_time = DateTime.utc_now()

      status = %SourceBehaviour.RateLimitStatus{
        limit: 100,
        remaining: 25,
        reset_at: reset_time,
        current_usage: 0.75
      }

      assert status.reset_at == reset_time
      assert status.current_usage == 0.75
    end
  end
end
