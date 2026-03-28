# TACH:PROPERTY_OK - Pure function module, property tests in test/
# KNOW:INTERNAL - Internal infrastructure module
defmodule Prismatic.ErrorIntelligence.Normalizer do
  @moduledoc """
  Normalizes and redacts incoming frontend/runtime error payloads.

  Converts raw browser error payloads into a structured internal format,
  redacting sensitive data (tokens, cookies, passwords, API keys) and
  extracting relevant context for classification and display.

  ## Redaction Rules

  The following patterns are automatically redacted:
  - Authorization headers and Bearer tokens
  - Cookie values
  - Password fields
  - API keys matching common patterns (sk-, pk-, key-, token-)
  - CSRF tokens
  - Session IDs

  ## Examples

      iex> raw = %{"message" => "Error", "source" => "frontend_js", "url" => "/dashboard"}
      iex> {:ok, normalized} = Prismatic.ErrorIntelligence.Normalizer.normalize(raw)
      iex> is_map(normalized)
      true

  """

  @type t :: term()

  alias Prismatic.ErrorIntelligence.Fingerprinter

  # credo:disable-for-lines:3 Credo.Check.Readability.StringSigils
  @sensitive_patterns [
    ~r/Bearer\s+[A-Za-z0-9\-._~+\/]+=*/i,
    ~r/(api[_-]?key|token|secret|password|passwd|authorization|cookie|session[_-]?id|csrf)[=:]\s*[^\s&;,]+/i,
    ~r/\b(sk|pk|key|token)-[A-Za-z0-9]{16,}\b/
  ]

  @valid_sources ~w(frontend_js liveview service_worker network ui_wiring backend_surface security unknown)a

  @doc """
  Normalize a raw error payload from the browser into a structured map.

  ## Parameters

  - `raw` - Raw map from the browser error capture hook.

  ## Returns

  `{:ok, normalized_map}` or `{:error, reason}`.

  ## Examples

      iex> {:ok, result} = Prismatic.ErrorIntelligence.Normalizer.normalize(%{"message" => "test error", "source" => "frontend_js"})
      iex> result.message
      "test error"

  """
  @spec normalize(map()) :: {:ok, map()} | {:error, atom()}
  def normalize(raw) when is_map(raw) do
    with {:ok, message} <- extract_message(raw),
         {:ok, source} <- extract_source(raw) do
      normalized = %{
        message: redact(message),
        source: source,
        stack: redact(get_string(raw, "stack")),
        file: get_string(raw, "file"),
        line: get_integer(raw, "line"),
        column: get_integer(raw, "column"),
        route: get_string(raw, "route"),
        url: redact(get_string(raw, "url")),
        referrer: redact(get_string(raw, "referrer")),
        user_agent: get_string(raw, "user_agent"),
        viewport: extract_viewport(raw),
        locale: get_string(raw, "locale"),
        session_id: get_string(raw, "session_id"),
        request_id: get_string(raw, "request_id"),
        liveview_module: get_string(raw, "liveview_module"),
        liveview_event: get_string(raw, "liveview_event"),
        component_id: get_string(raw, "component_id"),
        target_id: get_string(raw, "target_id"),
        sw_request_url: redact(get_string(raw, "sw_request_url")),
        sw_method: get_string(raw, "sw_method"),
        sw_strategy: get_string(raw, "sw_strategy"),
        sw_cache_name: get_string(raw, "sw_cache_name"),
        network_status: get_integer(raw, "network_status"),
        resource_type: get_string(raw, "resource_type"),
        release_version: get_string(raw, "release_version"),
        git_sha: get_string(raw, "git_sha"),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        raw_metadata: redact_map(Map.get(raw, "metadata", %{}))
      }

      fingerprint = Fingerprinter.compute(normalized)

      {:ok, Map.put(normalized, :fingerprint, fingerprint)}
    end
  end

  def normalize(_), do: {:error, :invalid_payload}

  @doc """
  Redact sensitive values from a string.

  ## Examples

      iex> Prismatic.ErrorIntelligence.Normalizer.redact("Bearer ***REMOVED***")
      "Bearer [REDACTED]"

  """
  @spec redact(String.t() | nil) :: String.t() | nil
  def redact(nil), do: nil

  def redact(value) when is_binary(value) do
    Enum.reduce(@sensitive_patterns, value, fn pattern, acc ->
      String.replace(acc, pattern, "[REDACTED]")
    end)
  end

  # Private helpers

  @spec extract_message(map()) :: {:ok, String.t()} | {:error, :missing_message}
  defp extract_message(raw) do
    case get_string(raw, "message") do
      nil -> {:error, :missing_message}
      "" -> {:error, :missing_message}
      msg -> {:ok, msg}
    end
  end

  @spec extract_source(map()) :: {:ok, atom()} | {:error, :invalid_source}
  defp extract_source(raw) do
    raw_source = get_string(raw, "source") || "unknown"

    try do
      atom = String.to_existing_atom(raw_source)
      if atom in @valid_sources, do: {:ok, atom}, else: {:ok, :unknown}
    rescue
      ArgumentError -> {:ok, :unknown}
    end
  end

  @spec extract_viewport(map()) :: map() | nil
  defp extract_viewport(raw) do
    case Map.get(raw, "viewport") do
      %{"width" => w, "height" => h} when is_integer(w) and is_integer(h) ->
        %{width: w, height: h}

      _ ->
        nil
    end
  end

  @spec get_string(map(), String.t()) :: String.t() | nil
  defp get_string(map, key) do
    case Map.get(map, key) do
      val when is_binary(val) and val != "" -> val
      _ -> nil
    end
  end

  @spec get_integer(map(), String.t()) :: non_neg_integer() | nil
  defp get_integer(map, key) do
    case Map.get(map, key) do
      val when is_integer(val) and val >= 0 -> val
      _ -> nil
    end
  end

  @spec redact_map(map()) :: map()
  defp redact_map(metadata) when is_map(metadata) do
    Map.new(metadata, fn
      {key, value} when is_binary(value) -> {key, redact(value)}
      {key, value} -> {key, value}
    end)
  end

  defp redact_map(_), do: %{}
end
