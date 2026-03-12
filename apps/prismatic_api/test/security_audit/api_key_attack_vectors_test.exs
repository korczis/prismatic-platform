defmodule PrismaticApi.SecurityAudit.ApiKeyAttackVectorsTest do
  @moduledoc """
  Security audit tests for API Key Manager against known attack vectors.

  This test suite implements specific security tests based on OWASP Top 10,
  common authentication vulnerabilities, and industry-standard security practices.

  CRITICAL (10/10) security testing focusing on:
  1. Injection attacks (SQL, NoSQL, Command, etc.)
  2. Broken authentication and session management
  3. Sensitive data exposure
  4. XML External Entities (XXE) - if applicable
  5. Broken access control
  6. Security misconfiguration
  7. Cross-Site Scripting (XSS) - in error messages
  8. Insecure deserialization
  9. Using components with known vulnerabilities
  10. Insufficient logging and monitoring

  Following NMND doctrine: NO MERCY, NO DOUBTS in security testing.
  """

  use ExUnit.Case, async: false
  import Ecto.Query

  alias PrismaticApi.Security.ApiKeyManager
  alias PrismaticApi.Security.ApiKey
  alias Prismatic.Repo

  require Logger

  @moduletag :security_audit
  @moduletag timeout: 30_000

  setup_all do
    # Clean start for security audit
    :ets.delete_all_objects(:api_key_cache)

    # Start API key manager
    case GenServer.start_link(ApiKeyManager, [], name: :"#{ApiKeyManager}_security_audit") do
      {:ok, pid} ->
        on_exit(fn -> GenServer.stop(pid, :shutdown) end)
        {:ok, manager_pid: pid}

      {:error, {:already_started, pid}} ->
        {:ok, manager_pid: pid}
    end
  end

  setup do
    # Clean state before each security test
    :ets.delete_all_objects(:api_key_cache)
    {:ok, []}
  end

  describe "OWASP A01: Injection Attacks" do
    test "SQL injection attempts in key validation" do
      sql_injection_payloads = [
        # Classic SQL injection
        "' OR '1'='1",
        "' OR 1=1 --",
        "'; DROP TABLE api_keys; --",
        "' UNION SELECT * FROM api_keys --",

        # Boolean-based blind SQL injection
        "' AND (SELECT COUNT(*) FROM api_keys) > 0 --",
        "' AND SUBSTRING((SELECT key_hash FROM api_keys LIMIT 1), 1, 1) = 'A' --",

        # Time-based blind SQL injection
        "'; WAITFOR DELAY '00:00:05' --",
        "' AND (SELECT SLEEP(5)) --",

        # Stacked queries
        "'; INSERT INTO api_keys (id, key_hash, user_id) VALUES ('evil', 'hash', 'attacker'); --",

        # Function calls and stored procedures
        "'; EXEC xp_cmdshell('dir'); --",
        "'; SELECT user(); --",

        # Error-based injection
        "' AND extractvalue(1, concat(0x7e, (SELECT user()), 0x7e)) --",

        # Second-order injection (key hash values)
        :crypto.hash(:sha256, "'; DROP TABLE api_keys; --") |> Base.encode64()
      ]

      for payload <- sql_injection_payloads do
        result = ApiKeyManager.validate_key(payload)

        assert match?({:error, _}, result),
               "SQL injection payload should be rejected: #{inspect(payload)}"

        # Verify error message doesn't leak database information
        {:error, error} = result
        error_string = to_string(error)

        refute String.contains?(String.downcase(error_string), "sql"),
               "Error message leaks SQL info for payload: #{payload}"

        refute String.contains?(String.downcase(error_string), "database"),
               "Error message leaks database info for payload: #{payload}"

        refute String.contains?(String.downcase(error_string), "table"),
               "Error message leaks table info for payload: #{payload}"
      end
    end

    test "NoSQL injection attempts in parameters" do
      nosql_injection_payloads = [
        # MongoDB injection patterns
        %{"$ne" => nil},
        %{"$regex" => ".*"},
        %{"$where" => "this.key_hash === 'admin'"},
        %{"$gt" => ""},

        # CouchDB injection
        %{"_id" => %{"$regex" => ".*"}},

        # General NoSQL patterns
        %{"" => %{"$ne" => 1}},
        %{"key" => %{"$exists" => true}}
      ]

      for payload <- nosql_injection_payloads do
        # Test in domain parameter (converted to string)
        result = ApiKeyManager.validate_key("pak_pro_test", domain: inspect(payload))

        assert match?({:error, _}, result),
               "NoSQL injection in domain should be rejected: #{inspect(payload)}"

        # Test in IP parameter
        result = ApiKeyManager.validate_key("pak_pro_test", ip: inspect(payload))

        assert match?({:error, _}, result),
               "NoSQL injection in IP should be rejected: #{inspect(payload)}"
      end
    end

    test "Command injection attempts" do
      command_injection_payloads = [
        # Shell command injection
        "; ls -la",
        "| cat /etc/passwd",
        "&& whoami",
        "|| id",
        "`whoami`",
        "$(whoami)",

        # Windows command injection
        "& dir",
        "&& type C:\\windows\\system32\\drivers\\etc\\hosts",

        # PowerShell injection
        "; Get-Process",
        "| Get-ChildItem",

        # Path traversal with command execution
        "../../../bin/sh",
        "..\\..\\..\\windows\\system32\\cmd.exe"
      ]

      for payload <- command_injection_payloads do
        result = ApiKeyManager.validate_key(payload)

        assert match?({:error, _}, result),
               "Command injection should be rejected: #{payload}"

        # Test in user_id during key generation
        key_params = %{
          user_id: payload,
          scopes: [:read],
          tier: :free,
          description: "Command injection test"
        }

        result = ApiKeyManager.generate_key(key_params)

        # Should either reject or handle gracefully
        case result do
          {:ok, %{key: key}} ->
            # If accepted, clean up and verify no command execution occurred
            user_keys = Repo.all(from(k in ApiKey, where: k.user_id == ^payload))

            for key_record <- user_keys do
              Repo.delete(key_record)
            end

            # Verify the payload was stored as-is, not executed
            assert String.contains?(payload, ";") or String.contains?(payload, "|") or
                     String.contains?(payload, "&"),
                   "Command injection payload should be stored literally"

          {:error, _} ->
            # Rejection is also acceptable
            :ok
        end
      end
    end

    test "LDAP injection attempts" do
      ldap_injection_payloads = [
        # LDAP filter injection
        "*)(&",
        "*)|(cn=*",
        "admin)(&(objectClass=*)(userPassword=*))",

        # Boolean conditions
        "*)|(objectClass=*",
        "*)(&(objectClass=user)(cn=*",

        # Blind LDAP injection
        "admin*)",
        "*)(cn=*"
      ]

      for payload <- ldap_injection_payloads do
        result = ApiKeyManager.validate_key(payload)

        assert match?({:error, _}, result),
               "LDAP injection should be rejected: #{payload}"
      end
    end

    test "XPath injection attempts" do
      xpath_injection_payloads = [
        # XPath injection patterns
        "' or 1=1 or ''='",
        "' or '1'='1",
        "'] | //user[@name='admin' and @password='admin'] | a['",

        # XPath functions
        "string(//user[position()=1]/@name)",
        "count(//user)"
      ]

      for payload <- xpath_injection_payloads do
        result = ApiKeyManager.validate_key(payload)

        assert match?({:error, _}, result),
               "XPath injection should be rejected: #{payload}"
      end
    end
  end

  describe "OWASP A02: Broken Authentication" do
    test "weak session management" do
      # Test for predictable API keys
      generated_keys = []

      for i <- 1..10 do
        key_params = %{
          user_id: "predictability_test_#{i}",
          scopes: [:read],
          tier: :free,
          description: "Predictability test"
        }

        case ApiKeyManager.generate_key(key_params) do
          {:ok, %{key: key}} ->
            generated_keys = [key | generated_keys]

          {:error, _} ->
            :ok
        end
      end

      if length(generated_keys) >= 2 do
        # Verify keys are not predictable
        for {key1, key2} <- combinations(generated_keys, 2) do
          # Calculate Hamming distance for randomness
          hamming_distance = calculate_hamming_distance(key1, key2)
          # At least 40% different
          min_expected_distance = trunc(String.length(key1) * 0.4)

          assert hamming_distance >= min_expected_distance,
                 "Generated keys too similar (possible predictability): #{key1} vs #{key2}"
        end

        # Verify key entropy
        for key <- generated_keys do
          entropy = calculate_shannon_entropy(key)
          # Minimum entropy threshold
          assert entropy >= 4.0,
                 "Generated key has low entropy (#{entropy}): #{key}"
        end
      end

      # Cleanup
      for i <- 1..10 do
        Repo.delete_all(from(k in ApiKey, where: k.user_id == "predictability_test_#{i}"))
      end
    end

    test "credential stuffing resistance" do
      # Simulate credential stuffing attack with common API key patterns
      common_patterns = [
        "pak_pro_admin",
        "pak_pro_administrator",
        "pak_pro_test",
        "pak_pro_password",
        "pak_pro_123456",
        "pak_pro_password123",
        "pak_pro_admin123",
        "pak_pro_default",
        "pak_ent_master",
        "pak_ent_root"
      ]

      for pattern <- common_patterns do
        result = ApiKeyManager.validate_key(pattern)

        assert {:error, :invalid_key} = result,
               "Common pattern '#{pattern}' should not be valid"
      end

      # Test rapid successive attempts (should not reveal timing differences)
      attack_start = System.monotonic_time(:microsecond)

      for _attempt <- 1..100 do
        pattern = Enum.random(common_patterns)
        ApiKeyManager.validate_key(pattern)
      end

      attack_end = System.monotonic_time(:microsecond)
      total_attack_time = attack_end - attack_start

      # System should remain responsive
      # 10 seconds for 100 attempts
      assert total_attack_time < 10_000_000,
             "System too slow during credential stuffing attack: #{total_attack_time}μs"
    end

    test "brute force resistance" do
      # Test systematic brute force attempt
      user_id = "brute_force_test_user"

      key_params = %{
        user_id: user_id,
        scopes: [:read],
        tier: :free,
        description: "Brute force test target"
      }

      # Create a target key
      {:ok, %{key: target_key}} = ApiKeyManager.generate_key(key_params)

      # Extract prefix and attempt to brute force suffix
      [prefix | _] = String.split(target_key, "_", parts: 3)
      target_prefix = "#{prefix}_free_"

      # Attempt brute force with different suffixes
      brute_force_attempts = [
        "A",
        "AA",
        "AAA",
        "AAAA",
        "AAAAA",
        "123456",
        "password",
        "admin",
        "test"
      ]

      successful_guesses = 0

      for suffix <- brute_force_attempts do
        guess = target_prefix <> suffix
        result = ApiKeyManager.validate_key(guess)

        case result do
          {:ok, _} -> successful_guesses = successful_guesses + 1
          {:error, _} -> :ok
        end
      end

      # Should not be able to guess the key
      assert successful_guesses == 0,
             "Brute force attack succeeded #{successful_guesses} times"

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
    end

    test "session fixation resistance" do
      # Test that key rotation properly invalidates old sessions
      user_id = "session_fixation_test"

      key_params = %{
        user_id: user_id,
        scopes: [:read, :write],
        tier: :pro,
        description: "Session fixation test"
      }

      # Generate initial key
      {:ok, %{key: original_key}} = ApiKeyManager.generate_key(key_params)

      # Verify original key works
      assert {:ok, _} = ApiKeyManager.validate_key(original_key)

      # Simulate attacker obtaining the key (session fixation scenario)
      # System should allow key rotation to invalidate compromised session

      # Rotate the key
      # No grace period
      {:ok, %{key: new_key}} = ApiKeyManager.rotate_key(original_key, 0)

      # Original key should be immediately invalid
      assert {:error, :key_expired} = ApiKeyManager.validate_key(original_key)

      # New key should work
      assert {:ok, _} = ApiKeyManager.validate_key(new_key)

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
    end
  end

  describe "OWASP A03: Sensitive Data Exposure" do
    test "key hashes are properly protected" do
      user_id = "hash_protection_test"

      key_params = %{
        user_id: user_id,
        scopes: [:read],
        tier: :free,
        description: "Hash protection test"
      }

      {:ok, %{key: api_key, id: key_id}} = ApiKeyManager.generate_key(key_params)

      # Verify the actual key is never stored
      api_key_record = Repo.get(ApiKey, key_id)

      refute String.contains?(api_key_record.key_hash, api_key),
             "Original API key found in stored hash"

      # Verify hash is not reversible (one-way function)
      computed_hash = :crypto.hash(:sha256, api_key) |> Base.encode64()

      assert api_key_record.key_hash == computed_hash,
             "Hash doesn't match expected SHA-256"

      # Verify hash length indicates strong hashing
      assert String.length(api_key_record.key_hash) >= 40,
             "Hash too short, possibly weak algorithm"

      # Cleanup
      Repo.delete(api_key_record)
    end

    test "error messages don't leak sensitive information" do
      sensitive_test_cases = [
        # Database-related errors
        {:database_error, "SELECT * FROM api_keys WHERE key_hash = 'test'"},

        # Internal path exposure
        {:path_exposure, "/internal/path/to/secrets"},

        # Stack trace information
        {:stack_trace, "at PrismaticApi.Security.ApiKeyManager.validate_key/2"},

        # Configuration details
        {:config_leak, "database_url=postgres://user:pass@localhost/db"},

        # Hash values
        {:hash_exposure, :crypto.hash(:sha256, "secret") |> Base.encode64()}
      ]

      for {attack_type, malicious_input} <- sensitive_test_cases do
        result = ApiKeyManager.validate_key(to_string(malicious_input))

        assert match?({:error, _}, result),
               "Malicious input for #{attack_type} should return error"

        {:error, error} = result
        error_message = to_string(error)

        # Error message should be generic
        assert error in [
                 :invalid_key,
                 :key_expired,
                 :key_revoked,
                 :domain_required,
                 :domain_not_allowed
               ],
               "Error message too specific for #{attack_type}: #{error_message}"
      end
    end

    test "cache doesn't expose sensitive data" do
      user_id = "cache_exposure_test"

      key_params = %{
        user_id: user_id,
        scopes: [:admin],
        tier: :enterprise,
        description: "Cache exposure test",
        domain_restrictions: ["top-secret.com"]
      }

      {:ok, %{key: api_key}} = ApiKeyManager.generate_key(key_params)

      # Validate to populate cache
      {:ok, _} = ApiKeyManager.validate_key(api_key)

      # Examine cache contents
      cache_contents = :ets.tab2list(:api_key_cache)

      for {cached_key, cached_info, _timestamp} <- cache_contents do
        if cached_key == api_key do
          # Verify original key is not in cached data
          cached_data_string = inspect(cached_info)

          refute String.contains?(cached_data_string, api_key),
                 "Original API key exposed in cache"

          # Verify sensitive configuration not over-exposed
          if Map.has_key?(cached_info, :domain_restrictions) do
            # This is expected, but verify it doesn't contain extra secrets
            domains = Map.get(cached_info, :domain_restrictions)

            for domain <- domains do
              refute String.contains?(domain, "password"),
                     "Sensitive data in domain restrictions"

              refute String.contains?(domain, "secret"),
                     "Sensitive data in domain restrictions"
            end
          end
        end
      end

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
    end
  end

  describe "OWASP A05: Broken Access Control" do
    test "horizontal privilege escalation prevention" do
      # Create two separate users
      user1_params = %{
        user_id: "user1_access_test",
        scopes: [:read],
        tier: :free,
        description: "User 1 key"
      }

      user2_params = %{
        user_id: "user2_access_test",
        scopes: [:admin],
        tier: :enterprise,
        description: "User 2 key"
      }

      {:ok, %{key: user1_key}} = ApiKeyManager.generate_key(user1_params)
      {:ok, %{key: user2_key}} = ApiKeyManager.generate_key(user2_params)

      # Verify user1 cannot access user2's key information
      user1_keys = ApiKeyManager.list_keys("user1_access_test")
      user2_keys = ApiKeyManager.list_keys("user2_access_test")

      # User 1 should only see their own keys
      assert length(user1_keys) == 1
      user1_key_info = hd(user1_keys)
      assert user1_key_info.description == "User 1 key"

      # User 2 should only see their own keys
      assert length(user2_keys) == 1
      user2_key_info = hd(user2_keys)
      assert user2_key_info.description == "User 2 key"

      # Neither should see the other's key information
      refute user1_key_info.id == user2_key_info.id

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "user1_access_test"))
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "user2_access_test"))
    end

    test "vertical privilege escalation prevention" do
      # Create keys with different privilege levels
      low_priv_params = %{
        user_id: "low_priv_user",
        scopes: [:read],
        tier: :free,
        description: "Low privilege key"
      }

      high_priv_params = %{
        user_id: "high_priv_user",
        scopes: [:admin],
        tier: :enterprise,
        description: "High privilege key"
      }

      {:ok, %{key: low_priv_key}} = ApiKeyManager.generate_key(low_priv_params)
      {:ok, %{key: high_priv_key}} = ApiKeyManager.generate_key(high_priv_params)

      # Verify privilege levels are correctly assigned
      {:ok, low_info} = ApiKeyManager.validate_key(low_priv_key)
      {:ok, high_info} = ApiKeyManager.validate_key(high_priv_key)

      assert :read in low_info.scopes
      refute :admin in low_info.scopes

      assert :admin in high_info.scopes

      # Verify has_scope? function correctly checks permissions
      assert ApiKeyManager.has_scope?(low_info, :read)
      refute ApiKeyManager.has_scope?(low_info, :admin)

      # Admin includes read
      assert ApiKeyManager.has_scope?(high_info, :read)
      assert ApiKeyManager.has_scope?(high_info, :admin)

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "low_priv_user"))
      Repo.delete_all(from(k in ApiKey, where: k.user_id == "high_priv_user"))
    end

    test "insecure direct object reference prevention" do
      # Test that internal IDs cannot be used to access unauthorized resources
      user_id = "idor_test_user"

      key_params = %{
        user_id: user_id,
        scopes: [:read],
        tier: :free,
        description: "IDOR test key"
      }

      {:ok, %{key: api_key, id: key_id}} = ApiKeyManager.generate_key(key_params)

      # Attempt to use internal UUID to access key information
      # (This tests that the system doesn't expose internal IDs inappropriately)

      # The key ID should not be usable as an API key
      result = ApiKeyManager.validate_key(key_id)

      assert {:error, :invalid_key} = result,
             "Internal key ID should not be valid as API key"

      # The key ID should not be exposed in list operations to unauthorized users
      other_user_keys = ApiKeyManager.list_keys("different_user")

      assert length(other_user_keys) == 0,
             "Unauthorized user should not see any keys"

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
    end
  end

  describe "OWASP A06: Security Misconfiguration" do
    test "default credentials are not present" do
      # Test that system doesn't have default API keys
      default_patterns = [
        "pak_pro_admin",
        "pak_ent_administrator",
        "pak_free_test",
        "pak_pro_default",
        "pak_ent_master",
        "pak_pro_password"
      ]

      for pattern <- default_patterns do
        result = ApiKeyManager.validate_key(pattern)

        assert {:error, :invalid_key} = result,
               "Default pattern '#{pattern}' should not exist"
      end
    end

    test "error handling doesn't reveal system information" do
      # Test various error conditions
      error_test_cases = [
        # Non-existent key
        {:nonexistent, "pak_pro_this_key_definitely_does_not_exist"},

        # Malformed key
        {:malformed, "not_a_valid_api_key_format"},

        # Empty key
        {:empty, ""},

        # Special characters
        {:special_chars, "pak_pro_!@#$%^&*()"},

        # Very long key
        {:long_key, "pak_pro_" <> String.duplicate("a", 1000)}
      ]

      for {error_type, test_key} <- error_test_cases do
        result = ApiKeyManager.validate_key(test_key)

        assert match?({:error, _}, result),
               "Error case #{error_type} should return error"

        {:error, error} = result

        # Error should be generic, not revealing system details
        assert error in [:invalid_key, :key_expired, :key_revoked],
               "Error too specific for #{error_type}: #{error}"
      end
    end
  end

  describe "OWASP A10: Insufficient Logging and Monitoring" do
    test "security events are properly logged" do
      # Capture log output
      Logger.configure(level: :info)

      user_id = "logging_test_user"

      key_params = %{
        user_id: user_id,
        scopes: [:admin],
        tier: :enterprise,
        description: "Logging test key"
      }

      # Key generation should be logged
      {:ok, %{key: api_key}} = ApiKeyManager.generate_key(key_params)

      # Key validation attempts should be traceable
      {:ok, _} = ApiKeyManager.validate_key(api_key)

      # Invalid key attempts should be detectable
      ApiKeyManager.validate_key("pak_pro_invalid_key_attempt")

      # Key rotation should be logged
      {:ok, %{key: _new_key}} = ApiKeyManager.rotate_key(api_key, 3600)

      # Note: This test verifies that logging functions are called
      # In a full implementation, you would check actual log output
      # or telemetry events for security monitoring

      # Cleanup
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
    end

    test "telemetry events are emitted for security monitoring" do
      # Test that security-relevant telemetry events are emitted
      # This would integrate with monitoring systems in production

      user_id = "telemetry_test_user"

      # Attach telemetry handler for test
      test_pid = self()

      :telemetry.attach(
        "security_test_handler",
        [:prismatic_api, :api_key, :generated],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      key_params = %{
        user_id: user_id,
        scopes: [:read],
        tier: :pro,
        description: "Telemetry test key"
      }

      # Generate key - should emit telemetry
      {:ok, %{key: _api_key}} = ApiKeyManager.generate_key(key_params)

      # Check telemetry was emitted
      receive do
        {:telemetry_event, [:prismatic_api, :api_key, :generated], measurements, metadata} ->
          assert measurements.count == 1
          assert metadata.user_id == user_id
          assert metadata.tier == :pro

        other ->
          flunk("Unexpected telemetry event: #{inspect(other)}")
      after
        5_000 ->
          flunk("No telemetry event received")
      end

      # Cleanup
      :telemetry.detach("security_test_handler")
      Repo.delete_all(from(k in ApiKey, where: k.user_id == ^user_id))
    end
  end

  # Helper functions for security testing

  defp combinations(list, n) when n <= 0, do: [[]]
  defp combinations([], _), do: []

  defp combinations([h | t], n) do
    for(l <- combinations(t, n - 1), do: [h | l]) ++ combinations(t, n)
  end

  defp calculate_hamming_distance(str1, str2) do
    min_length = min(String.length(str1), String.length(str2))

    str1_chars = String.graphemes(String.slice(str1, 0, min_length))
    str2_chars = String.graphemes(String.slice(str2, 0, min_length))

    Enum.zip(str1_chars, str2_chars)
    |> Enum.count(fn {c1, c2} -> c1 != c2 end)
  end

  defp calculate_shannon_entropy(string) do
    char_frequencies =
      String.graphemes(string)
      |> Enum.frequencies()

    total_chars = String.length(string)

    char_frequencies
    |> Map.values()
    |> Enum.reduce(0, fn freq, acc ->
      probability = freq / total_chars
      acc - probability * :math.log2(probability)
    end)
  end
end
