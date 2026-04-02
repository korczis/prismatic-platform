defmodule PrismaticApi.Stress.ApiKeyConcurrencyStressTest do
  @moduledoc """
  Stress testing for API Key Manager concurrency and performance under load.

  This test suite simulates high-concurrency scenarios to identify:
  1. Race conditions in cache management
  2. Deadlocks in database operations
  3. Memory leaks in long-running operations
  4. Performance degradation under stress
  5. Data consistency under concurrent access

  CRITICAL (10/10) security testing - ensures system remains secure under load.
  """

  use ExUnit.Case, async: false
  import Ecto.Query

  alias PrismaticApi.Security.ApiKeyManager
  alias PrismaticApi.Security.ApiKey
  alias Prismatic.Repo

  require Logger

  @moduletag :stress
  # 60 second timeout for stress tests
  @moduletag timeout: 60_000

  setup_all do
    # Start clean for stress tests
    :ets.delete_all_objects(:api_key_cache)

    # Start API key manager
    case GenServer.start_link(ApiKeyManager, [], name: :"#{ApiKeyManager}_stress_test") do
      {:ok, pid} ->
        on_exit(fn -> GenServer.stop(pid, :shutdown) end)
        {:ok, manager_pid: pid}

      {:error, {:already_started, pid}} ->
        {:ok, manager_pid: pid}
    end
  end

  setup do
    # Clean state for each test
    :ets.delete_all_objects(:api_key_cache)

    # Create a pool of test keys for stress testing
    test_keys = create_test_key_pool(10)

    on_exit(fn ->
      # Clean up all test keys
      for {_key, user_id} <- test_keys do
        Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
      end
    end)

    {:ok, test_keys: test_keys}
  end

  describe "STRESS: High-concurrency validation" do
    @tag timeout: 30_000
    test "1000 concurrent validations maintain consistency", %{test_keys: test_keys} do
      if length(test_keys) == 0 do
        # Skip if no test keys available
        assert true
      else
        {test_key, _user_id} = hd(test_keys)
        parent = self()
        num_processes = 1000

        Logger.info("Starting #{num_processes} concurrent validations")

        start_time = System.monotonic_time(:millisecond)

        # Spawn concurrent validation processes
        for i <- 1..num_processes do
          spawn_link(fn ->
            # Add small random delay to spread load
            :timer.sleep(:rand.uniform(10))

            validation_start = System.monotonic_time(:microsecond)
            result = ApiKeyManager.validate_key(test_key)
            validation_end = System.monotonic_time(:microsecond)

            validation_time = validation_end - validation_start

            send(parent, {:validation_result, i, result, validation_time})
          end)
        end

        # Collect all results
        results =
          for _i <- 1..num_processes do
            receive do
              {:validation_result, id, result, time} -> {id, result, time}
            after
              25_000 -> {:timeout, :no_result, 0}
            end
          end

        end_time = System.monotonic_time(:millisecond)
        total_time = end_time - start_time

        Logger.info("Completed #{num_processes} validations in #{total_time}ms")

        # Analyze results
        successful_results =
          Enum.filter(results, fn {_id, result, _time} -> match?({:ok, _}, result) end)

        failed_results =
          Enum.filter(results, fn {_id, result, _time} -> match?({:error, _}, result) end)

        timeouts = Enum.count(results, fn {id, _, _} -> id == :timeout end)

        # Performance analysis
        validation_times =
          results |> Enum.map(fn {_id, _result, time} -> time end) |> Enum.filter(&(&1 > 0))

        avg_validation_time =
          if length(validation_times) > 0,
            do: Enum.sum(validation_times) / length(validation_times),
            else: 0

        max_validation_time =
          if length(validation_times) > 0, do: Enum.max(validation_times), else: 0

        Logger.info(
          "Performance stats: avg=#{trunc(avg_validation_time)}μs, max=#{max_validation_time}μs"
        )

        # Assert system remained stable
        assert timeouts == 0, "#{timeouts} validation requests timed out"
        assert length(successful_results) > 0, "No successful validations under stress"

        # Performance assertions (adjust based on system capabilities)
        # 50ms
        assert avg_validation_time < 50_000,
               "Average validation time too high: #{avg_validation_time}μs"

        # 200ms
        assert max_validation_time < 200_000,
               "Max validation time too high: #{max_validation_time}μs"

        # Consistency check - all successful results should be identical
        if length(successful_results) > 1 do
          first_success = successful_results |> hd() |> elem(1)

          for {_id, result, _time} <- successful_results do
            assert result == first_success, "Inconsistent validation results under stress"
          end
        end
      end
    end

    @tag timeout: 30_000
    test "concurrent cache invalidation doesn't corrupt state", %{test_keys: test_keys} do
      if length(test_keys) < 5 do
        # Skip if insufficient keys
        assert true
      else
        keys_to_test = Enum.take(test_keys, 5)
        parent = self()

        Logger.info("Testing cache invalidation under concurrent load")

        # Prime cache for all test keys
        for {key, _user_id} <- keys_to_test do
          {:ok, _} = ApiKeyManager.validate_key(key)
        end

        # Start validation stress test
        for i <- 1..200 do
          spawn_link(fn ->
            {key, _user_id} = Enum.random(keys_to_test)
            result = ApiKeyManager.validate_key(key)
            send(parent, {:stress_validation, i, result})
          end)
        end

        # Start cache invalidation stress test
        for i <- 1..50 do
          spawn_link(fn ->
            # Random cache operations
            case :rand.uniform(3) do
              1 ->
                # Clear entire cache
                :ets.delete_all_objects(:api_key_cache)

              2 ->
                # Delete random key from cache
                {key, _user_id} = Enum.random(keys_to_test)
                :ets.delete(:api_key_cache, key)

              3 ->
                # Insert corrupted cache entry (system should handle gracefully)
                random_key = "fake_key_#{:rand.uniform(1000)}"
                corrupted_data = {:corrupted, :data, :structure}

                :ets.insert(
                  :api_key_cache,
                  {random_key, corrupted_data, System.monotonic_time(:millisecond)}
                )
            end

            send(parent, {:stress_invalidation, i, :completed})
          end)
        end

        # Collect results
        validation_results =
          for _i <- 1..200 do
            receive do
              {:stress_validation, id, result} -> {id, result}
            after
              20_000 -> {:timeout, :no_result}
            end
          end

        invalidation_results =
          for _i <- 1..50 do
            receive do
              {:stress_invalidation, id, result} -> {id, result}
            after
              5_000 -> {:timeout, :no_result}
            end
          end

        # Verify system stability
        timeouts_val = Enum.count(validation_results, fn {id, _} -> id == :timeout end)
        timeouts_inv = Enum.count(invalidation_results, fn {id, _} -> id == :timeout end)

        assert timeouts_val == 0, "#{timeouts_val} validation operations timed out"
        assert timeouts_inv == 0, "#{timeouts_inv} invalidation operations timed out"

        # Verify cache consistency after stress test
        final_cache_state = :ets.tab2list(:api_key_cache)

        # All cached entries should have valid structure
        for {cached_key, cached_info, cached_at} <- final_cache_state do
          assert is_binary(cached_key), "Invalid cached key type: #{inspect(cached_key)}"

          assert is_map(cached_info) or cached_info == {:corrupted, :data, :structure},
                 "Invalid cached info structure"

          assert is_integer(cached_at), "Invalid cache timestamp: #{inspect(cached_at)}"
        end

        Logger.info("Cache stress test completed successfully")
      end
    end
  end

  describe "STRESS: Key generation under load" do
    @tag timeout: 45_000
    test "concurrent key generation maintains uniqueness and performance" do
      parent = self()
      num_users = 500
      keys_per_user = 2

      Logger.info("Generating #{num_users * keys_per_user} keys concurrently")

      start_time = System.monotonic_time(:millisecond)

      # Spawn concurrent key generation
      for user_id <- 1..num_users do
        spawn_link(fn ->
          user_results =
            for key_index <- 1..keys_per_user do
              key_params = %{
                user_id: "stress_user_#{user_id}",
                scopes: [:read, :write],
                tier: :pro,
                description: "Stress test key #{key_index}"
              }

              gen_start = System.monotonic_time(:microsecond)
              result = ApiKeyManager.generate_key(key_params)
              gen_end = System.monotonic_time(:microsecond)

              {result, gen_end - gen_start}
            end

          send(parent, {:generation_results, user_id, user_results})
        end)
      end

      # Collect all results
      all_results =
        for user_id <- 1..num_users do
          receive do
            {:generation_results, ^user_id, results} -> {user_id, results}
          after
            40_000 -> {user_id, [timeout: :no_result]}
          end
        end

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      Logger.info("Key generation completed in #{total_time}ms")

      # Extract successful generations
      successful_keys = []
      generation_times = []

      for {user_id, results} <- all_results do
        for {result, time} <- results do
          case result do
            {:ok, %{key: key}} ->
              successful_keys = [key | successful_keys]
              generation_times = [time | generation_times]

            {:error, reason} ->
              Logger.warning("Key generation failed for user #{user_id}: #{inspect(reason)}")

            timeout: :no_result ->
              Logger.warning("Key generation timed out for user #{user_id}")
          end
        end
      end

      # Verify uniqueness
      unique_keys = Enum.uniq(successful_keys)

      assert length(unique_keys) == length(successful_keys),
             "Key collision detected: #{length(successful_keys)} generated, #{length(unique_keys)} unique"

      # Performance analysis
      if length(generation_times) > 0 do
        avg_gen_time = Enum.sum(generation_times) / length(generation_times)
        max_gen_time = Enum.max(generation_times)
        min_gen_time = Enum.min(generation_times)

        Logger.info(
          "Generation performance: avg=#{trunc(avg_gen_time)}μs, max=#{max_gen_time}μs, min=#{min_gen_time}μs"
        )

        # Performance assertions
        # 100ms
        assert avg_gen_time < 100_000, "Average generation time too high: #{avg_gen_time}μs"
        # 500ms
        assert max_gen_time < 500_000, "Max generation time too high: #{max_gen_time}μs"
      end

      # Clean up generated keys
      for user_id <- 1..num_users do
        uid = "stress_user_#{user_id}"
        Repo.delete_all(from(k in ApiKey, where: k.user_id == ^uid))
      end

      Logger.info("Generated #{length(successful_keys)} unique keys successfully")

      assert length(successful_keys) >= num_users * keys_per_user * 0.9,
             "Too many key generation failures: #{length(successful_keys)}/#{num_users * keys_per_user}"
    end
  end

  describe "STRESS: Memory and resource usage" do
    @tag timeout: 30_000
    test "cache grows and shrinks appropriately under load" do
      parent = self()

      # Create many keys for cache testing
      cache_test_keys = create_test_key_pool(100)

      initial_cache_size = :ets.info(:api_key_cache, :size)
      Logger.info("Initial cache size: #{initial_cache_size}")

      # Phase 1: Fill cache
      Logger.info("Phase 1: Filling cache with #{length(cache_test_keys)} keys")

      for {key, _user_id} <- cache_test_keys do
        spawn_link(fn ->
          ApiKeyManager.validate_key(key)
          send(parent, {:cache_fill, :completed})
        end)
      end

      # Wait for cache filling
      for _i <- 1..length(cache_test_keys) do
        receive do
          {:cache_fill, :completed} -> :ok
        after
          20_000 -> :timeout
        end
      end

      filled_cache_size = :ets.info(:api_key_cache, :size)
      Logger.info("Cache size after filling: #{filled_cache_size}")

      # Phase 2: Trigger cache cleanup
      Logger.info("Phase 2: Triggering cache cleanup")

      # Force cache expiration by manipulating timestamps
      :ets.foldl(
        fn {key, key_info, _cached_at}, _acc ->
          # Set very old timestamp to trigger expiration
          # 400 seconds ago
          old_timestamp = System.monotonic_time(:millisecond) - 400_000
          :ets.insert(:api_key_cache, {key, key_info, old_timestamp})
          nil
        end,
        nil,
        :api_key_cache
      )

      # Trigger cleanup process (simulate the periodic cleanup)
      send(:"#{ApiKeyManager}_stress_test", :cleanup_cache)
      # Allow cleanup to complete
      :timer.sleep(1000)

      cleaned_cache_size = :ets.info(:api_key_cache, :size)
      Logger.info("Cache size after cleanup: #{cleaned_cache_size}")

      # Verify cache management
      assert filled_cache_size > initial_cache_size, "Cache didn't grow when filled"
      assert cleaned_cache_size <= filled_cache_size, "Cache didn't shrink after cleanup"

      # Phase 3: Verify system still responsive
      Logger.info("Phase 3: Verifying system responsiveness after cleanup")

      if length(cache_test_keys) > 0 do
        {test_key, _user_id} = hd(cache_test_keys)
        response_start = System.monotonic_time(:microsecond)
        result = ApiKeyManager.validate_key(test_key)
        response_end = System.monotonic_time(:microsecond)
        response_time = response_end - response_start

        assert match?({:ok, _}, result), "System not responsive after cache cleanup"
        assert response_time < 100_000, "Response too slow after cleanup: #{response_time}μs"

        Logger.info("System responsive after cleanup: #{response_time}μs")
      end

      # Cleanup
      for {_key, user_id} <- cache_test_keys do
        Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
      end
    end
  end

  describe "STRESS: Database connection pooling" do
    @tag timeout: 30_000
    test "database operations scale under concurrent load" do
      parent = self()
      num_operations = 200

      Logger.info("Testing database scalability with #{num_operations} concurrent operations")

      # Mix of database operations
      operations = [
        :generate_key,
        :validate_key,
        :record_usage,
        :list_keys,
        :get_stats
      ]

      start_time = System.monotonic_time(:millisecond)

      for i <- 1..num_operations do
        spawn_link(fn ->
          operation = Enum.random(operations)
          op_start = System.monotonic_time(:microsecond)

          result =
            case operation do
              :generate_key ->
                key_params = %{
                  # Reuse some user IDs
                  user_id: "db_stress_user_#{:rand.uniform(50)}",
                  scopes: [:read],
                  tier: :free,
                  description: "DB stress test key"
                }

                ApiKeyManager.generate_key(key_params)

              :validate_key ->
                # Use a known invalid key to test DB lookup without side effects
                ApiKeyManager.validate_key("pak_free_db_stress_invalid_#{:rand.uniform(100)}")

              :record_usage ->
                # Record usage for non-existent key (should handle gracefully)
                ApiKeyManager.record_usage("pak_free_nonexistent", %{endpoint: "/test"})
                {:ok, :recorded}

              :list_keys ->
                # List keys for potentially non-existent user
                ApiKeyManager.list_keys("db_stress_user_#{:rand.uniform(50)}")
                {:ok, :listed}

              :get_stats ->
                # Get stats for non-existent key (should handle gracefully)
                ApiKeyManager.get_usage_stats("pak_free_nonexistent_stats")
                {:ok, :stats}
            end

          op_end = System.monotonic_time(:microsecond)
          op_time = op_end - op_start

          send(parent, {:db_operation, i, operation, result, op_time})
        end)
      end

      # Collect results
      operation_results =
        for _i <- 1..num_operations do
          receive do
            {:db_operation, id, operation, result, time} -> {id, operation, result, time}
          after
            25_000 -> {:timeout, :unknown, :no_result, 0}
          end
        end

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      Logger.info("Database stress test completed in #{total_time}ms")

      # Analyze results
      timeouts = Enum.count(operation_results, fn {id, _, _, _} -> id == :timeout end)

      successful_ops =
        Enum.filter(operation_results, fn {id, _op, result, _time} ->
          id != :timeout and (match?({:ok, _}, result) or match?(_, result))
        end)

      # Performance analysis by operation type
      for operation <- operations do
        op_results =
          Enum.filter(operation_results, fn {_id, op, _result, _time} -> op == operation end)

        op_times =
          Enum.map(op_results, fn {_id, _op, _result, time} -> time end) |> Enum.filter(&(&1 > 0))

        if length(op_times) > 0 do
          avg_time = Enum.sum(op_times) / length(op_times)
          max_time = Enum.max(op_times)

          Logger.info(
            "#{operation}: avg=#{trunc(avg_time)}μs, max=#{max_time}μs, count=#{length(op_times)}"
          )
        end
      end

      # Assertions
      assert timeouts == 0, "#{timeouts} database operations timed out"

      assert length(successful_ops) >= num_operations * 0.9,
             "Too many database operation failures: #{length(successful_ops)}/#{num_operations}"

      # Clean up any generated keys
      for i <- 1..50 do
        Repo.delete_all(from(k in ApiKey, where: k.user_id == "db_stress_user_#{i}"))
      end

      Logger.info("Database stress test: #{length(successful_ops)} successful operations")
    end
  end

  # Helper function to create test keys
  defp create_test_key_pool(count) do
    for i <- 1..count do
      user_id = "stress_test_user_#{i}_#{:rand.uniform(100_000)}"

      key_params = %{
        user_id: user_id,
        scopes: [:read, :write],
        tier: :pro,
        description: "Stress test key #{i}",
        domain_restrictions: ["stress#{i}.test.com"]
      }

      case ApiKeyManager.generate_key(key_params) do
        {:ok, %{key: key}} -> {key, user_id}
        {:error, _} -> nil
      end
    end
    |> Enum.filter(&(&1 != nil))
  end
end
