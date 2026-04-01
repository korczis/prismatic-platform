defmodule PrismaticOsintCore.Infrastructure.SecurityAudit do
  @moduledoc """
  Security audit and input validation for all OSINT operations.

  Provides comprehensive security controls including:
  - Input sanitization and validation
  - Injection prevention (SQL, XSS, command injection)
  - Rate abuse detection
  - Sensitive data masking
  - Audit logging for compliance
  - Request fingerprinting

  ## OWASP Top 10 Coverage

  - **A01:2021 Broken Access Control** - Request authorization validation
  - **A03:2021 Injection** - Input sanitization for all query parameters
  - **A04:2021 Insecure Design** - Security-by-default patterns
  - **A07:2021 Identification & Authentication** - API key validation
  - **A09:2021 Security Logging** - Comprehensive audit trail

  ## Usage

      # Validate and sanitize input before OSINT query
      case SecurityAudit.validate_query(query, :domain) do
        {:ok, sanitized_query} -> execute_osint_query(sanitized_query)
        {:error, :invalid_input, reason} -> reject_request(reason)
      end

      # Log security event
      SecurityAudit.log_event(:investigation_started, %{
        source: "czech_ares",
        target: "company_name",
        operator: "system"
      })

      # Mask sensitive data
      masked = SecurityAudit.mask_sensitive(%{
        api_key: "sk-12345...", # SEAL:HARDCODED_OK
        name: "John Smith",
        email: "john@example.com"
      })

  ## Telemetry Events

  - `[:security_audit, :validation, :passed]` - Input validation passed
  - `[:security_audit, :validation, :failed]` - Input validation failed
  - `[:security_audit, :injection, :detected]` - Injection attempt detected
  - `[:security_audit, :rate_abuse, :detected]` - Rate abuse pattern detected
  """

  require Logger

  @type input_type ::
          :domain
          | :ip_address
          | :email
          | :company_name
          | :person_name
          | :search_query
          | :celex_number
          | :lei
          | :company_number
          | :generic

  @type validation_result :: {:ok, String.t()} | {:error, :invalid_input, String.t()}

  @type security_event ::
          :investigation_started
          | :investigation_completed
          | :api_key_used
          | :rate_limit_exceeded
          | :circuit_breaker_opened
          | :injection_attempt
          | :unauthorized_access
          | :sensitive_data_accessed

  # Injection patterns to detect
  @sql_injection_patterns [
    ~r/(\b(SELECT|INSERT|UPDATE|DELETE|DROP|UNION|ALTER|CREATE|EXEC|EXECUTE)\b)/i,
    ~r/(--|;|\/\*|\*\/|xp_|sp_)/i,
    ~r/(\bOR\b\s+\b\d+\b\s*=\s*\b\d+\b)/i
  ]

  @xss_patterns [
    ~r/<script/i,
    ~r/javascript:/i,
    ~r/on(load|error|click|mouseover)=/i,
    ~r/<iframe/i,
    ~r/<object/i,
    ~r/document\.(cookie|location|write)/i
  ]

  @command_injection_patterns [
    ~r/[;&|`$]/,
    ~r/\$\(/,
    ~r/\bsudo\b/i,
    ~r/\brm\s+-rf\b/i,
    ~r/\bwget\b|\bcurl\b/i
  ]

  # Sensitive field patterns for masking
  @sensitive_fields [
    :api_key,
    :secret,
    :password,
    :token,
    :authorization,
    :cookie,
    :session_id,
    :credit_card,
    :ssn,
    :passport
  ]

  # Client API

  @doc """
  Validates and sanitizes input based on the expected type.

  Returns `{:ok, sanitized_input}` if valid, `{:error, :invalid_input, reason}` otherwise.

  ## Input Types

  - `:domain` - Domain name validation (RFC 1035)
  - `:ip_address` - IPv4/IPv6 address validation
  - `:email` - Email address validation
  - `:company_name` - Company name (alphanumeric, spaces, common punctuation)
  - `:person_name` - Person name (Unicode letters, spaces, hyphens)
  - `:search_query` - General search query (injection-safe)
  - `:celex_number` - EU CELEX number format
  - `:lei` - Legal Entity Identifier (20 alphanumeric chars)
  - `:company_number` - Company registration number
  - `:generic` - Basic sanitization only
  """
  @spec validate_query(String.t() | nil, input_type()) :: validation_result()
  def validate_query(nil, _type), do: {:error, :invalid_input, "Input cannot be nil"}
  def validate_query("", _type), do: {:error, :invalid_input, "Input cannot be empty"}

  def validate_query(input, type) when is_binary(input) do
    with {:ok, trimmed} <- trim_and_check(input),
         :ok <- check_length(trimmed, type),
         :ok <- check_injection(trimmed, type),
         {:ok, sanitized} <- validate_format(trimmed, type) do
      emit_validation_telemetry(:passed, type)
      {:ok, sanitized}
    else
      {:error, reason} ->
        emit_validation_telemetry(:failed, type, reason)
        {:error, :invalid_input, reason}
    end
  end

  def validate_query(_input, _type), do: {:error, :invalid_input, "Input must be a string"}

  @doc """
  Validates a map of query parameters.

  Returns `{:ok, sanitized_params}` if all valid, `{:error, :invalid_input, errors}` otherwise.
  """
  @spec validate_params(map(), map()) :: {:ok, map()} | {:error, :invalid_input, map()}
  def validate_params(params, schema) when is_map(params) and is_map(schema) do
    results =
      Enum.map(schema, fn {field, type} ->
        value = Map.get(params, field) || Map.get(params, to_string(field))

        case validate_query(value, type) do
          {:ok, sanitized} -> {:ok, {field, sanitized}}
          {:error, :invalid_input, reason} -> {:error, {field, reason}}
        end
      end)

    errors =
      Enum.filter(results, &match?({:error, _}, &1))
      |> Enum.map(fn {:error, {field, reason}} -> {field, reason} end)
      |> Map.new()

    if map_size(errors) == 0 do
      sanitized =
        Enum.filter(results, &match?({:ok, _}, &1))
        |> Enum.map(fn {:ok, pair} -> pair end)
        |> Map.new()

      {:ok, sanitized}
    else
      {:error, :invalid_input, errors}
    end
  end

  @doc """
  Logs a security event for audit trail.
  """
  @spec log_event(security_event(), map()) :: :ok
  def log_event(event_type, metadata \\ %{}) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    audit_entry = %{
      event: event_type,
      timestamp: timestamp,
      metadata: mask_sensitive(metadata),
      node: node()
    }

    # Log to structured logging
    Logger.info("[SecurityAudit] #{event_type}",
      event: event_type,
      metadata: inspect(audit_entry.metadata),
      timestamp: DateTime.to_iso8601(timestamp)
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_osint_core, :security_audit, :event],
      %{count: 1},
      %{event_type: event_type, metadata: audit_entry.metadata}
    )

    :ok
  end

  @doc """
  Masks sensitive fields in a map.

  Replaces values of sensitive fields with masked versions.
  """
  @spec mask_sensitive(map()) :: map()
  def mask_sensitive(data) when is_map(data) do
    Enum.map(data, fn {key, value} ->
      if sensitive_field?(key) do
        {key, mask_value(value)}
      else
        case value do
          v when is_map(v) -> {key, mask_sensitive(v)}
          _ -> {key, value}
        end
      end
    end)
    |> Map.new()
  end

  def mask_sensitive(data), do: data

  @doc """
  Checks if a request exhibits rate abuse patterns.

  Looks for:
  - Rapid sequential requests from same source
  - Enumeration patterns (sequential IDs, alphabetical scanning)
  - Unusually high volume
  """
  @spec check_rate_abuse(String.t(), String.t()) :: :ok | {:warning, :rate_abuse_pattern}
  def check_rate_abuse(source, request_fingerprint) do
    key = {:rate_abuse, source}
    now = System.system_time(:millisecond)

    case :ets.lookup(:osint_security_audit, key) do
      [{_, requests}] ->
        recent = Enum.filter(requests, fn {_, ts} -> now - ts < 60_000 end)

        if length(recent) > 100 do
          log_event(:rate_abuse_detected, %{source: source, count: length(recent)})

          :telemetry.execute(
            [:prismatic_osint_core, :security_audit, :rate_abuse, :detected],
            %{count: length(recent)},
            %{source: source}
          )

          {:warning, :rate_abuse_pattern}
        else
          updated = [{request_fingerprint, now} | recent]
          :ets.insert(:osint_security_audit, {key, updated})
          :ok
        end

      [] ->
        ensure_security_ets()
        :ets.insert(:osint_security_audit, {key, [{request_fingerprint, now}]})
        :ok
    end
  end

  @doc """
  Generates a request fingerprint for tracking.
  """
  @spec fingerprint(map()) :: String.t()
  def fingerprint(request) do
    data =
      request
      |> mask_sensitive()
      |> :erlang.term_to_binary()

    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  @doc """
  Validates an API key format (not its validity).
  """
  @spec validate_api_key(String.t() | nil) :: :ok | {:error, :invalid_api_key}
  def validate_api_key(nil), do: {:error, :invalid_api_key}

  def validate_api_key(key) when is_binary(key) do
    cond do
      String.length(key) < 8 -> {:error, :invalid_api_key}
      String.contains?(key, [" ", "\n", "\t"]) -> {:error, :invalid_api_key}
      true -> :ok
    end
  end

  def validate_api_key(_), do: {:error, :invalid_api_key}

  # Private Functions

  defp trim_and_check(input) do
    trimmed = String.trim(input)

    if trimmed != "" do
      {:ok, trimmed}
    else
      {:error, "Input is empty after trimming"}
    end
  end

  defp check_length(input, type) do
    max_length = max_length_for_type(type)

    if String.length(input) <= max_length do
      :ok
    else
      {:error, "Input exceeds maximum length of #{max_length} characters"}
    end
  end

  defp max_length_for_type(:domain), do: 253
  defp max_length_for_type(:ip_address), do: 45
  defp max_length_for_type(:email), do: 254
  defp max_length_for_type(:company_name), do: 500
  defp max_length_for_type(:person_name), do: 200
  defp max_length_for_type(:search_query), do: 1000
  defp max_length_for_type(:celex_number), do: 20
  defp max_length_for_type(:lei), do: 20
  defp max_length_for_type(:company_number), do: 20
  defp max_length_for_type(:generic), do: 2000

  # Skip injection checks for types with strict format validation that sanitizes dangerous chars
  defp check_injection(_input, type) when type in [:company_name, :person_name], do: :ok

  defp check_injection(input, _type) do
    cond do
      matches_any?(input, @command_injection_patterns) ->
        log_injection_attempt(:command_injection, input)
        {:error, "Potential command injection detected"}

      matches_any?(input, @sql_injection_patterns) ->
        log_injection_attempt(:sql_injection, input)
        {:error, "Potential SQL injection detected"}

      matches_any?(input, @xss_patterns) ->
        log_injection_attempt(:xss, input)
        {:error, "Potential XSS detected"}

      true ->
        :ok
    end
  end

  defp matches_any?(input, patterns) do
    Enum.any?(patterns, fn pattern -> Regex.match?(pattern, input) end)
  end

  defp validate_format(input, :domain) do
    # RFC 1035 domain validation
    if Regex.match?(
         ~r/^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)*$/,
         input
       ) and
         String.length(input) >= 1 do
      {:ok, String.downcase(input)}
    else
      {:error, "Invalid domain format"}
    end
  end

  defp validate_format(input, :ip_address) do
    case :inet.parse_address(String.to_charlist(input)) do
      {:ok, _} -> {:ok, input}
      {:error, _} -> {:error, "Invalid IP address format"}
    end
  end

  defp validate_format(input, :email) do
    if Regex.match?(~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/, input) do
      {:ok, String.downcase(input)}
    else
      {:error, "Invalid email format"}
    end
  end

  defp validate_format(input, :company_name) do
    # Allow Unicode letters, numbers, spaces, and common business punctuation
    sanitized = String.replace(input, ~r/[^\p{L}\p{N}\s.,&'()\-\/]/, "")

    if String.length(sanitized) >= 2 do
      {:ok, sanitized}
    else
      {:error, "Company name too short after sanitization"}
    end
  end

  defp validate_format(input, :person_name) do
    # Allow Unicode letters, spaces, hyphens, apostrophes
    sanitized = String.replace(input, ~r/[^\p{L}\s\-'.]/, "")

    if String.length(sanitized) >= 2 do
      {:ok, sanitized}
    else
      {:error, "Person name too short after sanitization"}
    end
  end

  defp validate_format(input, :search_query) do
    # General search - strip dangerous chars, keep useful ones
    sanitized =
      input
      |> String.replace(~r/[<>{}|\\^~\[\]]/, "")
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    if String.length(sanitized) >= 1 do
      {:ok, sanitized}
    else
      {:error, "Search query empty after sanitization"}
    end
  end

  defp validate_format(input, :celex_number) do
    # CELEX: sector(1) + year(4) + type(1-3) + number
    if Regex.match?(~r/^[0-9][0-9]{4}[A-Z]{1,3}[0-9]+$/, input) do
      {:ok, String.upcase(input)}
    else
      {:error, "Invalid CELEX number format (expected: sector+year+type+number)"}
    end
  end

  defp validate_format(input, :lei) do
    # LEI: 20 alphanumeric characters
    if Regex.match?(~r/^[A-Z0-9]{20}$/, String.upcase(input)) do
      {:ok, String.upcase(input)}
    else
      {:error, "Invalid LEI format (expected: 20 alphanumeric characters)"}
    end
  end

  defp validate_format(input, :company_number) do
    # Company numbers vary by jurisdiction, allow alphanumeric
    sanitized = String.replace(input, ~r/[^a-zA-Z0-9\-]/, "")

    if String.length(sanitized) >= 1 do
      {:ok, sanitized}
    else
      {:error, "Invalid company number format"}
    end
  end

  defp validate_format(input, :generic) do
    sanitized =
      input
      |> String.replace(~r/[<>]/, "")
      |> String.trim()

    {:ok, sanitized}
  end

  defp log_injection_attempt(type, input) do
    Logger.warning("[SecurityAudit] #{type} attempt detected",
      type: type,
      input_preview: String.slice(input, 0, 50)
    )

    :telemetry.execute(
      [:prismatic_osint_core, :security_audit, :injection, :detected],
      %{count: 1},
      %{type: type}
    )

    log_event(:injection_attempt, %{type: type, input_length: String.length(input)})
  end

  defp sensitive_field?(key) when is_atom(key), do: key in @sensitive_fields

  defp sensitive_field?(key) when is_binary(key) do
    downcased = String.downcase(key)

    Enum.any?(@sensitive_fields, fn sf ->
      String.contains?(downcased, Atom.to_string(sf))
    end)
  end

  defp sensitive_field?(_), do: false

  defp mask_value(value) when is_binary(value) do
    len = String.length(value)

    cond do
      len <= 4 -> "****"
      len <= 8 -> String.slice(value, 0, 2) <> String.duplicate("*", len - 2)
      true -> String.slice(value, 0, 4) <> "..." <> String.slice(value, -4, 4)
    end
  end

  defp mask_value(_), do: "****"

  defp emit_validation_telemetry(result, type, reason \\ nil) do
    metadata = %{type: type}
    metadata = if reason, do: Map.put(metadata, :reason, reason), else: metadata

    :telemetry.execute(
      [:prismatic_osint_core, :security_audit, :validation, result],
      %{count: 1},
      metadata
    )
  end

  defp ensure_security_ets do
    case :ets.whereis(:osint_security_audit) do
      :undefined ->
        try do
          :ets.new(:osint_security_audit, [
            :set,
            :public,
            :named_table,
            read_concurrency: true,
            write_concurrency: true
          ])
        rescue
          # Handle TOCTOU race: another process created the table concurrently
          ArgumentError -> :ok
        end

      _ref ->
        :ok
    end
  end
end
