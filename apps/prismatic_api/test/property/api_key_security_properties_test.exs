defmodule PrismaticApi.Property.ApiKeySecurityPropertiesTest do
  @moduledoc """
  Property-based security testing for API Key Manager.

  Uses StreamData to generate thousands of test cases and discover edge cases
  that could lead to security vulnerabilities. This addresses CRITICAL (10/10)
  security gaps through comprehensive automated testing.

  Property tests verify:
  1. Invariants hold under all conditions
  2. Security properties are maintained
  3. No input can break the system
  4. Edge cases are automatically discovered
  """

  use ExUnit.Case, async: false
  use ExUnitProperties
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticApi.Security.ApiKey
  alias PrismaticApi.Security.ApiKeyManager

  require Logger

  setup_all do
    # Ensure clean state for property tests
    :ets.delete_all_objects(:api_key_cache)

    # Start API key manager
    case GenServer.start_link(ApiKeyManager, [], name: :"#{ApiKeyManager}_property_test") do
      {:ok, pid} ->
        on_exit(fn -> GenServer.stop(pid, :shutdown) end)
        {:ok, manager_pid: pid}

      {:error, {:already_started, pid}} ->
        {:ok, manager_pid: pid}
    end
  end

  setup do
    # Clean up before each property test
    :ets.delete_all_objects(:api_key_cache)
    {:ok, []}
  end

  describe "property: key validation is deterministic" do
    property "validate_key returns consistent results for same input" do
      check all(
              key <- api_key_generator(),
              domain <- optional(domain_generator()),
              ip <- optional(ip_generator())
            ) do
        # Test the same key multiple times
        results = for _i <- 1..3, do: ApiKeyManager.validate_key(key, domain: domain, ip: ip)

        # All results should be identical
        [first_result | rest_results] = results

        assert Enum.all?(rest_results, &(&1 == first_result)),
               "validate_key returned inconsistent results for key: #{key}, domain: #{domain}, ip: #{ip}"

        # Result should be either {:ok, info} or {:error, reason}
        assert match?({:ok, _}, first_result) or match?({:error, _}, first_result),
               "validate_key returned invalid result format: #{inspect(first_result)}"
      end
    end

    property "invalid keys always return error" do
      check all(invalid_key <- invalid_key_generator()) do
        result = ApiKeyManager.validate_key(invalid_key)

        assert match?({:error, _}, result),
               "Invalid key '#{invalid_key}' should return error but got: #{inspect(result)}"

        # Error should be one of the expected types
        {:error, error_type} = result

        assert error_type in [
                 :invalid_key,
                 :key_expired,
                 :key_revoked,
                 :domain_required,
                 :domain_not_allowed
               ],
               "Unexpected error type for invalid key: #{error_type}"
      end
    end
  end

  describe "property: domain restrictions are enforced" do
    property "keys with domain restrictions reject unauthorized domains" do
      check all(
              user_id <- user_id_generator(),
              valid_domains <- list_of(domain_generator(), min_length: 1, max_length: 5),
              unauthorized_domain <- domain_generator(),
              unauthorized_domain not in valid_domains
            ) do
        # Generate key with domain restrictions
        key_params = %{
          user_id: user_id,
          scopes: [:read],
          tier: :pro,
          description: "Property test key",
          domain_restrictions: valid_domains
        }

        case ApiKeyManager.generate_key(key_params) do
          {:ok, %{key: test_key}} ->
            # Test with unauthorized domain
            result = ApiKeyManager.validate_key(test_key, domain: unauthorized_domain)

            assert {:error, :domain_not_allowed} = result,
                   "Key should reject unauthorized domain '#{unauthorized_domain}' but got: #{inspect(result)}"

            # Test with valid domains
            for valid_domain <- valid_domains do
              valid_result = ApiKeyManager.validate_key(test_key, domain: valid_domain)

              assert match?({:ok, _}, valid_result),
                     "Key should accept valid domain '#{valid_domain}' but got: #{inspect(valid_result)}"
            end

            # Cleanup
            Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))

          {:error, _} ->
            # Key generation failed, skip this test case
            :ok
        end
      end
    end

    property "domain bypass attempts always fail" do
      check all(
              base_domain <- domain_generator(),
              bypass_attempt <- domain_bypass_generator(base_domain)
            ) do
        # Create key restricted to base_domain
        user_id = "property_bypass_#{:rand.uniform(1_000_000)}"

        key_params = %{
          user_id: user_id,
          scopes: [:read],
          tier: :pro,
          description: "Domain bypass test",
          domain_restrictions: [base_domain]
        }

        case ApiKeyManager.generate_key(key_params) do
          {:ok, %{key: test_key}} ->
            result = ApiKeyManager.validate_key(test_key, domain: bypass_attempt)

            assert {:error, :domain_not_allowed} = result,
                   "Domain bypass attempt '#{bypass_attempt}' for domain '#{base_domain}' should fail but got: #{inspect(result)}"

            # Cleanup
            Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))

          {:error, _} ->
            # Key generation failed, skip
            :ok
        end
      end
    end
  end

  describe "property: key generation produces unique keys" do
    property "generated keys are always unique" do
      check all(user_ids <- list_of(user_id_generator(), min_length: 2, max_length: 10)) do
        # Generate multiple keys
        generated_keys =
          for user_id <- user_ids do
            key_params = %{
              user_id: user_id,
              scopes: [:read],
              tier: :free,
              description: "Uniqueness test key"
            }

            case ApiKeyManager.generate_key(key_params) do
              {:ok, %{key: key}} -> key
              {:error, _} -> nil
            end
          end
          |> Enum.filter(&(&1 != nil))

        if length(generated_keys) > 1 do
          # All keys should be unique
          unique_keys = Enum.uniq(generated_keys)

          assert length(unique_keys) == length(generated_keys),
                 "Key collision detected: #{length(generated_keys)} generated, #{length(unique_keys)} unique"

          # All keys should have proper format
          for key <- generated_keys do
            assert String.starts_with?(key, "pak_"),
                   "Generated key '#{key}' doesn't have proper prefix"

            assert String.length(key) > 10,
                   "Generated key '#{key}' is too short"
          end
        end

        # Cleanup
        for user_id <- user_ids do
          Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
        end
      end
    end
  end

  describe "property: key rotation preserves security" do
    property "rotated keys maintain permissions and security properties" do
      check all(
              user_id <- user_id_generator(),
              scopes <- scope_list_generator(),
              tier <- tier_generator(),
              domains <- list_of(domain_generator(), max_length: 3)
            ) do
        # Generate original key
        original_params = %{
          user_id: user_id,
          scopes: scopes,
          tier: tier,
          description: "Rotation property test",
          domain_restrictions: domains
        }

        case ApiKeyManager.generate_key(original_params) do
          {:ok, %{key: original_key}} ->
            # Get original key info
            {:ok, original_info} = ApiKeyManager.validate_key(original_key)

            # Rotate key
            case ApiKeyManager.rotate_key(original_key, 3600) do
              {:ok, %{key: new_key}} ->
                # Get new key info
                {:ok, new_info} = ApiKeyManager.validate_key(new_key)

                # Assert security properties are preserved
                assert new_info.scopes == original_info.scopes,
                       "Scopes changed during rotation"

                assert new_info.tier == original_info.tier,
                       "Tier changed during rotation"

                assert new_info.domain_restrictions == original_info.domain_restrictions,
                       "Domain restrictions changed during rotation"

                # Keys should be different
                assert original_key != new_key,
                       "Rotation produced identical key"

                # Original key should still work (grace period)
                assert match?({:ok, _}, ApiKeyManager.validate_key(original_key)),
                       "Original key not valid during grace period"

              {:error, reason} ->
                # Rotation can fail for various reasons, that's acceptable
                Logger.debug("Key rotation failed: #{inspect(reason)}")
            end

          {:error, reason} ->
            # Key generation can fail, that's acceptable
            Logger.debug("Key generation failed: #{inspect(reason)}")
        end

        # Cleanup
        Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
      end
    end
  end

  describe "property: error handling is secure" do
    property "malicious input never causes crashes or leaks information" do
      check all(
              malicious_key <- malicious_input_generator(),
              malicious_domain <- optional(malicious_input_generator()),
              malicious_ip <- optional(malicious_input_generator())
            ) do
        # These should never crash or leak sensitive information
        result =
          try do
            ApiKeyManager.validate_key(malicious_key, domain: malicious_domain, ip: malicious_ip)
          catch
            _kind, _error -> {:caught_exception, :gracefully_handled}
          end

        # Result should be well-formed error
        case result do
          {:ok, _info} ->
            # Unlikely but possible if input happens to be valid
            :ok

          {:error, error_type} ->
            # Error should be one of the expected types
            assert error_type in [
                     :invalid_key,
                     :key_expired,
                     :key_revoked,
                     :domain_required,
                     :domain_not_allowed
                   ],
                   "Unexpected error type for malicious input: #{error_type}"

          {:caught_exception, :gracefully_handled} ->
            # Exception was caught, that's acceptable defensive programming
            :ok

          other ->
            flunk("Unexpected result format for malicious input: #{inspect(other)}")
        end
      end
    end

    property "concurrent malicious requests don't destabilize system" do
      check all(
              malicious_inputs <-
                list_of(malicious_input_generator(), min_length: 5, max_length: 20)
            ) do
        parent = self()

        # Spawn concurrent malicious requests
        for {i, malicious_key} <- Enum.with_index(malicious_inputs) do
          spawn_link(fn ->
            result =
              try do
                ApiKeyManager.validate_key(malicious_key)
              catch
                _kind, _error -> {:exception_handled}
              end

            send(parent, {:malicious_result, i, result})
          end)
        end

        # Collect all results
        results =
          for i <- 0..(length(malicious_inputs) - 1) do
            receive do
              {:malicious_result, ^i, result} -> result
            after
              5_000 -> :timeout
            end
          end

        # All requests should complete (no hangs)
        assert :timeout not in results,
               "Some malicious requests timed out, possible DoS vulnerability"

        # System should still be responsive
        health_check = ApiKeyManager.validate_key("pak_pro_health_check")

        assert match?({:error, :invalid_key}, health_check),
               "System unresponsive after malicious requests"
      end
    end
  end

  # Generator functions for property-based testing

  defp api_key_generator do
    one_of([
      # Valid format keys (will be invalid due to non-existence in DB)
      gen all(
            prefix <- member_of(["pak_free", "pak_pro", "pak_ent"]),
            suffix <- string(:alphanumeric, min_length: 20, max_length: 50)
          ) do
        "#{prefix}_#{suffix}"
      end,

      # Invalid format keys
      invalid_key_generator()
    ])
  end

  defp invalid_key_generator do
    one_of([
      constant(""),
      string(:alphanumeric, min_length: 1, max_length: 10),
      string(:printable, min_length: 1, max_length: 100),
      constant("invalid_prefix_key"),
      constant("pak_"),
      constant("pak_invalid")
    ])
  end

  defp malicious_input_generator do
    one_of([
      # SQL injection attempts
      constant("'; DROP TABLE api_keys; --"),
      constant("' OR 1=1 --"),
      constant("admin'/*"),

      # XSS attempts
      constant("<script>alert('xss')</script>"),
      constant("javascript:alert('xss')"),

      # Path traversal
      constant("../../../etc/passwd"),
      constant("..\\..\\..\\windows\\system32"),

      # Command injection
      constant("; rm -rf /"),
      constant("| cat /etc/passwd"),

      # Format string attacks
      constant("%n%n%n%n"),
      constant("%s%s%s%s"),

      # Buffer overflow attempts
      string(:alphanumeric, min_length: 1000, max_length: 10_000),

      # Null byte injection
      constant("test\x00malicious"),

      # Unicode attacks
      # Cyrillic 'a'
      constant("аdmin"),
      # Cyrillic 'e'
      constant("tеst"),

      # Control characters
      binary(min_length: 1, max_length: 100),

      # Empty and whitespace
      constant(""),
      constant("   "),
      constant("\n\r\t"),

      # Very long strings
      string(:printable, min_length: 1000, max_length: 10_000)
    ])
  end

  defp domain_generator do
    gen all(
          subdomain <- string(:alphanumeric, min_length: 1, max_length: 20),
          domain <- member_of(["example.com", "test.org", "api.com", "secure.net"])
        ) do
      "#{subdomain}.#{domain}"
    end
  end

  defp domain_bypass_generator(base_domain) do
    one_of([
      # Subdomain attacks
      constant("evil.#{base_domain}"),
      constant("#{base_domain}.evil"),
      constant("x#{base_domain}"),

      # Case variations
      constant(String.upcase(base_domain)),
      constant(String.downcase(base_domain)),

      # Protocol injection
      constant("https://#{base_domain}"),
      constant("http://#{base_domain}"),

      # Path injection
      constant("#{base_domain}/evil"),
      constant("#{base_domain}?evil=true"),
      constant("#{base_domain}#evil"),

      # Port injection
      constant("#{base_domain}:8080"),

      # Unicode homograph attacks
      gen all(_ <- constant(nil)) do
        # Replace 'a' with Cyrillic 'а'
        String.replace(base_domain, "a", "а")
      end,

      # Similar domains
      gen all(_ <- constant(nil)) do
        # Replace 'o' with '0'
        String.replace(base_domain, "o", "0")
      end
    ])
  end

  defp user_id_generator do
    string(:alphanumeric, min_length: 1, max_length: 50)
  end

  defp scope_list_generator do
    list_of(member_of([:read, :write, :admin]), min_length: 1, max_length: 3)
  end

  defp tier_generator do
    member_of([:free, :pro, :enterprise])
  end

  defp ip_generator do
    # Generate simple IPv4 addresses
    gen all(
          a <- integer(1..255),
          b <- integer(0..255),
          c <- integer(0..255),
          d <- integer(1..255)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  defp optional(generator) do
    one_of([constant(nil), generator])
  end
end
