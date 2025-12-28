# Social Vault Benchmarks
#
# Comprehensive benchmark suite for SocialVault functionality following 3NL approach:
# - L1 (Logic): Credential storage, key management, access control
# - L2 (Neural): Encryption patterns, rotation strategies, threat detection
# - L3 (Linguistic): Audit logging, policy parsing, configuration DSL
#
# Run with: mix run apps/social_vault/bench/social_vault_bench.exs
#
# Requirements: {:benchee, "~> 1.0"} in mix.exs

# =============================================================================
# Mock/Helper Modules for Self-Contained Benchmarks
# =============================================================================

defmodule SocialVaultBench.Helpers do
  @moduledoc """
  Helper functions for generating vault-related test data.
  """

  @platforms [:twitter, :facebook, :linkedin, :instagram, :tiktok, :youtube, :github]
  @credential_types [:oauth2, :api_key, :password, :session_cookie, :bearer_token]
  @statuses [:active, :expired, :revoked, :invalid, :rotation_required]
  @access_levels [:read, :write, :admin, :rotate]
  @audit_actions [:access, :create, :update, :delete, :rotate, :revoke]

  def random_string(length \\ 32) do
    :crypto.strong_rand_bytes(length) |> Base.url_encode64() |> binary_part(0, length)
  end

  def random_bytes(length \\ 32), do: :crypto.strong_rand_bytes(length)
  def random_platform, do: Enum.random(@platforms)
  def random_credential_type, do: Enum.random(@credential_types)
  def random_status, do: Enum.random(@statuses)
  def random_access_level, do: Enum.random(@access_levels)
  def random_audit_action, do: Enum.random(@audit_actions)

  def generate_credential_id, do: "cred_#{random_string(16)}"
  def generate_user_id, do: "user_#{random_string(12)}"
  def generate_session_id, do: "sess_#{random_string(20)}"

  def generate_credential(opts \\ []) do
    type = opts[:type] || random_credential_type()

    base = %{
      id: opts[:id] || generate_credential_id(),
      platform: opts[:platform] || random_platform(),
      account_identifier: opts[:account_identifier] || "user@#{random_string(8)}.com",
      credential_type: type,
      status: opts[:status] || :active,
      created_at: opts[:created_at] || DateTime.utc_now() |> DateTime.add(-:rand.uniform(86400 * 30), :second),
      updated_at: opts[:updated_at] || DateTime.utc_now(),
      last_used_at: opts[:last_used_at],
      rotation_required_at: opts[:rotation_required_at],
      metadata: opts[:metadata] || %{}
    }

    case type do
      :oauth2 ->
        Map.merge(base, %{
          access_token: random_string(64),
          refresh_token: random_string(64),
          token_expires_at: DateTime.utc_now() |> DateTime.add(3600, :second)
        })

      :api_key ->
        Map.merge(base, %{
          api_key: random_string(48),
          api_secret: random_string(48)
        })

      :password ->
        Map.merge(base, %{
          username: "user_#{random_string(8)}",
          password: random_string(24)
        })

      :bearer_token ->
        Map.merge(base, %{
          access_token: random_string(128)
        })

      _ ->
        Map.merge(base, %{
          session_data: random_string(256)
        })
    end
  end

  def generate_audit_entry(opts \\ []) do
    %{
      id: opts[:id] || "audit_#{random_string(16)}",
      credential_id: opts[:credential_id] || generate_credential_id(),
      user_id: opts[:user_id] || generate_user_id(),
      session_id: opts[:session_id] || generate_session_id(),
      action: opts[:action] || random_audit_action(),
      timestamp: opts[:timestamp] || DateTime.utc_now(),
      ip_address: opts[:ip_address] || generate_ip_address(),
      user_agent: opts[:user_agent] || "Mozilla/5.0 (Benchmark)",
      success: opts[:success] || Enum.random([true, true, true, false]),
      error_message: opts[:error_message],
      metadata: opts[:metadata] || %{source: "benchmark"}
    }
  end

  def generate_access_policy(opts \\ []) do
    %{
      id: opts[:id] || "policy_#{random_string(12)}",
      name: opts[:name] || "Policy #{random_string(6)}",
      platform: opts[:platform] || random_platform(),
      allowed_actions: opts[:allowed_actions] || Enum.take_random(@access_levels, :rand.uniform(4)),
      conditions: opts[:conditions] || generate_policy_conditions(),
      priority: opts[:priority] || :rand.uniform(100),
      enabled: opts[:enabled] || true,
      created_at: DateTime.utc_now()
    }
  end

  def generate_policy_conditions do
    %{
      time_restrictions: %{
        start_hour: :rand.uniform(24) - 1,
        end_hour: :rand.uniform(24) - 1,
        allowed_days: Enum.take_random(~w(mon tue wed thu fri sat sun), :rand.uniform(7))
      },
      ip_whitelist: Enum.map(1..3, fn _ -> generate_ip_address() end),
      max_requests_per_hour: :rand.uniform(1000),
      require_mfa: Enum.random([true, false])
    }
  end

  def generate_ip_address do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  def generate_encryption_key(bits \\ 256) do
    :crypto.strong_rand_bytes(div(bits, 8))
  end

  def generate_credentials(count), do: Enum.map(1..count, fn _ -> generate_credential() end)
  def generate_audit_entries(count), do: Enum.map(1..count, fn _ -> generate_audit_entry() end)
  def generate_access_policies(count), do: Enum.map(1..count, fn _ -> generate_access_policy() end)
end

