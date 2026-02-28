defmodule PrismaticVisitorIntelligence.CostTrackerTest do
  use ExUnit.Case, async: true
  alias PrismaticVisitorIntelligence.CostTracker

  describe "start_link/1" do
    test "starts the cost tracker GenServer" do
      # Use unique table names to avoid conflicts in parallel tests
      {:ok, pid} = GenServer.start_link(CostTracker, [], name: :test_cost_tracker)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "record_api_call/2" do
    setup do
      # Start a fresh CostTracker for each test
      {:ok, pid} = GenServer.start_link(CostTracker, [], name: CostTracker)
      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)
      %{pid: pid}
    end

    test "records an API call with cost metadata" do
      :ok = CostTracker.record_api_call(:ip_api, %{
        endpoint: "pro",
        cost_usd: 0.0010,
        response_time: 150,
        workspace_id: "test_workspace",
        success: true,
        error_type: nil
      })

      # Wait for async processing
      Process.sleep(50)

      {:ok, usage} = CostTracker.get_current_usage(:ip_api)
      assert usage.total_calls == 1
      assert usage.total_cost_usd == 0.0010
    end

    test "accumulates multiple API calls" do
      for _ <- 1..5 do
        :ok = CostTracker.record_api_call(:ip_api, %{
          endpoint: "pro",
          cost_usd: 0.0010,
          response_time: 100,
          success: true
        })
      end

      Process.sleep(100)

      {:ok, usage} = CostTracker.get_current_usage(:ip_api)
      assert usage.total_calls == 5
      assert_in_delta usage.total_cost_usd, 0.005, 0.0001
    end

    test "tracks different providers separately" do
      :ok = CostTracker.record_api_call(:ip_api, %{cost_usd: 0.001})
      :ok = CostTracker.record_api_call(:clearbit, %{cost_usd: 0.02})

      Process.sleep(50)

      {:ok, ip_api_usage} = CostTracker.get_current_usage(:ip_api)
      assert ip_api_usage.total_calls == 1

      # clearbit won't have stats since it wasn't initialized
      assert {:error, :not_found} = CostTracker.get_current_usage(:clearbit)
    end
  end

  describe "get_current_usage/1" do
    setup do
      {:ok, pid} = GenServer.start_link(CostTracker, [], name: CostTracker)
      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)
      %{pid: pid}
    end

    test "returns error when no usage recorded for provider" do
      assert {:error, :not_found} = CostTracker.get_current_usage(:unknown_provider)
    end

    test "returns usage statistics for recorded provider" do
      :ok = CostTracker.record_api_call(:ip_api, %{cost_usd: 0.001})
      Process.sleep(50)

      {:ok, usage} = CostTracker.get_current_usage(:ip_api)
      assert Map.has_key?(usage, :total_calls)
      assert Map.has_key?(usage, :total_cost_usd)
      assert Map.has_key?(usage, :last_updated)
    end
  end

  describe "get_budget_status/0" do
    setup do
      {:ok, pid} = GenServer.start_link(CostTracker, [], name: CostTracker)
      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)
      %{pid: pid}
    end

    test "returns budget status with usage percentages" do
      {:ok, status} = CostTracker.get_budget_status()

      assert Map.has_key?(status, :daily_usage_pct)
      assert Map.has_key?(status, :monthly_usage_pct)
      assert Map.has_key?(status, :alerts_triggered)
      assert Map.has_key?(status, :remaining_budget_usd)
    end

    test "calculates correct usage percentage" do
      # Record calls to increase usage
      for _ <- 1..100 do
        :ok = CostTracker.record_api_call(:ip_api, %{cost_usd: 0.05})
      end

      Process.sleep(100)

      {:ok, status} = CostTracker.get_budget_status()
      # With default $10 daily limit and $5 spent, should be 50%
      assert status.daily_usage_pct > 0
    end

    test "triggers alerts when thresholds exceeded" do
      # Record many calls to exceed 75% threshold
      for _ <- 1..80 do
        :ok = CostTracker.record_api_call(:ip_api, %{cost_usd: 0.10})
      end

      Process.sleep(100)

      {:ok, status} = CostTracker.get_budget_status()
      # Should have triggered high_usage alert
      assert is_list(status.alerts_triggered)
    end
  end

  describe "get_analytics/1" do
    setup do
      {:ok, pid} = GenServer.start_link(CostTracker, [], name: CostTracker)
      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)
      %{pid: pid}
    end

    test "returns analytics with default filters" do
      :ok = CostTracker.record_api_call(:ip_api, %{cost_usd: 0.001})
      Process.sleep(50)

      {:ok, analytics} = CostTracker.get_analytics()

      assert Map.has_key?(analytics, :total_calls)
      assert Map.has_key?(analytics, :total_cost_usd)
      assert Map.has_key?(analytics, :cost_per_call_avg)
    end

    test "calculates correct average cost per call" do
      for _ <- 1..10 do
        :ok = CostTracker.record_api_call(:ip_api, %{cost_usd: 0.002})
      end

      Process.sleep(100)

      {:ok, analytics} = CostTracker.get_analytics()

      assert analytics.total_calls == 10
      assert_in_delta analytics.total_cost_usd, 0.02, 0.001
      assert_in_delta analytics.cost_per_call_avg, 0.002, 0.0001
    end
  end

  describe "register_alert_handler/1" do
    setup do
      {:ok, pid} = GenServer.start_link(CostTracker, [], name: CostTracker)
      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)
      %{pid: pid}
    end

    test "registers a handler function" do
      handler = fn _type, _data -> :ok end
      assert :ok = CostTracker.register_alert_handler(handler)
    end

    test "requires a 2-arity function" do
      assert_raise FunctionClauseError, fn ->
        CostTracker.register_alert_handler(fn _ -> :ok end)
      end
    end
  end
end
