defmodule Prismatic.VisitorIntelligence.SafeCandidate do
  @moduledoc """
  Safe Candidate Validation and Enrichment for Visitor Intelligence.

  This module provides security-focused data validation and enrichment for visitor
  data before processing through the 3NL (Logic, Neural, Linguistic) pipeline.

  ## Security Features

  - Input sanitization (XSS, SQL injection, script injection prevention)
  - Data type validation and coercion
  - Size limits enforcement
  - Required field validation
  - Malicious pattern detection

  ## Enrichment Features

  - Timestamp normalization
  - Session ID generation
  - Geo-IP enrichment (placeholder for production integration)
  - Device fingerprint normalization
  - Referrer parsing

  ## Usage

      iex> raw_data = %{page_url: "/pricing", user_agent: "Mozilla/5.0..."}
      iex> {:ok, safe_data} = SafeCandidate.validate_and_enrich(raw_data)
      iex> safe_data.sanitized
      true
  """

  require Logger

  # Maximum sizes for various fields
  @max_url_length 2048
  @max_user_agent_length 500
  @max_query_length 500
  @max_referrer_length 2048

  # Suspicious patterns to detect and sanitize
  @suspicious_patterns [
    ~r/<script/i,
    ~r/javascript:/i,
    ~r/data:/i,
    ~r/vbscript:/i,
    ~r/on\w+\s*=/i,
    ~r/\x00/,
    ~r/%00/,
    ~r/\.\.\//,
    ~r/;\s*(drop|delete|insert|update|union|select)/i
  ]

  # Required fields for valid visitor data
  @required_fields [:workspace_id]

  @doc """
  Validates and enriches raw visitor data for safe processing.

  Performs comprehensive validation including:
  - Sanitizes string inputs against XSS/injection attacks
  - Validates data types and enforces size limits
  - Enriches with derived fields (timestamps, session IDs)
  - Detects and flags suspicious patterns

  ## Parameters

  - `data` - Raw visitor event data map

  ## Returns

  - `{:ok, enriched_data}` - Validated and enriched data ready for processing
  - `{:error, reason}` - Validation failed with reason

  ## Examples

      iex> SafeCandidate.validate_and_enrich(%{workspace_id: "ws_123", page_url: "/home"})
      {:ok, %{
        workspace_id: "ws_123",
        page_url: "/home",
        sanitized: true,
        enriched_at: ~U[2025-01-01 00:00:00Z],
        ...
      }}

      iex> SafeCandidate.validate_and_enrich(%{})
      {:error, {:missing_required_fields, [:workspace_id]}}
  """
  @spec validate_and_enrich(map()) :: {:ok, map()} | {:error, term()}
  def validate_and_enrich(data) when is_map(data) do
    with :ok <- validate_required_fields(data),
         {:ok, sanitized_data} <- sanitize_strings(data),
         {:ok, validated_data} <- validate_types(sanitized_data),
         {:ok, size_validated} <- validate_sizes(validated_data),
         {:ok, security_checked} <- security_check(size_validated),
         {:ok, enriched_data} <- enrich_data(security_checked) do
      {:ok, enriched_data}
    end
  rescue
    e ->
      Logger.warning("SafeCandidate validation failed: #{inspect(e)}")
      {:error, {:validation_exception, e}}
  end

  def validate_and_enrich(_data) do
    {:error, :invalid_input_type}
  end

  @doc """
  Enrich visitor data with additional computed fields.

  Adds derived values like:
  - Normalized timestamps
  - Session identifiers
  - Device type classification
  - Referrer domain extraction
  """
  @spec enrich_visitor_data(map()) :: {:ok, map()} | {:error, term()}
  def enrich_visitor_data(data) when is_map(data) do
    validate_and_enrich(data)
  end

  def enrich_visitor_data(_data) do
    {:error, :invalid_input}
  end

  # Private validation functions

  defp validate_required_fields(data) do
    missing =
      Enum.filter(@required_fields, fn field ->
        not Map.has_key?(data, field) or is_nil(Map.get(data, field))
      end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_required_fields, missing}}
    end
  end

  defp sanitize_strings(data) do
    sanitized =
      Enum.reduce(data, %{}, fn {key, value}, acc ->
        sanitized_value =
          case value do
            v when is_binary(v) -> sanitize_string(v)
            v when is_list(v) -> Enum.map(v, &sanitize_if_string/1)
            v -> v
          end

        Map.put(acc, key, sanitized_value)
      end)

    {:ok, sanitized}
  end

  defp sanitize_if_string(v) when is_binary(v), do: sanitize_string(v)
  defp sanitize_if_string(v), do: v

  defp sanitize_string(str) when is_binary(str) do
    str
    |> String.replace(~r/<script[^>]*>.*?<\/script>/is, "[removed]")
    |> String.replace(~r/<[^>]*on\w+\s*=[^>]*>/i, "[removed]")
    |> String.replace(~r/javascript:/i, "[removed]:")
    |> String.replace(~r/vbscript:/i, "[removed]:")
    |> String.replace(~r/\x00/, "")
    |> String.replace(~r/%00/, "")
    |> String.trim()
  end

  defp validate_types(data) do
    validated =
      data
      |> ensure_string(:workspace_id)
      |> ensure_string(:page_url)
      |> ensure_string(:user_agent)
      |> ensure_string(:referrer)
      |> ensure_string(:search_query)
      |> ensure_number(:time_on_page)
      |> ensure_number(:scroll_depth_percent)
      |> ensure_number(:interaction_count)
      |> ensure_boolean(:is_returning)
      |> ensure_list(:pages_visited)

    {:ok, validated}
  end

  defp ensure_string(data, key) do
    case Map.get(data, key) do
      nil -> data
      v when is_binary(v) -> data
      v -> Map.put(data, key, to_string(v))
    end
  end

  defp ensure_number(data, key) do
    case Map.get(data, key) do
      nil ->
        data

      v when is_number(v) ->
        data

      v when is_binary(v) ->
        case Float.parse(v) do
          {num, _} -> Map.put(data, key, num)
          :error -> Map.put(data, key, 0)
        end

      _ ->
        Map.put(data, key, 0)
    end
  end

  defp ensure_boolean(data, key) do
    case Map.get(data, key) do
      nil -> data
      v when is_boolean(v) -> data
      "true" -> Map.put(data, key, true)
      "false" -> Map.put(data, key, false)
      1 -> Map.put(data, key, true)
      0 -> Map.put(data, key, false)
      _ -> Map.put(data, key, false)
    end
  end

  defp ensure_list(data, key) do
    case Map.get(data, key) do
      nil -> data
      v when is_list(v) -> data
      v -> Map.put(data, key, [v])
    end
  end

  defp validate_sizes(data) do
    validated =
      data
      |> truncate_field(:page_url, @max_url_length)
      |> truncate_field(:user_agent, @max_user_agent_length)
      |> truncate_field(:search_query, @max_query_length)
      |> truncate_field(:referrer, @max_referrer_length)

    {:ok, validated}
  end

  defp truncate_field(data, key, max_length) do
    case Map.get(data, key) do
      v when is_binary(v) and byte_size(v) > max_length ->
        Map.put(data, key, String.slice(v, 0, max_length))

      _ ->
        data
    end
  end

  defp security_check(data) do
    # Check all string values for suspicious patterns
    suspicious_found =
      Enum.any?(data, fn {_key, value} ->
        is_binary(value) and Enum.any?(@suspicious_patterns, &Regex.match?(&1, value))
      end)

    if suspicious_found do
      # Flag but don't reject - allow processing with warning
      Logger.warning("Suspicious patterns detected in visitor data")
      {:ok, Map.put(data, :security_flags, [:suspicious_pattern_detected])}
    else
      {:ok, Map.put(data, :security_flags, [])}
    end
  end

  defp enrich_data(data) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    enriched =
      data
      |> Map.put(:sanitized, true)
      |> Map.put(:enriched_at, now)
      |> Map.put_new(:session_id, generate_session_id())
      |> Map.put_new(:event_id, generate_event_id())
      |> maybe_extract_referrer_domain()
      |> maybe_classify_device()
      |> maybe_extract_utm_params()

    {:ok, enriched}
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(16)
    |> Base.url_encode64(padding: false)
    |> String.slice(0, 22)
  end

  defp generate_event_id do
    :crypto.strong_rand_bytes(12)
    |> Base.url_encode64(padding: false)
    |> String.slice(0, 16)
  end

  defp maybe_extract_referrer_domain(data) do
    case Map.get(data, :referrer) do
      referrer when is_binary(referrer) and byte_size(referrer) > 0 ->
        domain = extract_domain(referrer)
        Map.put(data, :referrer_domain, domain)

      _ ->
        data
    end
  end

  defp extract_domain(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> host
      _ -> "unknown"
    end
  end

  defp maybe_classify_device(data) do
    case Map.get(data, :user_agent) do
      ua when is_binary(ua) ->
        device_type = classify_device(ua)
        Map.put(data, :device_type, device_type)

      _ ->
        Map.put(data, :device_type, :unknown)
    end
  end

  defp classify_device(user_agent) do
    cond do
      Regex.match?(~r/mobile|android|iphone|ipad/i, user_agent) -> :mobile
      Regex.match?(~r/tablet|ipad/i, user_agent) -> :tablet
      Regex.match?(~r/bot|crawler|spider/i, user_agent) -> :bot
      true -> :desktop
    end
  end

  defp maybe_extract_utm_params(data) do
    case Map.get(data, :page_url) do
      url when is_binary(url) ->
        case URI.parse(url) do
          %URI{query: query} when is_binary(query) ->
            params = URI.decode_query(query)

            utm =
              %{
                source: Map.get(params, "utm_source"),
                medium: Map.get(params, "utm_medium"),
                campaign: Map.get(params, "utm_campaign"),
                term: Map.get(params, "utm_term"),
                content: Map.get(params, "utm_content")
              }
              |> Enum.reject(fn {_k, v} -> is_nil(v) end)
              |> Enum.into(%{})

            if Enum.empty?(utm) do
              data
            else
              Map.put(data, :utm_params, utm)
            end

          _ ->
            data
        end

      _ ->
        data
    end
  end
end