defmodule SocialVaultBench.Encryption do
  @moduledoc """
  Encryption utilities for benchmarking.
  """

  @aes_block_size 16
  @gcm_tag_size 16
  @gcm_iv_size 12

  def generate_key(bits \\ 256), do: :crypto.strong_rand_bytes(div(bits, 8))
  def generate_iv, do: :crypto.strong_rand_bytes(@gcm_iv_size)
  def generate_nonce, do: :crypto.strong_rand_bytes(@gcm_iv_size)

  def encrypt_aes_gcm(plaintext, key) when byte_size(key) == 32 do
    iv = generate_iv()
    aad = "social_vault_v1"

    {ciphertext, tag} = :crypto.crypto_one_time_aead(
      :aes_256_gcm,
      key,
      iv,
      plaintext,
      aad,
      @gcm_tag_size,
      true
    )

    {:ok, iv <> tag <> ciphertext}
  end

  def encrypt_aes_gcm(_, _), do: {:error, :invalid_key_size}

  def decrypt_aes_gcm(encrypted, key) when byte_size(key) == 32 do
    <<iv::binary-size(@gcm_iv_size), tag::binary-size(@gcm_tag_size), ciphertext::binary>> = encrypted
    aad = "social_vault_v1"

    case :crypto.crypto_one_time_aead(
           :aes_256_gcm,
           key,
           iv,
           ciphertext,
           aad,
           tag,
           false
         ) do
      plaintext when is_binary(plaintext) -> {:ok, plaintext}
      :error -> {:error, :decryption_failed}
    end
  end

  def decrypt_aes_gcm(_, _), do: {:error, :invalid_key_size}

  def encrypt_aes_cbc(plaintext, key) when byte_size(key) == 32 do
    iv = :crypto.strong_rand_bytes(@aes_block_size)
    padded = pad_pkcs7(plaintext)

    ciphertext = :crypto.crypto_one_time(:aes_256_cbc, key, iv, padded, true)

    {:ok, iv <> ciphertext}
  end

  def encrypt_aes_cbc(_, _), do: {:error, :invalid_key_size}

  def decrypt_aes_cbc(encrypted, key) when byte_size(key) == 32 do
    <<iv::binary-size(@aes_block_size), ciphertext::binary>> = encrypted

    padded = :crypto.crypto_one_time(:aes_256_cbc, key, iv, ciphertext, false)

    {:ok, unpad_pkcs7(padded)}
  end

  def decrypt_aes_cbc(_, _), do: {:error, :invalid_key_size}

  defp pad_pkcs7(data) do
    padding_size = @aes_block_size - rem(byte_size(data), @aes_block_size)
    padding = :binary.copy(<<padding_size>>, padding_size)
    data <> padding
  end

  defp unpad_pkcs7(data) do
    padding_size = :binary.last(data)
    byte_size = byte_size(data) - padding_size
    :binary.part(data, 0, byte_size)
  end

  def derive_key_pbkdf2(password, salt, iterations \\ 100_000) when is_binary(password) and is_binary(salt) do
    :crypto.pbkdf2_hmac(:sha256, password, salt, iterations, 32)
  end

  def hash_sha256(data), do: :crypto.hash(:sha256, data)
  def hash_sha512(data), do: :crypto.hash(:sha512, data)

  def hmac_sha256(key, data), do: :crypto.mac(:hmac, :sha256, key, data)
  def hmac_sha512(key, data), do: :crypto.mac(:hmac, :sha512, key, data)

  def generate_random_token(length \\ 32) do
    :crypto.strong_rand_bytes(length) |> Base.url_encode64(padding: false)
  end

  def constant_time_compare(a, b) when is_binary(a) and is_binary(b) do
    :crypto.hash_equals(a, b)
  end
end

defmodule SocialVaultBench.KeyManagement do
  @moduledoc """
  Key management utilities for benchmarking.
  """

  defstruct [:id, :key, :algorithm, :version, :created_at, :expires_at, :rotated_from, :status]

  def generate_key_entry(opts \\ []) do
    %__MODULE__{
      id: opts[:id] || "key_#{SocialVaultBench.Helpers.random_string(12)}",
      key: opts[:key] || SocialVaultBench.Encryption.generate_key(),
      algorithm: opts[:algorithm] || :aes_256_gcm,
      version: opts[:version] || 1,
      created_at: opts[:created_at] || DateTime.utc_now(),
      expires_at: opts[:expires_at] || DateTime.utc_now() |> DateTime.add(86400 * 90, :second),
      rotated_from: opts[:rotated_from],
      status: opts[:status] || :active
    }
  end

  def rotate_key(old_key_entry) do
    %__MODULE__{
      id: "key_#{SocialVaultBench.Helpers.random_string(12)}",
      key: SocialVaultBench.Encryption.generate_key(),
      algorithm: old_key_entry.algorithm,
      version: old_key_entry.version + 1,
      created_at: DateTime.utc_now(),
      expires_at: DateTime.utc_now() |> DateTime.add(86400 * 90, :second),
      rotated_from: old_key_entry.id,
      status: :active
    }
  end

  def is_expired?(%{expires_at: nil}), do: false

  def is_expired?(%{expires_at: expires_at}) do
    DateTime.compare(expires_at, DateTime.utc_now()) == :lt
  end

  def days_until_expiry(%{expires_at: nil}), do: :never

  def days_until_expiry(%{expires_at: expires_at}) do
    diff = DateTime.diff(expires_at, DateTime.utc_now(), :second)
    div(diff, 86400)
  end

  def should_rotate?(%{expires_at: nil}), do: false

  def should_rotate?(%{expires_at: expires_at}) do
    days_until_expiry(%{expires_at: expires_at}) < 30
  end
end

