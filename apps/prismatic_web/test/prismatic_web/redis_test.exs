defmodule PrismaticWeb.RedisTest do
  use ExUnit.Case

  alias PrismaticWeb.Redis

  # Tag tests that require actual Redis connection
  @moduletag :redis

  describe "Redis connection and basic operations" do
    test "health_status/0 returns connection status" do
      # Should return :healthy, :degraded, or :unavailable depending on Redis availability
      status = Redis.health_status()
      assert status in [:healthy, :degraded, :unavailable]
    end

    test "status/0 returns detailed status map" do
      status_map = Redis.status()

      assert is_map(status_map)
      assert Map.has_key?(status_map, :status)
      assert Map.has_key?(status_map, :connected)
      assert Map.has_key?(status_map, :pool_size)
      assert Map.has_key?(status_map, :configured)

      assert status_map.status in [:healthy, :degraded, :unavailable]
      assert is_boolean(status_map.connected)
      assert is_integer(status_map.pool_size)
      assert is_boolean(status_map.configured)
    end
  end

  describe "Redis commands (when Redis is available)" do
    setup do
      # Check if Redis is available
      case Redis.health_status() do
        :healthy ->
          # Clean up test keys before each test
          {:ok, _} = Redis.command(["DEL", "test:key"])
          {:ok, _} = Redis.command(["DEL", "test:key1"])
          {:ok, _} = Redis.command(["DEL", "test:key2"])
          :ok

        _ ->
          {:skip, "Redis not available for integration tests"}
      end
    end

    test "SET and GET operations" do
      # SET command
      assert {:ok, "OK"} = Redis.command(["SET", "test:key", "test_value"])

      # GET command
      assert {:ok, "test_value"} = Redis.command(["GET", "test:key"])

      # Cleanup
      Redis.command(["DEL", "test:key"])
    end

    test "DEL operation" do
      # Setup: create a key
      {:ok, "OK"} = Redis.command(["SET", "test:key", "value"])

      # DELETE command
      assert {:ok, 1} = Redis.command(["DEL", "test:key"])

      # Verify deletion
      assert {:ok, nil} = Redis.command(["GET", "test:key"])
    end

    test "EXISTS operation" do
      # Non-existent key
      assert {:ok, 0} = Redis.command(["EXISTS", "test:nonexistent"])

      # Create key
      {:ok, "OK"} = Redis.command(["SET", "test:key", "value"])

      # Existing key
      assert {:ok, 1} = Redis.command(["EXISTS", "test:key"])

      # Cleanup
      Redis.command(["DEL", "test:key"])
    end

    test "INCR and DECR operations" do
      # INCR
      assert {:ok, 1} = Redis.command(["INCR", "test:counter"])
      assert {:ok, 2} = Redis.command(["INCR", "test:counter"])
      assert {:ok, 3} = Redis.command(["INCR", "test:counter"])

      # DECR
      assert {:ok, 2} = Redis.command(["DECR", "test:counter"])
      assert {:ok, 1} = Redis.command(["DECR", "test:counter"])

      # Cleanup
      Redis.command(["DEL", "test:counter"])
    end

    test "EXPIRE and TTL operations" do
      # Create key with expiration
      {:ok, "OK"} = Redis.command(["SET", "test:expiring", "value"])
      {:ok, 1} = Redis.command(["EXPIRE", "test:expiring", "10"])

      # Check TTL (should be ~10 seconds)
      {:ok, ttl} = Redis.command(["TTL", "test:expiring"])
      assert ttl > 0 and ttl <= 10

      # Cleanup
      Redis.command(["DEL", "test:expiring"])
    end

    test "command!/1 raises on error" do
      # Mock an error by using invalid command
      assert_raise RuntimeError, ~r/Redis command failed/, fn ->
        Redis.command!([])
      end
    end

    test "pipeline/1 executes multiple commands in one round-trip" do
      commands = [
        ["SET", "test:key1", "value1"],
        ["SET", "test:key2", "value2"],
        ["GET", "test:key1"],
        ["GET", "test:key2"]
      ]

      assert {:ok, results} = Redis.pipeline(commands)
      assert length(results) == 4
      assert Enum.at(results, 0) == "OK"
      assert Enum.at(results, 1) == "OK"
      assert Enum.at(results, 2) == "value1"
      assert Enum.at(results, 3) == "value2"

      # Cleanup
      Redis.command(["DEL", "test:key1"])
      Redis.command(["DEL", "test:key2"])
    end
  end

  describe "Redis graceful degradation (when Redis unavailable)" do
    test "returns appropriate errors when Redis is not configured" do
      # If Redis is not available, commands should return error tuples
      case Redis.health_status() do
        :unavailable ->
          assert {:error, _reason} = Redis.command(["GET", "test:key"])
          assert {:error, _reason} = Redis.pipeline([["GET", "test:key"]])

        _ ->
          # Redis is available, skip this test
          :ok
      end
    end

    test "status/0 works even when Redis is unavailable" do
      # status/0 should always return a map, even when Redis is down
      status = Redis.status()
      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :connected)
    end
  end

  describe "Redis telemetry (when Redis available)" do
    test "emits telemetry events for commands" do
      case Redis.health_status() do
        :healthy ->
          # Attach test telemetry handler
          test_pid = self()

          :telemetry.attach(
            "test-redis-command",
            [:prismatic_web, :redis, :command],
            fn event_name, measurements, metadata, _config ->
              send(test_pid, {:telemetry, event_name, measurements, metadata})
            end,
            nil
          )

          # Execute command
          Redis.command(["SET", "test:telemetry", "value"])

          # Verify telemetry event was emitted
          assert_receive {:telemetry, [:prismatic_web, :redis, :command], measurements, metadata}
          assert is_integer(measurements.duration)
          assert metadata.command == "SET"
          assert metadata.result == :ok

          # Cleanup
          :telemetry.detach("test-redis-command")
          Redis.command(["DEL", "test:telemetry"])

        _ ->
          {:skip, "Redis not available"}
      end
    end

    test "emits telemetry events for pipelines" do
      case Redis.health_status() do
        :healthy ->
          # Attach test telemetry handler
          test_pid = self()

          :telemetry.attach(
            "test-redis-pipeline",
            [:prismatic_web, :redis, :pipeline],
            fn event_name, measurements, metadata, _config ->
              send(test_pid, {:telemetry, event_name, measurements, metadata})
            end,
            nil
          )

          # Execute pipeline
          Redis.pipeline([["SET", "test:pipe1", "val1"], ["SET", "test:pipe2", "val2"]])

          # Verify telemetry event
          assert_receive {:telemetry, [:prismatic_web, :redis, :pipeline], measurements, metadata}
          assert is_integer(measurements.duration)
          assert measurements.command_count == 2
          assert metadata.result == :ok

          # Cleanup
          :telemetry.detach("test-redis-pipeline")
          Redis.command(["DEL", "test:pipe1"])
          Redis.command(["DEL", "test:pipe2"])

        _ ->
          {:skip, "Redis not available"}
      end
    end
  end

  describe "Redis flush_db/0 (development only)" do
    test "flushes database in dev/test environments" do
      if Mix.env() in [:dev, :test] do
        case Redis.health_status() do
          :healthy ->
            # Create test keys
            {:ok, "OK"} = Redis.command(["SET", "test:flush1", "value"])
            {:ok, "OK"} = Redis.command(["SET", "test:flush2", "value"])

            # Flush database
            assert {:ok, "OK"} = Redis.flush_db()

            # Verify keys are gone
            assert {:ok, nil} = Redis.command(["GET", "test:flush1"])
            assert {:ok, nil} = Redis.command(["GET", "test:flush2"])

          _ ->
            {:skip, "Redis not available"}
        end
      else
        # In production, should return error
        assert {:error, :not_allowed_in_production} = Redis.flush_db()
      end
    end
  end
end
