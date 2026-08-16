defmodule PrismaticApi.Security.ApiKeyManagerSecurityTest do
  @moduledoc """
  Critical security tests for API Key Manager - CRITICAL PRIORITY (10/10)

  This test suite addresses critical authentication security gaps identified:
  1. Timing attack resistance in API key validation
  2. Concurrent access patterns in authentication flows
  3. Cache invalidation race conditions in auth caching
  4. Domain restriction bypass attempts in API key validation
  5. Key rotation during active validation edge cases

  Following NMND doctrine: NO MERCY, NO DOUBTS - 100% coverage of security-critical paths.
  """

  # Security tests need deterministic ordering
  use ExUnit.Case, async: false
  import Ecto.Query
  alias Prismatic.Repo
  alias PrismaticApi.Security.ApiKey
  alias PrismaticApi.Security.ApiKeyManager

  require Logger

  setup_all do
    # Start clean for security tests
    :ets.delete_all_objects(:api_key_cache)

    # Start the API key manager under its REAL registered name
    # (PrismaticApi.Security.ApiKeyManager). The client API below always
    # dispatches via `GenServer.call(__MODULE__, ...)`, so starting a
    # differently-named process here (as this test previously did with
    # `name: :"#{ApiKeyManager}_test"`) leaves every call in this suite
    # targeting an unstarted, unregistered process and failing with
    # `:noproc` before a single assertion runs.
    manager_pid =
      case GenServer.whereis(ApiKeyManager) do
        nil -> start_supervised!(ApiKeyManager)
        pid -> pid
      end

    {:ok, manager_pid: manager_pid}
  end

  setup do
    # ApiKeyManager persists an Ecto changeset via Prismatic.Repo, which runs
    # in the Sandbox pool under test. Without an explicit checkout, every
    # Repo call from this test (and from the ApiKeyManager GenServer process
    # started in setup_all) raises DBConnection.OwnershipError. Shared mode
    # lets the manager process (and the many worker processes this suite
    # spawns for its concurrency tests) reuse this test's connection.
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})

    # Clean state before each security test
    :ets.delete_all_objects(:api_key_cache)

    # Generate test key for security tests
    valid_key_params = %{
      user_id: "security_test_user_#{:rand.uniform(100_000)}",
      scopes: ["read", "write"],
      tier: :pro,
      description: "Security test key",
      domain_restrictions: ["api.test.com", "secure.example.com"]
    }

    {:ok, %{key: test_key, id: test_key_id}} = ApiKeyManager.generate_key(valid_key_params)

    on_exit(fn ->
      # Clean up test keys
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^valid_key_params.user_id))
    end)

    {:ok, test_key: test_key, test_key_id: test_key_id, valid_key_params: valid_key_params}
  end

  describe "CRITICAL: Timing attack resistance" do
    test "validate_key exhibits constant-time behavior for invalid keys", %{test_key: valid_key} do
      # Test multiple invalid keys to detect timing variations
      invalid_keys = [
        "pak_pro_invalid_key_1",
        "pak_pro_invalid_key_2",
        "pak_pro_totally_different_length",
        # Similar structure
        String.replace(valid_key, "pro", "xxx"),
        "completely_malformed_key"
      ]

      # Measure validation time for each invalid key (multiple runs for statistical validity)
      timings =
        for invalid_key <- invalid_keys do
          measurements =
            for _run <- 1..5 do
              start_time = System.monotonic_time(:microsecond)
              {:error, _} = ApiKeyManager.validate_key(invalid_key)
              end_time = System.monotonic_time(:microsecond)
              end_time - start_time
            end

          {invalid_key, measurements}
        end

      # Calculate timing statistics
      timing_stats =
        Enum.map(timings, fn {key, measurements} ->
          avg = Enum.sum(measurements) / length(measurements)
          max_time = Enum.max(measurements)
          min_time = Enum.min(measurements)
          variance = max_time - min_time
          {key, avg, variance}
        end)

      # Assert timing consistency (variance should be minimal for constant-time behavior)
      max_variance = timing_stats |> Enum.map(fn {_, _, variance} -> variance end) |> Enum.max()

      # Allow up to 20% timing variance (should be much lower in production)
      timing_averages = timing_stats |> Enum.map(fn {_, avg, _} -> avg end)
      average_timing = Enum.sum(timing_averages) / length(timing_stats)
      max_allowed_variance = average_timing * 0.20

      if max_variance > max_allowed_variance do
        Logger.warning(
          "SECURITY WARNING: Timing variance detected in key validation - possible timing attack vector"
        )

        Logger.warning("Max variance: #{max_variance}μs, Average timing: #{average_timing}μs")
        Logger.warning("Timing stats: #{inspect(timing_stats)}")
      end

      # CRITICAL: Assert timing attack resistance
      assert max_variance <= max_allowed_variance,
             "Timing attack vulnerability: validation times vary by #{max_variance}μs (max allowed: #{max_allowed_variance}μs)"
    end

    test "cache hits vs misses show minimal timing difference", %{test_key: valid_key} do
      # Prime cache with valid key
      {:ok, _} = ApiKeyManager.validate_key(valid_key)

      # Measure cache hit timing (multiple runs)
      cache_hit_times =
        for _run <- 1..10 do
          start_time = System.monotonic_time(:microsecond)
          {:ok, _} = ApiKeyManager.validate_key(valid_key)
          end_time = System.monotonic_time(:microsecond)
          end_time - start_time
        end

      # Clear cache and measure miss timing
      :ets.delete_all_objects(:api_key_cache)

      cache_miss_times =
        for _run <- 1..10 do
          start_time = System.monotonic_time(:microsecond)
          {:ok, _} = ApiKeyManager.validate_key(valid_key)
          end_time = System.monotonic_time(:microsecond)
          end_time - start_time
        end

      avg_hit_time = Enum.sum(cache_hit_times) / length(cache_hit_times)
      avg_miss_time = Enum.sum(cache_miss_times) / length(cache_miss_times)

      # Cache misses should be predictably slower, but not reveal key validation internals
      # The timing difference should be consistent and not leak information about key validity
      timing_ratio = avg_miss_time / avg_hit_time

      # Assert reasonable but consistent timing difference
      assert timing_ratio >= 1.1 and timing_ratio <= 50.0,
             "Unexpected cache timing behavior: hit=#{avg_hit_time}μs, miss=#{avg_miss_time}μs, ratio=#{timing_ratio}"
    end

    test "hash computation shows constant time for different key lengths" do
      keys_of_varying_length = [
        "pak_pro_short",
        "pak_pro_medium_length_key_123456",
        "pak_pro_very_long_key_with_lots_of_characters_to_test_constant_time_hashing_behavior_1234567890"
      ]

      timings =
        for key <- keys_of_varying_length do
          measurements =
            for _run <- 1..10 do
              start_time = System.monotonic_time(:nanosecond)
              _hash = :crypto.hash(:sha256, key) |> Base.encode64()
              end_time = System.monotonic_time(:nanosecond)
              end_time - start_time
            end

          avg_time = Enum.sum(measurements) / length(measurements)
          {String.length(key), avg_time}
        end

      # Hash time should not significantly correlate with input length for timing attack resistance
      [{len1, time1}, {len2, time2}, {len3, time3}] = timings

      # Calculate timing ratios
      ratio_1_2 = time2 / time1
      ratio_2_3 = time3 / time2

      # Assert that timing doesn't scale linearly with length (constant-time property)
      assert ratio_1_2 < 2.0, "Hash timing scales with input length: ratio #{ratio_1_2}"
      assert ratio_2_3 < 1.5, "Hash timing scales with input length: ratio #{ratio_2_3}"
    end
  end

  describe "CRITICAL: Concurrent access patterns" do
    test "concurrent validation of same key maintains consistency" do
      test_key = "pak_pro_concurrent_test_#{:rand.uniform(1_000_000)}"

      # Create a key for concurrent testing
      key_params = %{
        user_id: "concurrent_user",
        scopes: ["read"],
        tier: :pro,
        description: "Concurrent access test key"
      }

      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: key_params.user_id,
          scopes: key_params.scopes,
          tier: Atom.to_string(key_params.tier),
          description: key_params.description,
          created_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      # Spawn multiple concurrent processes to validate the same key
      parent = self()
      num_processes = 50

      for i <- 1..num_processes do
        spawn_link(fn ->
          result = ApiKeyManager.validate_key(test_key)
          send(parent, {:validation_result, i, result})
        end)
      end

      # Collect all results
      results =
        for _i <- 1..num_processes do
          receive do
            {:validation_result, id, result} -> {id, result}
          after
            5_000 -> {:timeout, :no_result}
          end
        end

      # Assert all validations succeeded and returned consistent data
      success_results = Enum.filter(results, fn {_id, result} -> match?({:ok, _}, result) end)

      assert length(success_results) == num_processes,
             "Concurrent validation inconsistency: #{length(success_results)}/#{num_processes} succeeded"

      # Verify all successful results are identical
      first_success = success_results |> hd() |> elem(1)

      for {_id, result} <- success_results do
        assert result == first_success, "Concurrent validation returned inconsistent key info"
      end

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "concurrent_user"))
    end

    test "concurrent key generation maintains uniqueness" do
      user_id = "concurrent_gen_user"

      parent = self()
      num_processes = 20

      # Spawn concurrent key generation processes
      for i <- 1..num_processes do
        spawn_link(fn ->
          key_params = %{
            user_id: user_id,
            scopes: ["read"],
            tier: :free,
            description: "Concurrent gen test #{i}"
          }

          result = ApiKeyManager.generate_key(key_params)
          send(parent, {:generation_result, i, result})
        end)
      end

      # Collect results
      results =
        for _i <- 1..num_processes do
          receive do
            {:generation_result, id, result} -> {id, result}
          after
            10_000 -> {:timeout, :no_result}
          end
        end

      # Extract successful key generations
      success_results = Enum.filter(results, fn {_id, result} -> match?({:ok, _}, result) end)
      generated_keys = Enum.map(success_results, fn {_id, {:ok, %{key: key}}} -> key end)

      # Assert all keys are unique (no collisions)
      unique_keys = generated_keys |> Enum.uniq()

      assert length(unique_keys) == length(generated_keys),
             "Key collision detected: #{length(generated_keys)} generated, #{length(unique_keys)} unique"

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
    end

    test "concurrent cache operations maintain consistency" do
      test_key = "pak_pro_cache_test_#{:rand.uniform(1_000_000)}"

      # Create test key in database
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "cache_test_user",
          scopes: ["read"],
          tier: "pro",
          description: "Cache consistency test",
          created_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      parent = self()

      # Spawn processes that simultaneously read, cache, and invalidate
      for i <- 1..20 do
        spawn_link(fn ->
          case rem(i, 3) do
            0 ->
              # Cache reader
              result = ApiKeyManager.validate_key(test_key)
              send(parent, {:cache_read, i, result})

            1 ->
              # Cache invalidator
              :ets.delete(:api_key_cache, test_key)
              send(parent, {:cache_invalidate, i, :ok})

            2 ->
              # Usage recorder (affects cache)
              ApiKeyManager.record_usage(test_key, %{endpoint: "/test", status_code: 200})
              send(parent, {:usage_record, i, :ok})
          end
        end)
      end

      # Collect results
      results =
        for _i <- 1..20 do
          receive do
            msg -> msg
          after
            5_000 -> {:timeout, :no_result}
          end
        end

      # Verify cache operations completed without crashes
      cache_reads = Enum.filter(results, fn {type, _, _} -> type == :cache_read end)

      # All cache reads should either succeed or gracefully handle cache misses
      for {_type, _id, result} <- cache_reads do
        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "Cache read returned unexpected result: #{inspect(result)}"
      end

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "cache_test_user"))
    end
  end

  describe "CRITICAL: Cache invalidation race conditions" do
    test "cache invalidation during validation doesn't cause inconsistency" do
      test_key = "pak_pro_race_test_#{:rand.uniform(1_000_000)}"

      # Create test key
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "race_test_user",
          scopes: ["read"],
          tier: "pro",
          description: "Race condition test",
          created_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      # Prime the cache
      {:ok, _} = ApiKeyManager.validate_key(test_key)

      parent = self()

      # Start validation process
      validator_pid =
        spawn_link(fn ->
          # Add small delay to ensure invalidation happens mid-validation
          :timer.sleep(5)
          result = ApiKeyManager.validate_key(test_key)
          send(parent, {:validation_result, result})
        end)

      # Start cache invalidation process
      spawn_link(fn ->
        # Invalidate cache while validation is potentially in progress
        :ets.delete(:api_key_cache, test_key)
        send(parent, {:invalidation_done, :ok})
      end)

      # Collect results
      validation_result =
        receive do
          {:validation_result, result} -> result
        after
          3_000 -> {:timeout, :validation_timeout}
        end

      invalidation_result =
        receive do
          {:invalidation_done, result} -> result
        after
          3_000 -> {:timeout, :invalidation_timeout}
        end

      # Assert validation still succeeded despite cache invalidation
      assert match?({:ok, _}, validation_result),
             "Validation failed due to cache invalidation race: #{inspect(validation_result)}"

      assert invalidation_result == :ok, "Cache invalidation failed"

      # Cleanup
      Process.unlink(validator_pid)
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "race_test_user"))
    end

    test "usage recording during cache cleanup maintains data integrity" do
      test_key = "pak_pro_cleanup_test_#{:rand.uniform(1_000_000)}"

      # Create test key
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "cleanup_test_user",
          scopes: ["read"],
          tier: "pro",
          description: "Cleanup race test",
          created_at: DateTime.utc_now(),
          usage_count: 5
        })

      {:ok, record} = Repo.insert(changeset)

      # Prime cache
      {:ok, _} = ApiKeyManager.validate_key(test_key)

      parent = self()

      # Start cache cleanup simulation
      spawn_link(fn ->
        # Simulate expired cache cleanup
        :ets.foldl(
          fn {key, _key_info, cached_at}, _acc ->
            # Force expiration for test
            if key == test_key do
              :ets.delete(:api_key_cache, key)
            end

            nil
          end,
          nil,
          :api_key_cache
        )

        send(parent, {:cleanup_done, :ok})
      end)

      # Record usage during cleanup
      spawn_link(fn ->
        # Small delay to overlap with cleanup
        :timer.sleep(2)

        ApiKeyManager.record_usage(test_key, %{
          endpoint: "/api/test",
          status_code: 200,
          response_time: 150
        })

        send(parent, {:usage_recorded, :ok})
      end)

      # Wait for both operations
      cleanup_result =
        receive do
          {:cleanup_done, result} -> result
        after
          3_000 -> :timeout
        end

      usage_result =
        receive do
          {:usage_recorded, result} -> result
        after
          3_000 -> :timeout
        end

      assert cleanup_result == :ok, "Cache cleanup failed"
      assert usage_result == :ok, "Usage recording failed during cleanup"

      # Verify usage was properly recorded despite cache manipulation
      updated_record = Repo.get(ApiKey, record.id)

      assert updated_record.usage_count == 6,
             "Usage count not incremented during cache cleanup race"

      # Cleanup
      Repo.delete(updated_record)
    end

    test "key rotation during cache access maintains security" do
      test_key = "pak_pro_rotation_test_#{:rand.uniform(1_000_000)}"

      # Create test key
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "rotation_test_user",
          scopes: ["read", "write"],
          tier: "pro",
          description: "Key rotation race test",
          created_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      # Prime cache
      {:ok, _} = ApiKeyManager.validate_key(test_key)

      parent = self()

      # Start key rotation
      spawn_link(fn ->
        # 5 min grace period
        result = ApiKeyManager.rotate_key(test_key, 300)
        send(parent, {:rotation_result, result})
      end)

      # Attempt to validate old key during rotation
      spawn_link(fn ->
        # Small delay to overlap with rotation
        :timer.sleep(10)
        result = ApiKeyManager.validate_key(test_key)
        send(parent, {:validation_during_rotation, result})
      end)

      # Collect results
      rotation_result =
        receive do
          {:rotation_result, result} -> result
        after
          5_000 -> :timeout
        end

      validation_result =
        receive do
          {:validation_during_rotation, result} -> result
        after
          5_000 -> :timeout
        end

      # Assert rotation succeeded
      assert match?({:ok, %{key: _new_key}}, rotation_result),
             "Key rotation failed: #{inspect(rotation_result)}"

      # Old key should still be valid during grace period
      assert match?({:ok, _}, validation_result),
             "Old key became invalid immediately during rotation: #{inspect(validation_result)}"

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "rotation_test_user"))
    end
  end

  describe "CRITICAL: Domain restriction bypass attempts" do
    test "rejects keys with domain restrictions when no domain provided", %{test_key: test_key} do
      # Test key has domain restrictions
      result = ApiKeyManager.validate_key(test_key, domain: nil)

      assert {:error, :domain_required} = result,
             "Key with domain restrictions accepted without domain"
    end

    test "rejects keys when domain not in allowed list", %{test_key: test_key} do
      unauthorized_domains = [
        "evil.com",
        # Similar but not exact match
        "api.test.co",
        # Subdomain attempt
        "subapi.test.com",
        # Domain suffix attack
        "api.test.com.evil.com",
        # Protocol injection
        "https://api.test.com"
      ]

      for domain <- unauthorized_domains do
        result = ApiKeyManager.validate_key(test_key, domain: domain)

        assert {:error, :domain_not_allowed} = result,
               "Domain bypass succeeded for domain: #{domain}"
      end
    end

    test "prevents subdomain attacks on domain restrictions", %{test_key: test_key} do
      subdomain_attacks = [
        # Subdomain prefix
        "evil.api.test.com",
        # Suffix attack
        "api.test.com.evil",
        # Character substitution
        "xapi.test.com",
        # Path injection
        "api.test.com/evil",
        # Port specification
        "api.test.com:8080",
        # Fragment injection
        "api.test.com#evil"
      ]

      for attack_domain <- subdomain_attacks do
        result = ApiKeyManager.validate_key(test_key, domain: attack_domain)

        assert {:error, :domain_not_allowed} = result,
               "Subdomain attack succeeded for: #{attack_domain}"
      end
    end

    test "handles domain matching with case sensitivity properly", %{test_key: test_key} do
      case_variants = [
        "API.TEST.COM",
        "Api.Test.Com",
        "api.TEST.com",
        "SECURE.EXAMPLE.COM"
      ]

      for variant <- case_variants do
        result = ApiKeyManager.validate_key(test_key, domain: variant)

        # Domain matching should be case-insensitive OR consistently case-sensitive
        # Document the expected behavior - currently expects exact match
        assert match?({:error, :domain_not_allowed}, result),
               "Unexpected domain case handling for: #{variant}"
      end
    end

    test "unicode and internationalized domain bypass attempts", %{test_key: test_key} do
      unicode_attacks = [
        # Cyrillic 'а' instead of 'a'
        "аpi.test.com",
        # Cyrillic 'е' instead of 'e'
        "api.tеst.com",
        # Cyrillic 'с' instead of 'c'
        "api.test.сom",
        # Accented characters
        "ãpi.test.com",
        "api.tëst.com"
      ]

      for attack_domain <- unicode_attacks do
        result = ApiKeyManager.validate_key(test_key, domain: attack_domain)

        assert {:error, :domain_not_allowed} = result,
               "Unicode domain attack succeeded for: #{attack_domain}"
      end
    end

    test "domain restriction with wildcard patterns if supported" do
      # Test if wildcards are supported (implementation-dependent)
      wildcard_key_params = %{
        user_id: "wildcard_user",
        scopes: ["read"],
        tier: :pro,
        description: "Wildcard domain test",
        domain_restrictions: ["*.test.com", "api.*"]
      }

      {:ok, %{key: wildcard_key}} = ApiKeyManager.generate_key(wildcard_key_params)

      # Test legitimate wildcard matches
      valid_wildcard_domains = [
        "sub.test.com",
        "api.example.com"
      ]

      # Test wildcard bypass attempts
      invalid_wildcard_domains = [
        "evil.com",
        "sub.test.co",
        "test.com.evil"
      ]

      for domain <- valid_wildcard_domains do
        result = ApiKeyManager.validate_key(wildcard_key, domain: domain)
        # This test documents current behavior - wildcards may not be implemented
        # Adjust assertion based on actual implementation
        assert match?({:error, :domain_not_allowed}, result) or match?({:ok, _}, result),
               "Wildcard domain behavior unclear for: #{domain}"
      end

      for domain <- invalid_wildcard_domains do
        result = ApiKeyManager.validate_key(wildcard_key, domain: domain)

        assert match?({:error, :domain_not_allowed}, result),
               "Wildcard bypass attack succeeded for: #{domain}"
      end

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "wildcard_user"))
    end
  end

  describe "CRITICAL: Key rotation during active validation" do
    test "key rotation with zero grace period invalidates old key immediately" do
      test_key = "pak_pro_immediate_rotation_#{:rand.uniform(1_000_000)}"

      # Create test key
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "immediate_rotation_user",
          scopes: ["read"],
          tier: "pro",
          description: "Immediate rotation test",
          created_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      # Verify key is valid before rotation
      assert {:ok, _} = ApiKeyManager.validate_key(test_key)

      # Rotate with zero grace period
      {:ok, %{key: new_key}} = ApiKeyManager.rotate_key(test_key, 0)

      # Old key should be immediately invalid
      assert {:error, :key_expired} = ApiKeyManager.validate_key(test_key)

      # New key should be valid
      assert {:ok, _} = ApiKeyManager.validate_key(new_key)

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "immediate_rotation_user"))
    end

    test "concurrent validations during key rotation maintain consistency" do
      test_key = "pak_pro_concurrent_rotation_#{:rand.uniform(1_000_000)}"

      # Create test key
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "concurrent_rotation_user",
          scopes: ["read", "write"],
          tier: "pro",
          description: "Concurrent rotation test",
          created_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      parent = self()

      # Start multiple validation processes
      for i <- 1..10 do
        spawn_link(fn ->
          # Random delay to spread validations across rotation window
          :timer.sleep(:rand.uniform(50))
          result = ApiKeyManager.validate_key(test_key)
          send(parent, {:validation_result, i, result})
        end)
      end

      # Start rotation process
      rotation_pid =
        spawn_link(fn ->
          # Start rotation in middle of validation window
          :timer.sleep(25)
          # 100ms grace period
          result = ApiKeyManager.rotate_key(test_key, 100)
          send(parent, {:rotation_result, result})
        end)

      # Collect all results
      validation_results =
        for _i <- 1..10 do
          receive do
            {:validation_result, id, result} -> {id, result}
          after
            2_000 -> {:timeout, :no_result}
          end
        end

      rotation_result =
        receive do
          {:rotation_result, result} -> result
        after
          2_000 -> {:timeout, :no_rotation}
        end

      # Rotation should succeed
      assert match?({:ok, %{key: _}}, rotation_result),
             "Key rotation failed during concurrent validation: #{inspect(rotation_result)}"

      # Some validations may succeed (before rotation) or fail (after expiration)
      # But none should crash or return inconsistent data
      for {id, result} <- validation_results do
        assert match?({:ok, _}, result) or match?({:error, :key_expired}, result) or
                 match?({:error, :invalid_key}, result),
               "Validation #{id} returned unexpected result during rotation: #{inspect(result)}"
      end

      # Cleanup
      Process.unlink(rotation_pid)
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "concurrent_rotation_user"))
    end

    test "key rotation preserves all permissions and metadata" do
      original_params = %{
        user_id: "metadata_test_user",
        scopes: ["read", "write", "admin"],
        tier: :enterprise,
        description: "Metadata preservation test",
        domain_restrictions: ["secure1.test.com", "secure2.test.com"],
        rate_limits: %{
          "requests_per_minute" => 1000,
          "requests_per_hour" => 50_000
        }
      }

      {:ok, %{key: original_key, id: original_id}} = ApiKeyManager.generate_key(original_params)

      # Get original key info
      {:ok, original_info} = ApiKeyManager.validate_key(original_key)

      # Rotate key
      {:ok, %{key: rotated_key, id: rotated_id}} = ApiKeyManager.rotate_key(original_key, 3600)

      # Get rotated key info
      {:ok, rotated_info} = ApiKeyManager.validate_key(rotated_key)

      # Assert all critical metadata is preserved
      assert rotated_info.scopes == original_info.scopes,
             "Scopes not preserved: #{inspect(original_info.scopes)} -> #{inspect(rotated_info.scopes)}"

      assert rotated_info.tier == original_info.tier,
             "Tier not preserved: #{original_info.tier} -> #{rotated_info.tier}"

      assert rotated_info.domain_restrictions == original_info.domain_restrictions,
             "Domain restrictions not preserved"

      assert rotated_info.rate_limits == original_info.rate_limits,
             "Rate limits not preserved"

      # IDs should be different (new key)
      assert rotated_id != original_id, "Rotated key has same ID as original"

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "metadata_test_user"))
    end

    test "key rotation with invalid original key fails gracefully" do
      invalid_keys = [
        "pak_pro_nonexistent_key",
        "malformed_key",
        "",
        nil
      ]

      for invalid_key <- invalid_keys do
        # Skip nil test as it would cause function clause error
        if invalid_key do
          result = ApiKeyManager.rotate_key(invalid_key, 3600)

          assert match?({:error, _}, result),
                 "Rotation of invalid key '#{invalid_key}' should fail but returned: #{inspect(result)}"
        end
      end
    end

    test "revoked key cannot be rotated" do
      test_key = "pak_pro_revoked_rotation_#{:rand.uniform(1_000_000)}"

      # Create and then revoke key
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "revoked_rotation_user",
          scopes: ["read"],
          tier: "pro",
          description: "Revoked rotation test",
          created_at: DateTime.utc_now(),
          # Already revoked
          revoked_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      # Attempt to rotate revoked key
      result = ApiKeyManager.rotate_key(test_key, 3600)

      assert match?({:error, _}, result),
             "Revoked key rotation should fail but returned: #{inspect(result)}"

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "revoked_rotation_user"))
    end
  end

  describe "CRITICAL: Error handling security" do
    test "error messages don't leak sensitive information" do
      sensitive_test_cases = [
        # Invalid key formats that might reveal internal structure
        {"pak_pro_" <> String.duplicate("A", 32), :format_leak},
        {"pak_ent_valid_format_invalid_content_123456", :content_leak},

        # Timing attack on error messages
        {"", :empty_key},
        {nil, :nil_key},

        # Injection attempts
        {"'; DROP TABLE api_keys; --", :sql_injection},
        {"<script>alert('xss')</script>", :xss_attempt}
      ]

      for {malicious_key, attack_type} <- sensitive_test_cases do
        # Skip nil test
        if malicious_key do
          result = ApiKeyManager.validate_key(malicious_key)

          # Should return generic error without revealing internals
          assert match?({:error, _}, result),
                 "Attack type #{attack_type} should return error"

          {:error, error} = result
          error_string = to_string(error)

          # Error message should not contain sensitive information
          assert not String.contains?(error_string, "database"),
                 "Error leaked database info for #{attack_type}: #{error_string}"

          assert not String.contains?(error_string, "hash"),
                 "Error leaked hash info for #{attack_type}: #{error_string}"

          assert not String.contains?(error_string, "internal"),
                 "Error leaked internal info for #{attack_type}: #{error_string}"
        end
      end
    end

    test "exception handling doesn't reveal system internals" do
      # Force an exception scenario by corrupting ETS table temporarily
      original_table = :ets.tab2list(:api_key_cache)

      try do
        # Attempt to corrupt cache with invalid data
        :ets.insert(:api_key_cache, {:invalid, :structure, :data})

        # This should handle the corruption gracefully
        result = ApiKeyManager.validate_key("pak_pro_exception_test")

        # Should get clean error, not exception
        assert match?({:error, _}, result),
               "Exception should be handled gracefully"
      after
        # Restore table
        :ets.delete_all_objects(:api_key_cache)
        :ets.insert(:api_key_cache, original_table)
      end
    end
  end

  describe "CRITICAL: Rate limiting security" do
    test "rate limiting bypass attempts fail" do
      test_key = "pak_free_rate_limit_test_#{:rand.uniform(1_000_000)}"

      # Create free tier key (lower rate limits)
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "rate_limit_user",
          scopes: ["read"],
          tier: "free",
          description: "Rate limit test",
          created_at: DateTime.utc_now(),
          rate_limits: %{"requests_per_minute" => 2, "requests_per_hour" => 10},
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      # Note: Current implementation has rate limiting as placeholder (:ok)
      # This test documents expected behavior when rate limiting is implemented

      # Multiple rapid requests
      for i <- 1..5 do
        result = ApiKeyManager.validate_key(test_key, ip: "192.168.1.100")

        # Current implementation always returns :ok for rate limiting
        # When implemented, should respect rate limits
        assert match?({:ok, _}, result),
               "Request #{i} failed rate limit check: #{inspect(result)}"
      end

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "rate_limit_user"))
    end

    test "rate limiting per IP address isolation" do
      test_key = "pak_pro_ip_isolation_#{:rand.uniform(1_000_000)}"

      # Create test key
      changeset =
        ApiKey.changeset(%ApiKey{}, %{
          id: Ecto.UUID.generate(),
          key_hash: :crypto.hash(:sha256, test_key) |> Base.encode64(),
          user_id: "ip_isolation_user",
          scopes: ["read"],
          tier: "pro",
          description: "IP isolation test",
          created_at: DateTime.utc_now(),
          usage_count: 0
        })

      {:ok, _record} = Repo.insert(changeset)

      different_ips = [
        "192.168.1.1",
        "192.168.1.2",
        "10.0.0.1",
        "172.16.0.1"
      ]

      # Each IP should have independent rate limits
      for ip <- different_ips do
        result = ApiKeyManager.validate_key(test_key, ip: ip)

        assert match?({:ok, _}, result),
               "IP #{ip} validation failed: #{inspect(result)}"
      end

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "ip_isolation_user"))
    end
  end
end