defmodule SocialVaultBench.CredentialStore do
  @moduledoc """
  In-memory credential store for benchmarking.
  """

  def new, do: %{}

  def put(store, credential) do
    key = {credential[:platform], credential[:account_identifier]}
    Map.put(store, key, credential)
  end

  def get(store, platform, account_identifier) do
    Map.get(store, {platform, account_identifier})
  end

  def delete(store, platform, account_identifier) do
    Map.delete(store, {platform, account_identifier})
  end

  def list_by_platform(store, platform) do
    store
    |> Enum.filter(fn {{p, _}, _} -> p == platform end)
    |> Enum.map(fn {_, cred} -> cred end)
  end

  def list_by_status(store, status) do
    store
    |> Enum.filter(fn {_, cred} -> cred[:status] == status end)
    |> Enum.map(fn {_, cred} -> cred end)
  end

  def count(store), do: map_size(store)

  def count_by_platform(store) do
    store
    |> Enum.group_by(fn {{platform, _}, _} -> platform end)
    |> Enum.map(fn {platform, creds} -> {platform, length(creds)} end)
    |> Map.new()
  end

  def find_expiring(store, hours) do
    threshold = DateTime.utc_now() |> DateTime.add(hours * 3600, :second)

    store
    |> Enum.filter(fn {_, cred} ->
      case cred[:token_expires_at] do
        nil -> false
        expires -> DateTime.compare(expires, threshold) == :lt
      end
    end)
    |> Enum.map(fn {_, cred} -> cred end)
  end

  def update(store, platform, account_identifier, updates) do
    key = {platform, account_identifier}

    case Map.get(store, key) do
      nil -> {:error, :not_found}
      cred -> {:ok, Map.put(store, key, Map.merge(cred, updates))}
    end
  end

  def bulk_put(store, credentials) do
    Enum.reduce(credentials, store, &put(&2, &1))
  end
end

defmodule SocialVaultBench.AccessControl do
  @moduledoc """
  Access control and policy evaluation utilities.
  """

  def check_access(policies, request) do
    applicable_policies =
      policies
      |> Enum.filter(&policy_applies?(&1, request))
      |> Enum.sort_by(& &1[:priority], :desc)

    case applicable_policies do
      [] -> {:deny, :no_matching_policy}
      [policy | _] -> evaluate_policy(policy, request)
    end
  end

  defp policy_applies?(policy, request) do
    policy[:enabled] &&
      (policy[:platform] == :any || policy[:platform] == request[:platform]) &&
      request[:action] in policy[:allowed_actions]
  end

  defp evaluate_policy(policy, request) do
    conditions = policy[:conditions] || %{}

    with :ok <- check_time_restrictions(conditions[:time_restrictions], request),
         :ok <- check_ip_whitelist(conditions[:ip_whitelist], request),
         :ok <- check_rate_limit(conditions[:max_requests_per_hour], request) do
      {:allow, policy[:id]}
    else
      {:error, reason} -> {:deny, reason}
    end
  end

  defp check_time_restrictions(nil, _), do: :ok

  defp check_time_restrictions(restrictions, _request) do
    now = DateTime.utc_now()
    current_hour = now.hour
    current_day = now |> DateTime.to_date() |> Date.day_of_week() |> day_name()

    hour_ok =
      current_hour >= restrictions[:start_hour] && current_hour <= restrictions[:end_hour]

    day_ok = current_day in (restrictions[:allowed_days] || [])

    if hour_ok && day_ok, do: :ok, else: {:error, :time_restricted}
  end

  defp day_name(1), do: "mon"
  defp day_name(2), do: "tue"
  defp day_name(3), do: "wed"
  defp day_name(4), do: "thu"
  defp day_name(5), do: "fri"
  defp day_name(6), do: "sat"
  defp day_name(7), do: "sun"

  defp check_ip_whitelist(nil, _), do: :ok
  defp check_ip_whitelist([], _), do: :ok

  defp check_ip_whitelist(whitelist, request) do
    if request[:ip_address] in whitelist do
      :ok
    else
      {:error, :ip_not_whitelisted}
    end
  end

  defp check_rate_limit(nil, _), do: :ok

  defp check_rate_limit(max_requests, request) do
    current_requests = request[:current_request_count] || 0

    if current_requests < max_requests do
      :ok
    else
      {:error, :rate_limit_exceeded}
    end
  end

  def generate_access_token(credential_id, user_id, ttl_seconds \\ 3600) do
    now = DateTime.utc_now()
    expires_at = DateTime.add(now, ttl_seconds, :second)

    token_data = %{
      credential_id: credential_id,
      user_id: user_id,
      issued_at: now,
      expires_at: expires_at,
      nonce: SocialVaultBench.Helpers.random_string(16)
    }

    token = token_data |> :erlang.term_to_binary() |> Base.url_encode64()

    {token, token_data}
  end

  def validate_token(token) do
    case Base.url_decode64(token) do
      {:ok, binary} ->
        token_data = :erlang.binary_to_term(binary)

        if DateTime.compare(token_data[:expires_at], DateTime.utc_now()) == :gt do
          {:ok, token_data}
        else
          {:error, :token_expired}
        end

      :error ->
        {:error, :invalid_token}
    end
  end
end

