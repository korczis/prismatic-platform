defmodule Prismatic.Database.ConnectionPoolOptimizerTest do
  use ExUnit.Case, async: true
  alias Prismatic.Database.ConnectionPoolOptimizer

  doctest ConnectionPoolOptimizer

  describe "calculate_pool_size/1" do
    test "returns appropriate size for development" do
      assert ConnectionPoolOptimizer.calculate_pool_size(:dev) == 10
    end

    test "returns appropriate size for test" do
      assert ConnectionPoolOptimizer.calculate_pool_size(:test) == 5
    end

    test "returns appropriate size for staging" do
      assert ConnectionPoolOptimizer.calculate_pool_size(:staging) == 20
    end

    test "returns CPU-based size for production" do
      pool_size = ConnectionPoolOptimizer.calculate_pool_size(:prod)
      expected_min = System.schedulers_online() * 2 + 10
      assert pool_size == expected_min
      # Minimum for typical systems
      assert pool_size >= 12
    end
  end

  describe "calculate_queue_target/1" do
    test "returns lenient target for dev/test" do
      assert ConnectionPoolOptimizer.calculate_queue_target(:dev) == 500
      assert ConnectionPoolOptimizer.calculate_queue_target(:test) == 500
    end

    test "returns moderate target for staging" do
      assert ConnectionPoolOptimizer.calculate_queue_target(:staging) == 200
    end

    test "returns strict target for production" do
      assert ConnectionPoolOptimizer.calculate_queue_target(:prod) == 50
    end
  end

  describe "calculate_queue_interval/1" do
    test "returns appropriate intervals per environment" do
      assert ConnectionPoolOptimizer.calculate_queue_interval(:dev) == 5000
      assert ConnectionPoolOptimizer.calculate_queue_interval(:test) == 5000
      assert ConnectionPoolOptimizer.calculate_queue_interval(:staging) == 2000
      assert ConnectionPoolOptimizer.calculate_queue_interval(:prod) == 1000
    end
  end

  describe "calculate_timeout/1" do
    test "returns appropriate timeouts per environment" do
      assert ConnectionPoolOptimizer.calculate_timeout(:dev) == 30_000
      assert ConnectionPoolOptimizer.calculate_timeout(:test) == 30_000
      assert ConnectionPoolOptimizer.calculate_timeout(:staging) == 20_000
      assert ConnectionPoolOptimizer.calculate_timeout(:prod) == 15_000
    end
  end

  describe "connection_parameters/1" do
    test "returns correct application name per environment" do
      params_dev = ConnectionPoolOptimizer.connection_parameters(:dev)
      assert params_dev[:application_name] == "prismatic_dev"

      params_test = ConnectionPoolOptimizer.connection_parameters(:test)
      assert params_test[:application_name] == "prismatic_test"

      params_staging = ConnectionPoolOptimizer.connection_parameters(:staging)
      assert params_staging[:application_name] == "prismatic_staging"

      params_prod = ConnectionPoolOptimizer.connection_parameters(:prod)
      assert params_prod[:application_name] == "prismatic_prod"
    end

    test "includes TCP keepalive configuration" do
      params = ConnectionPoolOptimizer.connection_parameters(:prod)

      assert params[:tcp_keepalives_idle] == "600"
      assert params[:tcp_keepalives_interval] == "30"
      assert params[:tcp_keepalives_count] == "3"
    end
  end

  describe "GenServer lifecycle" do
    setup do
      {:ok, pid} = ConnectionPoolOptimizer.start_link(check_interval: 100)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      {:ok, optimizer: pid}
    end

    test "starts successfully with default options", %{optimizer: pid} do
      assert Process.alive?(pid)
    end

    test "returns pool metrics", %{optimizer: _pid} do
      metrics = ConnectionPoolOptimizer.pool_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :pool_size)
      assert Map.has_key?(metrics, :active_connections)
      assert Map.has_key?(metrics, :available_connections)
      assert Map.has_key?(metrics, :queue_length)
    end

    test "reports health status", %{optimizer: _pid} do
      status = ConnectionPoolOptimizer.health_status()
      assert status in [:healthy, :degraded, :critical, :unknown]
    end
  end

  describe "adjust_pool_size/1" do
    setup do
      {:ok, pid} = ConnectionPoolOptimizer.start_link(enable_auto_scaling: true)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      {:ok, optimizer: pid}
    end

    test "adjusts pool size when auto-scaling enabled", %{optimizer: _pid} do
      assert :ok == ConnectionPoolOptimizer.adjust_pool_size(15)
      metrics = ConnectionPoolOptimizer.pool_metrics()
      assert metrics.pool_size == 15
    end

    test "rejects invalid pool sizes", %{optimizer: _pid} do
      # Pool size must be positive
      catch_error(ConnectionPoolOptimizer.adjust_pool_size(0))
      catch_error(ConnectionPoolOptimizer.adjust_pool_size(-5))
    end
  end

  describe "telemetry integration" do
    setup do
      {:ok, pid} = ConnectionPoolOptimizer.start_link(check_interval: 50)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      {:ok, optimizer: pid}
    end

    test "emits pool metrics telemetry", %{optimizer: _pid} do
      test_pid = self()

      :telemetry.attach(
        "test-pool-metrics",
        [:prismatic, :database, :pool, :metrics],
        fn _event_name, measurements, _metadata, _config ->
          send(test_pid, {:pool_metrics, measurements})
        end,
        nil
      )

      # Wait for health check to trigger
      assert_receive {:pool_metrics, measurements}, 200

      assert is_integer(measurements.pool_size)
      assert is_integer(measurements.active_connections)
      assert is_integer(measurements.available_connections)

      :telemetry.detach("test-pool-metrics")
    end
  end
end
