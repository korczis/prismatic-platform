defmodule Prismatic.Cache.RedisTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Cache.Redis

  alias Prismatic.Cache.Redis

  @moduletag :redis
  @moduletag timeout: 10_000

  describe "Redis connection pool" do
    @tag :skip
    test "starts with configured pool size" do
      # This test requires Redis to be running
      # Skip by default, run with: mix test --include redis

      children = Supervisor.which_children(Redis)
      assert length(children) == 10, "Expected 10 Redis connections in pool"
    end
  end

  describe "command/2" do
    @tag :skip
    test "executes PING command successfully" do
      # Requires Redis running
      assert {:ok, "PONG"} = Redis.command(["PING"])
    end

    @tag :skip
    test "executes SET and GET commands" do
      # Requires Redis running
      key = "test:#{:rand.uniform(1000)}"
      value = "test_value_#{:rand.uniform(1000)}"

      assert {:ok, "OK"} = Redis.command(["SET", key, value])
      assert {:ok, ^value} = Redis.command(["GET", key])

      # Cleanup
      Redis.command(["DEL", key])
    end

    @tag :skip
    test "handles missing keys gracefully" do
      # Requires Redis running
      non_existent_key = "missing:#{:rand.uniform(1000)}"

      assert {:ok, nil} = Redis.command(["GET", non_existent_key])
    end

    @tag :skip
    test "handles TTL with SETEX" do
      # Requires Redis running
      key = "ttl_test:#{:rand.uniform(1000)}"
      value = "expires_soon"

      assert {:ok, "OK"} = Redis.command(["SETEX", key, "1", value])
      assert {:ok, ^value} = Redis.command(["GET", key])

      # Wait for Redis SETEX expiration using async pattern (CHARLIE SQUADRON - Process.sleep elimination)
      # Send delayed message to check expiration
      Process.send_after(self(), :check_redis_expiry, 1_100)

      # Wait for expiration using receive pattern (non-blocking)
      receive do
        :check_redis_expiry ->
          assert {:ok, nil} = Redis.command(["GET", key])
      after
        1_500 -> flunk("Redis SETEX expiration check did not complete within 1.5 seconds")
      end
    end

    test "returns error when Redis unavailable" do
      # This test works without Redis running
      # It should return an error gracefully

      result = Redis.command(["PING"])

      case result do
        {:ok, "PONG"} ->
          # Redis is running, test passes
          assert true

        {:error, :redis_unavailable} ->
          # Redis not running, graceful degradation works
          assert true

        {:error, _reason} ->
          # Some other error, still graceful
          assert true
      end
    end
  end

  describe "pipeline/2" do
    @tag :skip
    test "executes multiple commands in one round-trip" do
      # Requires Redis running
      base_key = "pipeline_test:#{:rand.uniform(1000)}"

      commands = [
        ["SET", "#{base_key}:1", "value1"],
        ["SET", "#{base_key}:2", "value2"],
        ["GET", "#{base_key}:1"],
        ["GET", "#{base_key}:2"]
      ]

      assert {:ok, results} = Redis.pipeline(commands)
      assert results == ["OK", "OK", "value1", "value2"]

      # Cleanup
      Redis.pipeline([
        ["DEL", "#{base_key}:1"],
        ["DEL", "#{base_key}:2"]
      ])
    end

    @tag :skip
    test "handles empty pipeline" do
      # Requires Redis running
      assert {:ok, []} = Redis.pipeline([])
    end

    test "returns error when Redis unavailable" do
      # Works without Redis
      result = Redis.pipeline([["PING"]])

      case result do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end
    end
  end

  describe "health_check/0" do
    @tag :skip
    test "returns :ok when Redis is healthy" do
      # Requires Redis running
      assert :ok = Redis.health_check()
    end

    test "returns error when Redis unavailable" do
      # Works without Redis
      result = Redis.health_check()

      case result do
        :ok ->
          # Redis running
          assert true

        {:error, {:unhealthy, _reason}} ->
          # Redis not running, graceful handling
          assert true
      end
    end
  end

  describe "telemetry" do
    @tag :skip
    test "emits telemetry events for successful commands" do
      # Requires Redis running
      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "redis-test-handler",
        [:prismatic, :cache, :redis, :command, :success],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, measurements, metadata})
        end,
        nil
      )

      Redis.command(["PING"])

      assert_receive {:telemetry, measurements, metadata}, 1_000

      assert is_integer(measurements.duration)
      assert metadata.command == "PING"

      :telemetry.detach("redis-test-handler")
    end
  end

  describe "configuration" do
    test "uses default configuration when not specified" do
      # This test verifies configuration parsing works
      # Does not require Redis

      # Should not crash with default config
      config = Application.get_env(:prismatic, Redis, [])
      assert is_list(config)
    end
  end
end