defmodule SocialVaultBench.AuditLog do
  @moduledoc """
  Audit logging utilities for benchmarking.
  """

  def new, do: []

  def log(audit_log, entry) do
    [entry | audit_log]
  end

  def query_by_credential(audit_log, credential_id) do
    Enum.filter(audit_log, &(&1[:credential_id] == credential_id))
  end

  def query_by_user(audit_log, user_id) do
    Enum.filter(audit_log, &(&1[:user_id] == user_id))
  end

  def query_by_action(audit_log, action) do
    Enum.filter(audit_log, &(&1[:action] == action))
  end

  def query_by_time_range(audit_log, start_time, end_time) do
    Enum.filter(audit_log, fn entry ->
      DateTime.compare(entry[:timestamp], start_time) != :lt &&
        DateTime.compare(entry[:timestamp], end_time) != :gt
    end)
  end

  def query_failures(audit_log) do
    Enum.filter(audit_log, &(&1[:success] == false))
  end

  def count_by_action(audit_log) do
    audit_log
    |> Enum.group_by(& &1[:action])
    |> Enum.map(fn {action, entries} -> {action, length(entries)} end)
    |> Map.new()
  end

  def count_by_user(audit_log) do
    audit_log
    |> Enum.group_by(& &1[:user_id])
    |> Enum.map(fn {user, entries} -> {user, length(entries)} end)
    |> Map.new()
  end

  def analyze_patterns(audit_log) do
    %{
      total_entries: length(audit_log),
      failure_rate: calculate_failure_rate(audit_log),
      actions_breakdown: count_by_action(audit_log),
      users_breakdown: count_by_user(audit_log),
      peak_hours: find_peak_hours(audit_log)
    }
  end

  defp calculate_failure_rate([]), do: 0.0

  defp calculate_failure_rate(audit_log) do
    failures = Enum.count(audit_log, &(&1[:success] == false))
    failures / length(audit_log) * 100
  end

  defp find_peak_hours(audit_log) do
    audit_log
    |> Enum.group_by(fn entry -> entry[:timestamp].hour end)
    |> Enum.map(fn {hour, entries} -> {hour, length(entries)} end)
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(3)
  end
end

defmodule SocialVaultBench.RotationScheduler do
  @moduledoc """
  Credential rotation scheduling utilities.
  """

  @rotation_intervals %{
    oauth2: 24 * 3600,
    api_key: 90 * 24 * 3600,
    password: 30 * 24 * 3600,
    bearer_token: 1 * 3600,
    session_cookie: 12 * 3600
  }

  def get_rotation_interval(credential_type) do
    Map.get(@rotation_intervals, credential_type, 24 * 3600)
  end

  def should_rotate?(credential) do
    case credential[:rotation_required_at] do
      nil ->
        interval = get_rotation_interval(credential[:credential_type])
        last_rotation = credential[:updated_at] || credential[:created_at]
        next_rotation = DateTime.add(last_rotation, interval, :second)
        DateTime.compare(next_rotation, DateTime.utc_now()) == :lt

      rotation_time ->
        DateTime.compare(rotation_time, DateTime.utc_now()) == :lt
    end
  end

  def schedule_rotation(credential, at \\ nil) do
    rotation_time =
      at ||
        DateTime.utc_now()
        |> DateTime.add(get_rotation_interval(credential[:credential_type]), :second)

    Map.put(credential, :rotation_required_at, rotation_time)
  end

  def find_due_rotations(credentials) do
    Enum.filter(credentials, &should_rotate?/1)
  end

  def prioritize_rotations(credentials) do
    credentials
    |> Enum.filter(&should_rotate?/1)
    |> Enum.sort_by(fn cred ->
      case cred[:rotation_required_at] do
        nil -> DateTime.utc_now()
        time -> time
      end
    end)
  end

  def calculate_rotation_stats(credentials) do
    due = find_due_rotations(credentials)

    %{
      total_credentials: length(credentials),
      due_for_rotation: length(due),
      rotation_rate: length(due) / max(length(credentials), 1) * 100,
      by_type:
        credentials
        |> Enum.group_by(& &1[:credential_type])
        |> Enum.map(fn {type, creds} ->
          due_count = Enum.count(creds, &should_rotate?/1)
          {type, %{total: length(creds), due: due_count}}
        end)
        |> Map.new()
    }
  end
end

defmodule SocialVaultBench.ThreatDetection do
  @moduledoc """
  Threat detection and anomaly detection utilities.
  """

  @suspicious_patterns [
    :multiple_failed_attempts,
    :unusual_access_time,
    :unknown_ip,
    :rapid_credential_access,
    :bulk_export_attempt
  ]

  def analyze_access_patterns(audit_entries) do
    %{
      failed_attempts: count_failed_attempts(audit_entries),
      access_by_hour: group_by_hour(audit_entries),
      unique_ips: count_unique_ips(audit_entries),
      access_velocity: calculate_access_velocity(audit_entries),
      suspicious_patterns: detect_suspicious_patterns(audit_entries)
    }
  end

  defp count_failed_attempts(entries) do
    Enum.count(entries, &(&1[:success] == false))
  end

  defp group_by_hour(entries) do
    entries
    |> Enum.group_by(fn e -> e[:timestamp].hour end)
    |> Enum.map(fn {hour, e} -> {hour, length(e)} end)
    |> Map.new()
  end

  defp count_unique_ips(entries) do
    entries
    |> Enum.map(& &1[:ip_address])
    |> Enum.uniq()
    |> length()
  end

  defp calculate_access_velocity(entries) when length(entries) < 2, do: 0.0

  defp calculate_access_velocity(entries) do
    sorted = Enum.sort_by(entries, & &1[:timestamp], {:asc, DateTime})
    first = hd(sorted)
    last = List.last(sorted)

    time_span = DateTime.diff(last[:timestamp], first[:timestamp], :second)

    if time_span > 0 do
      length(entries) / time_span * 60
    else
      0.0
    end
  end

  defp detect_suspicious_patterns(entries) do
    patterns = []

    patterns =
      if count_failed_attempts(entries) > 5,
        do: [:multiple_failed_attempts | patterns],
        else: patterns

    patterns =
      if has_unusual_access_times?(entries),
        do: [:unusual_access_time | patterns],
        else: patterns

    patterns =
      if calculate_access_velocity(entries) > 10,
        do: [:rapid_credential_access | patterns],
        else: patterns

    patterns
  end

  defp has_unusual_access_times?(entries) do
    Enum.any?(entries, fn e ->
      hour = e[:timestamp].hour
      hour < 6 || hour > 22
    end)
  end

  def calculate_risk_score(analysis) do
    base_score = 0

    score = base_score + min(analysis[:failed_attempts] * 10, 30)
    score = score + if(:unusual_access_time in (analysis[:suspicious_patterns] || []), do: 20, else: 0)
    score = score + if(:rapid_credential_access in (analysis[:suspicious_patterns] || []), do: 25, else: 0)
    score = score + if(:multiple_failed_attempts in (analysis[:suspicious_patterns] || []), do: 15, else: 0)

    min(score, 100)
  end

  def categorize_risk(score) do
    cond do
      score >= 80 -> :critical
      score >= 60 -> :high
      score >= 40 -> :medium
      score >= 20 -> :low
      true -> :minimal
    end
  end
