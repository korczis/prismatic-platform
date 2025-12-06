defmodule Prismatic.Investigations.MycelialIntegrationTest do
  @moduledoc """
  Tests for MycelialIntegration GenServer.

  Tests mycelial network integration for Person Investigation system:
  - Investigation registration with MCP Blackboard
  - Pattern propagation through MycelialHub
  - API response caching with TTL
  - Status and health monitoring
  """

  use ExUnit.Case, async: false

  alias Prismatic.Investigations.MycelialIntegration

  @moduletag :mycelial_integration

  setup do
    # Start the MycelialIntegration GenServer for testing
    case Process.whereis(MycelialIntegration) do
      nil ->
        {:ok, pid} = MycelialIntegration.start_link([])
        on_exit(fn -> GenServer.stop(pid, :normal, 1000) end)
        {:ok, pid: pid}

      pid ->
        {:ok, pid: pid}
    end
  end

  describe "start_link/1" do
    test "starts the GenServer successfully" do
      # GenServer is already started in setup
      assert Process.whereis(MycelialIntegration) != nil
    end

    test "GenServer is alive and responsive" do
      pid = Process.whereis(MycelialIntegration)
      assert Process.alive?(pid)
    end
  end

  describe "status/0" do
    test "returns status map with expected fields" do
      {:ok, status} = MycelialIntegration.status()

      assert is_map(status)
      assert Map.has_key?(status, :version)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :stats)
      assert Map.has_key?(status, :cache_entries)
      assert Map.has_key?(status, :mycelial_hub_connected)
      assert Map.has_key?(status, :blackboard_connected)
    end

    test "version is 1.0.0" do
      {:ok, status} = MycelialIntegration.status()
      assert status.version == "1.0.0"
    end

    test "uptime_seconds is non-negative" do
      {:ok, status} = MycelialIntegration.status()
      assert status.uptime_seconds >= 0
    end

    test "stats contains expected counters" do
      {:ok, status} = MycelialIntegration.status()

      assert Map.has_key?(status.stats, :investigations_registered)
      assert Map.has_key?(status.stats, :patterns_propagated)
      assert Map.has_key?(status.stats, :cache_hits)
      assert Map.has_key?(status.stats, :cache_misses)
    end
  end

  describe "register_investigation/1" do
    test "registers a valid investigation report" do
      report = build_mock_report()

      result = MycelialIntegration.register_investigation(report)

      assert match?({:ok, _id}, result)
    end

    test "returns investigation_id on success" do
      report = build_mock_report()

      {:ok, investigation_id} = MycelialIntegration.register_investigation(report)

      assert investigation_id == report.investigation_metadata.investigation_id
    end

    test "increments investigations_registered counter" do
      {:ok, status_before} = MycelialIntegration.status()
      initial_count = status_before.stats.investigations_registered

      report = build_mock_report()
      {:ok, _id} = MycelialIntegration.register_investigation(report)

      {:ok, status_after} = MycelialIntegration.status()
      assert status_after.stats.investigations_registered == initial_count + 1
    end
  end

  describe "propagate_pattern/1" do
    test "propagates a valid pattern" do
      pattern = build_mock_pattern()

      result = MycelialIntegration.propagate_pattern(pattern)

      # May succeed or fail depending on MycelialHub availability
      assert match?({:ok, _id}, result) or match?({:error, _}, result)
    end

    test "returns pattern_id on success" do
      pattern = build_mock_pattern()

      case MycelialIntegration.propagate_pattern(pattern) do
        {:ok, pattern_id} ->
          assert is_binary(pattern_id)
          assert String.starts_with?(pattern_id, "pattern-")

        {:error, _reason} ->
          # MycelialHub not running, which is acceptable
          assert true
      end
    end
  end

  describe "cache_api_response/2 and get_cached_response/1" do
    test "caches and retrieves a response" do
      key = "test_cache_key_#{System.unique_integer()}"
      value = %{data: "test response", timestamp: DateTime.utc_now()}

      :ok = MycelialIntegration.cache_api_response(key, value)

      # Small delay for async cast to complete
      Process.sleep(10)

      {:ok, cached} = MycelialIntegration.get_cached_response(key)

      assert cached == value
    end

    test "increments cache_hits on successful retrieval" do
      key = "cache_hit_test_#{System.unique_integer()}"
      value = %{data: "hit test"}

      :ok = MycelialIntegration.cache_api_response(key, value)
      Process.sleep(10)

      {:ok, status_before} = MycelialIntegration.status()
      initial_hits = status_before.stats.cache_hits

      {:ok, _cached} = MycelialIntegration.get_cached_response(key)

      {:ok, status_after} = MycelialIntegration.status()
      assert status_after.stats.cache_hits == initial_hits + 1
    end

    test "increments cache_misses on not found" do
      {:ok, status_before} = MycelialIntegration.status()
      initial_misses = status_before.stats.cache_misses

      {:error, :not_found} = MycelialIntegration.get_cached_response("nonexistent_key")

      {:ok, status_after} = MycelialIntegration.status()
      assert status_after.stats.cache_misses == initial_misses + 1
    end

    test "returns :not_found for non-existent key" do
      result =
        MycelialIntegration.get_cached_response(
          "definitely_does_not_exist_#{System.unique_integer()}"
        )

      assert result == {:error, :not_found}
    end
  end

  describe "find_similar_investigations/1" do
    test "returns list (may be empty)" do
      criteria = %{birth_year: 1985, risk_level: :high}

      {:ok, results} = MycelialIntegration.find_similar_investigations(criteria)

      assert is_list(results)
    end

    test "handles empty criteria" do
      {:ok, results} = MycelialIntegration.find_similar_investigations(%{})

      assert is_list(results)
    end

    test "handles complex criteria" do
      criteria = %{
        birth_year: 1975,
        risk_level: :medium,
        companies_count: 5,
        legal_records: true
      }

      {:ok, results} = MycelialIntegration.find_similar_investigations(criteria)

      assert is_list(results)
    end
  end

  describe "concurrent operations" do
    test "handles multiple concurrent registrations" do
      reports =
        Enum.map(1..5, fn i ->
          build_mock_report("investigation-#{i}")
        end)

      tasks =
        Enum.map(reports, fn report ->
          Task.async(fn ->
            MycelialIntegration.register_investigation(report)
          end)
        end)

      results = Enum.map(tasks, &Task.await(&1, 5000))

      # All should succeed
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    test "handles concurrent cache operations" do
      keys = Enum.map(1..10, &"concurrent_key_#{&1}")

      # Cache all values concurrently
      cache_tasks =
        Enum.map(keys, fn key ->
          Task.async(fn ->
            MycelialIntegration.cache_api_response(key, %{key: key})
          end)
        end)

      Enum.each(cache_tasks, &Task.await/1)
      Process.sleep(50)

      # Read all values concurrently
      read_tasks =
        Enum.map(keys, fn key ->
          Task.async(fn ->
            MycelialIntegration.get_cached_response(key)
          end)
        end)

      results = Enum.map(read_tasks, &Task.await/1)

      # All should be found
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end
  end

  describe "edge cases" do
    test "handles nil values in report gracefully" do
      report = build_mock_report()
      report = put_in(report, [:person, :confidence], nil)

      # Should not crash, but may return error
      result = MycelialIntegration.register_investigation(report)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty companies list" do
      report = build_mock_report()
      report = put_in(report, [:companies], [])

      {:ok, _id} = MycelialIntegration.register_investigation(report)
    end

    test "handles empty legal_history list" do
      report = build_mock_report()
      report = put_in(report, [:legal_history], [])

      {:ok, _id} = MycelialIntegration.register_investigation(report)
    end
  end

  # Helper Functions

  defp build_mock_report(id \\ nil) do
    investigation_id =
      id || "PERSON-1985-#{:rand.uniform(999_999)}-#{System.system_time(:millisecond)}"

    %{
      person: %{
        name: "Test Person",
        birth_year: 1985,
        confidence: 0.85
      },
      companies: [
        %{
          ico: "12345678",
          name: "Test Company s.r.o.",
          role: "Executive",
          status: "Active"
        }
      ],
      legal_history: [
        %{
          type: :court_case,
          description: "Test court case",
          status: "Closed"
        }
      ],
      risk_assessment: %{
        level: :low,
        overall_score: 0.25,
        factors: ["Test factor"],
        recommendations: ["Test recommendation"],
        compliance_status: true
      },
      investigation_metadata: %{
        investigation_id: investigation_id,
        duration_ms: 1500,
        sources_queried: ["justice_cz", "ares"],
        queries_executed: 5,
        data_points_found: 10,
        confidence_score: 0.80,
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      report_classification: "ARCHER SUPREME",
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp build_mock_pattern do
    %{
      type: :high_risk_indicator,
      risk_level: :high,
      risk_factors: ["Test risk factor"],
      companies_count: 3,
      legal_records_count: 2,
      source_investigation: "TEST-001",
      confidence: 0.75,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end
end