end

defmodule SocialVaultBench.SecretMasking do
  @moduledoc """
  Secret masking and safe logging utilities.
  """

  @sensitive_fields [:password, :access_token, :refresh_token, :api_key, :api_secret, :session_data]

  def mask_credential(credential) when is_map(credential) do
    Enum.reduce(@sensitive_fields, credential, fn field, acc ->
      case Map.get(acc, field) do
        nil -> acc
        value when is_binary(value) -> Map.put(acc, field, mask_value(value))
        _ -> acc
      end
    end)
  end

  def mask_value(value) when is_binary(value) do
    len = byte_size(value)

    cond do
      len <= 4 -> "****"
      len <= 8 -> String.slice(value, 0, 2) <> "****"
      true -> String.slice(value, 0, 4) <> "****" <> String.slice(value, -4, 4)
    end
  end

  def mask_value(value), do: value

  def safe_log_entry(entry) when is_map(entry) do
    entry
    |> mask_sensitive_data()
    |> truncate_large_values()
  end

  defp mask_sensitive_data(data) when is_map(data) do
    Enum.reduce(data, %{}, fn {key, value}, acc ->
      masked_value =
        cond do
          key in @sensitive_fields -> mask_value(value)
          is_map(value) -> mask_sensitive_data(value)
          true -> value
        end

      Map.put(acc, key, masked_value)
    end)
  end

  defp truncate_large_values(data) when is_map(data) do
    Enum.reduce(data, %{}, fn {key, value}, acc ->
      truncated =
        case value do
          v when is_binary(v) and byte_size(v) > 1000 ->
            String.slice(v, 0, 1000) <> "...[truncated]"

          v when is_list(v) and length(v) > 100 ->
            Enum.take(v, 100) ++ ["...[truncated]"]

          v ->
            v
        end

      Map.put(acc, key, truncated)
    end)
  end

  def batch_mask_credentials(credentials) when is_list(credentials) do
    Enum.map(credentials, &mask_credential/1)
  end
end

# =============================================================================
# Benchmark Suites
# =============================================================================

alias SocialVaultBench.{
  Helpers,
  Encryption,
  KeyManagement,
  CredentialStore,
  AccessControl,
  AuditLog,
  RotationScheduler,
  ThreatDetection,
  SecretMasking
}

# Pre-generate test data
small_credentials = Helpers.generate_credentials(100)
medium_credentials = Helpers.generate_credentials(1000)
large_credentials = Helpers.generate_credentials(10_000)

small_audit = Helpers.generate_audit_entries(100)
medium_audit = Helpers.generate_audit_entries(1000)
large_audit = Helpers.generate_audit_entries(10_000)

small_policies = Helpers.generate_access_policies(10)
medium_policies = Helpers.generate_access_policies(100)

sample_key = Encryption.generate_key()
sample_plaintext_short = "short secret"
sample_plaintext_medium = String.duplicate("medium length secret data ", 10)
sample_plaintext_long = String.duplicate("long secret data for encryption benchmarking ", 100)

encrypted_short = elem(Encryption.encrypt_aes_gcm(sample_plaintext_short, sample_key), 1)
encrypted_medium = elem(Encryption.encrypt_aes_gcm(sample_plaintext_medium, sample_key), 1)
encrypted_long = elem(Encryption.encrypt_aes_gcm(sample_plaintext_long, sample_key), 1)

sample_password = "SecureP@ssw0rd123!"
sample_salt = :crypto.strong_rand_bytes(16)

pre_populated_store = CredentialStore.bulk_put(CredentialStore.new(), small_credentials)

sample_request = %{
  platform: :twitter,
  action: :read,
  ip_address: (hd(small_policies))[:conditions][:ip_whitelist] |> hd(),
  current_request_count: 50
}

key_entry = KeyManagement.generate_key_entry()

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("SOCIAL VAULT BENCHMARK SUITE")
IO.puts("Following 3NL Approach: Logic | Neural | Linguistic")
IO.puts(String.duplicate("=", 80) <> "\n")

# =============================================================================
# Suite 1: AES-GCM Encryption (L1/L2 - Logic/Neural)
# =============================================================================

Benchee.run(
  %{
    "social_vault/Encryption.generate_key/256" => fn -> Encryption.generate_key(256) end,
    "social_vault/Encryption.generate_iv/default" => fn -> Encryption.generate_iv() end,
    "social_vault/Encryption.encrypt_aes_gcm/short" => fn -> Encryption.encrypt_aes_gcm(sample_plaintext_short, sample_key) end,
    "social_vault/Encryption.encrypt_aes_gcm/medium" => fn -> Encryption.encrypt_aes_gcm(sample_plaintext_medium, sample_key) end,
    "social_vault/Encryption.encrypt_aes_gcm/long" => fn -> Encryption.encrypt_aes_gcm(sample_plaintext_long, sample_key) end,
    "social_vault/Encryption.decrypt_aes_gcm/short" => fn -> Encryption.decrypt_aes_gcm(encrypted_short, sample_key) end,
    "social_vault/Encryption.decrypt_aes_gcm/medium" => fn -> Encryption.decrypt_aes_gcm(encrypted_medium, sample_key) end,
    "social_vault/Encryption.decrypt_aes_gcm/long" => fn -> Encryption.decrypt_aes_gcm(encrypted_long, sample_key) end,
    "social_vault/Encryption.encrypt_decrypt/cycle" => fn ->
      {:ok, enc} = Encryption.encrypt_aes_gcm(sample_plaintext_medium, sample_key)
      Encryption.decrypt_aes_gcm(enc, sample_key)
    end
  },
  title: "Suite 1: AES-GCM Encryption (L1/L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 2: Key Derivation and Hashing (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_vault/Encryption.derive_key_pbkdf2/1000_iterations" => fn ->
      Encryption.derive_key_pbkdf2(sample_password, sample_salt, 1000)
    end,
    "social_vault/Encryption.derive_key_pbkdf2/10000_iterations" => fn ->
      Encryption.derive_key_pbkdf2(sample_password, sample_salt, 10_000)
    end,
    "social_vault/Encryption.derive_key_pbkdf2/100000_iterations" => fn ->
      Encryption.derive_key_pbkdf2(sample_password, sample_salt, 100_000)
    end,
    "social_vault/Encryption.hash_sha256/default" => fn -> Encryption.hash_sha256(sample_plaintext_medium) end,
    "social_vault/Encryption.hash_sha512/default" => fn -> Encryption.hash_sha512(sample_plaintext_medium) end,
    "social_vault/Encryption.hmac_sha256/default" => fn -> Encryption.hmac_sha256(sample_key, sample_plaintext_medium) end,
    "social_vault/Encryption.hmac_sha512/default" => fn -> Encryption.hmac_sha512(sample_key, sample_plaintext_medium) end,
    "social_vault/Encryption.generate_random_token/64" => fn -> Encryption.generate_random_token(64) end,
    "social_vault/Encryption.constant_time_compare/default" => fn ->
      a = Encryption.hash_sha256("test1")
      b = Encryption.hash_sha256("test1")
      Encryption.constant_time_compare(a, b)
    end
  },
  title: "Suite 2: Key Derivation and Hashing (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 3: Key Management (L1/L2 - Logic/Neural)
# =============================================================================

Benchee.run(
  %{
    "social_vault/KeyManagement.generate_key_entry/default" => fn -> KeyManagement.generate_key_entry() end,
    "social_vault/KeyManagement.rotate_key/default" => fn -> KeyManagement.rotate_key(key_entry) end,
    "social_vault/KeyManagement.is_expired/default" => fn -> KeyManagement.is_expired?(key_entry) end,
    "social_vault/KeyManagement.days_until_expiry/default" => fn -> KeyManagement.days_until_expiry(key_entry) end,
    "social_vault/KeyManagement.should_rotate/default" => fn -> KeyManagement.should_rotate?(key_entry) end,
    "social_vault/KeyManagement.generate_key_entry/batch" => fn ->
      Enum.map(1..10, fn _ -> KeyManagement.generate_key_entry() end)
    end,
    "social_vault/KeyManagement.should_rotate/batch" => fn ->
      entries = Enum.map(1..100, fn _ -> KeyManagement.generate_key_entry() end)
      Enum.filter(entries, &KeyManagement.should_rotate?/1)
    end,
    "social_vault/KeyManagement.rotate_key/chain" => fn ->
      Enum.reduce(1..5, key_entry, fn _, current ->
        KeyManagement.rotate_key(current)
      end)
    end
  },
  title: "Suite 3: Key Management (L1/L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 4: Credential Store Operations (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_vault/CredentialStore.put/single" => fn ->
      store = CredentialStore.new()
      cred = Helpers.generate_credential()
      CredentialStore.put(store, cred)
    end,
    "social_vault/CredentialStore.bulk_put/100" => fn ->
      CredentialStore.bulk_put(CredentialStore.new(), small_credentials)
    end,
    "social_vault/CredentialStore.get/default" => fn ->
      cred = hd(small_credentials)
      CredentialStore.get(pre_populated_store, cred[:platform], cred[:account_identifier])
    end,
    "social_vault/CredentialStore.list_by_platform/default" => fn ->
      CredentialStore.list_by_platform(pre_populated_store, :twitter)
    end,
    "social_vault/CredentialStore.list_by_status/default" => fn ->
      CredentialStore.list_by_status(pre_populated_store, :active)
    end,
    "social_vault/CredentialStore.find_expiring/default" => fn ->
      CredentialStore.find_expiring(pre_populated_store, 24)
    end,
    "social_vault/CredentialStore.count_by_platform/default" => fn ->
      CredentialStore.count_by_platform(pre_populated_store)
    end,
    "social_vault/CredentialStore.update/default" => fn ->
      cred = hd(small_credentials)

      CredentialStore.update(
        pre_populated_store,
        cred[:platform],
        cred[:account_identifier],
        %{status: :rotation_required}
      )
    end
  },
  title: "Suite 4: Credential Store Operations (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 5: Access Control (L1/L2 - Logic/Neural)
# =============================================================================

Benchee.run(
  %{
    "social_vault/AccessControl.check_access/simple" => fn ->
      AccessControl.check_access(small_policies, sample_request)
    end,
    "social_vault/AccessControl.check_access/many_policies" => fn ->
      AccessControl.check_access(medium_policies, sample_request)
    end,
    "social_vault/AccessControl.generate_access_token/default" => fn ->
      AccessControl.generate_access_token("cred_123", "user_456")
    end,
    "social_vault/AccessControl.validate_token/default" => fn ->
      {token, _} = AccessControl.generate_access_token("cred_123", "user_456")
      AccessControl.validate_token(token)
    end,
    "social_vault/AccessControl.check_access/batch" => fn ->
      requests =
        Enum.map(1..50, fn _ ->
          %{platform: Helpers.random_platform(), action: Helpers.random_access_level()}
        end)

      Enum.map(requests, &AccessControl.check_access(small_policies, &1))
    end,
    "social_vault/AccessControl.check_access/complex" => fn ->
      request = %{
        platform: :twitter,
        action: :write,
        ip_address: "192.168.1.1",
        current_request_count: 500
      }

      AccessControl.check_access(medium_policies, request)
    end,
    "social_vault/AccessControl.generate_access_token/batch" => fn ->
      Enum.map(1..100, fn i ->
        AccessControl.generate_access_token("cred_#{i}", "user_#{i}")
      end)
    end
  },
  title: "Suite 5: Access Control (L1/L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 6: Audit Logging (L3 - Linguistic)
# =============================================================================

Benchee.run(
  %{
    "social_vault/AuditLog.log/single" => fn ->
      entry = Helpers.generate_audit_entry()
      AuditLog.log([], entry)
    end,
    "social_vault/AuditLog.log/batch_100" => fn ->
      Enum.reduce(small_audit, [], &AuditLog.log(&2, &1))
    end,
    "social_vault/AuditLog.query_by_credential/default" => fn ->
      cred_id = (hd(medium_audit))[:credential_id]
      AuditLog.query_by_credential(medium_audit, cred_id)
    end,
    "social_vault/AuditLog.query_by_user/default" => fn ->
      user_id = (hd(medium_audit))[:user_id]
      AuditLog.query_by_user(medium_audit, user_id)
    end,
    "social_vault/AuditLog.query_by_action/default" => fn ->
      AuditLog.query_by_action(medium_audit, :access)
    end,
    "social_vault/AuditLog.query_failures/default" => fn ->
      AuditLog.query_failures(medium_audit)
    end,
    "social_vault/AuditLog.count_by_action/default" => fn ->
      AuditLog.count_by_action(medium_audit)
    end,
    "social_vault/AuditLog.analyze_patterns/medium" => fn ->
      AuditLog.analyze_patterns(medium_audit)
    end,
    "social_vault/AuditLog.analyze_patterns/large" => fn ->
      AuditLog.analyze_patterns(large_audit)
    end
  },
  title: "Suite 6: Audit Logging (L3)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 7: Rotation Scheduling (L2 - Neural)
# =============================================================================

Benchee.run(
  %{
    "social_vault/RotationScheduler.should_rotate/default" => fn ->
      RotationScheduler.should_rotate?(hd(small_credentials))
    end,
    "social_vault/RotationScheduler.schedule_rotation/default" => fn ->
      RotationScheduler.schedule_rotation(hd(small_credentials))
    end,
    "social_vault/RotationScheduler.find_due_rotations/100" => fn ->
      RotationScheduler.find_due_rotations(small_credentials)
    end,
    "social_vault/RotationScheduler.find_due_rotations/1000" => fn ->
      RotationScheduler.find_due_rotations(medium_credentials)
    end,
    "social_vault/RotationScheduler.prioritize_rotations/default" => fn ->
      RotationScheduler.prioritize_rotations(medium_credentials)
    end,
    "social_vault/RotationScheduler.calculate_rotation_stats/medium" => fn ->
      RotationScheduler.calculate_rotation_stats(medium_credentials)
    end,
    "social_vault/RotationScheduler.schedule_rotation/batch" => fn ->
      Enum.map(small_credentials, &RotationScheduler.schedule_rotation/1)
    end,
    "social_vault/RotationScheduler.calculate_rotation_stats/large" => fn ->
      RotationScheduler.calculate_rotation_stats(large_credentials)
    end
  },
  title: "Suite 7: Rotation Scheduling (L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 8: Threat Detection (L2 - Neural)
# =============================================================================

Benchee.run(
  %{
    "social_vault/ThreatDetection.analyze_access_patterns/100" => fn ->
      ThreatDetection.analyze_access_patterns(small_audit)
    end,
    "social_vault/ThreatDetection.analyze_access_patterns/1000" => fn ->
      ThreatDetection.analyze_access_patterns(medium_audit)
    end,
    "social_vault/ThreatDetection.calculate_risk_score/default" => fn ->
      analysis = ThreatDetection.analyze_access_patterns(small_audit)
      ThreatDetection.calculate_risk_score(analysis)
    end,
    "social_vault/ThreatDetection.categorize_risk/batch" => fn ->
      Enum.map([0, 20, 40, 60, 80, 100], &ThreatDetection.categorize_risk/1)
    end,
    "social_vault/ThreatDetection.full_analysis/default" => fn ->
      analysis = ThreatDetection.analyze_access_patterns(medium_audit)
      score = ThreatDetection.calculate_risk_score(analysis)
      category = ThreatDetection.categorize_risk(score)
      %{analysis: analysis, score: score, category: category}
    end,
    "social_vault/ThreatDetection.analyze_access_patterns/large" => fn ->
      ThreatDetection.analyze_access_patterns(large_audit)
    end,
    "social_vault/ThreatDetection.analyze_access_patterns/parallel" => fn ->
      chunks = Enum.chunk_every(large_audit, 1000)

      chunks
      |> Task.async_stream(&ThreatDetection.analyze_access_patterns/1)
      |> Enum.map(fn {:ok, result} -> result end)
    end
  },
  title: "Suite 8: Threat Detection (L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 9: Secret Masking (L3 - Linguistic)
# =============================================================================

Benchee.run(
  %{
    "social_vault/SecretMasking.mask_credential/single" => fn ->
      SecretMasking.mask_credential(hd(small_credentials))
    end,
    "social_vault/SecretMasking.batch_mask_credentials/100" => fn ->
      SecretMasking.batch_mask_credentials(small_credentials)
    end,
    "social_vault/SecretMasking.batch_mask_credentials/1000" => fn ->
      SecretMasking.batch_mask_credentials(medium_credentials)
    end,
    "social_vault/SecretMasking.mask_value/short" => fn ->
      SecretMasking.mask_value("short")
    end,
    "social_vault/SecretMasking.mask_value/long" => fn ->
      SecretMasking.mask_value(String.duplicate("x", 100))
    end,
    "social_vault/SecretMasking.safe_log_entry/single" => fn ->
      SecretMasking.safe_log_entry(hd(small_credentials))
    end,
    "social_vault/SecretMasking.safe_log_entry/batch" => fn ->
      Enum.map(small_credentials, &SecretMasking.safe_log_entry/1)
    end,
    "social_vault/SecretMasking.mask_credential/parallel" => fn ->
      medium_credentials
      |> Task.async_stream(&SecretMasking.mask_credential/1)
      |> Enum.map(fn {:ok, result} -> result end)
    end
  },
  title: "Suite 9: Secret Masking (L3)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 10: Credential Data Generation (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_vault/Helpers.generate_credential/oauth2" => fn ->
      Helpers.generate_credential(type: :oauth2)
    end,
    "social_vault/Helpers.generate_credential/api_key" => fn ->
      Helpers.generate_credential(type: :api_key)
    end,
    "social_vault/Helpers.generate_credential/password" => fn ->
      Helpers.generate_credential(type: :password)
    end,
    "social_vault/Helpers.generate_credentials/100" => fn ->
      Helpers.generate_credentials(100)
    end,
    "social_vault/Helpers.generate_credentials/1000" => fn ->
      Helpers.generate_credentials(1000)
    end,
    "social_vault/Helpers.generate_audit_entries/100" => fn ->
      Helpers.generate_audit_entries(100)
    end,
    "social_vault/Helpers.generate_access_policies/100" => fn ->
      Helpers.generate_access_policies(100)
    end,
    "social_vault/Helpers.generate_credential/parallel" => fn ->
      1..1000
      |> Task.async_stream(fn _ -> Helpers.generate_credential() end)
      |> Enum.to_list()
    end
  },
  title: "Suite 10: Credential Data Generation (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 11: Large Scale Vault Operations (Stress Test)
# =============================================================================

Benchee.run(
  %{
    "social_vault/Encryption.encrypt_aes_gcm/bulk_100" => fn ->
      Enum.map(small_credentials, fn cred ->
        data = :erlang.term_to_binary(cred)
        Encryption.encrypt_aes_gcm(data, sample_key)
      end)
    end,
    "social_vault/CredentialStore.bulk_put/large" => fn ->
      store = CredentialStore.bulk_put(CredentialStore.new(), medium_credentials)
      CredentialStore.count_by_platform(store)
    end,
    "social_vault/RotationScheduler.find_due_rotations/large" => fn ->
      RotationScheduler.find_due_rotations(large_credentials)
    end,
    "social_vault/AuditLog.query_failures/large" => fn ->
      AuditLog.query_failures(large_audit)
    end,
    "social_vault/Encryption.encrypt_aes_gcm/parallel_1000" => fn ->
      medium_credentials
      |> Task.async_stream(
        fn cred ->
          data = :erlang.term_to_binary(cred)
          Encryption.encrypt_aes_gcm(data, sample_key)
        end,
        max_concurrency: System.schedulers_online()
      )
      |> Enum.to_list()
    end,
    "social_vault/Credential.pipeline/flow" => fn ->
      medium_credentials
      |> Flow.from_enumerable()
      |> Flow.map(&SecretMasking.mask_credential/1)
      |> Flow.map(&RotationScheduler.should_rotate?/1)
      |> Enum.to_list()
    end,
    "social_vault/Pipeline.combined/parallel" => fn ->
      task1 = Task.async(fn -> RotationScheduler.calculate_rotation_stats(medium_credentials) end)
      task2 = Task.async(fn -> AuditLog.analyze_patterns(medium_audit) end)
      task3 = Task.async(fn -> ThreatDetection.analyze_access_patterns(medium_audit) end)

      [Task.await(task1), Task.await(task2), Task.await(task3)]
    end
  },
  title: "Suite 11: Large Scale Vault Operations (Stress Test)",
  memory_time: 2,
  warmup: 1,
  time: 5
)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("BENCHMARK SUITE COMPLETE")
IO.puts(String.duplicate("=", 80) <> "\n")
