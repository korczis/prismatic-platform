defmodule Prismatic.LLM.Error do
  @moduledoc """
  Unified error taxonomy for all LLM provider interactions.

  Every provider adapter normalizes its errors into this struct,
  enabling consistent error handling, telemetry, and routing
  fallback decisions regardless of the underlying provider.

  ## Error Codes

  ### Connection Errors
    * `:connection_refused` - Provider endpoint unreachable
    * `:timeout` - Request exceeded timeout budget
    * `:dns_error` - DNS resolution failed

  ### Provider Errors
    * `:authentication_failed` - Invalid or missing API key
    * `:rate_limited` - Provider rate limit exceeded
    * `:quota_exceeded` - Account quota/credit exhausted
    * `:model_not_found` - Requested model unavailable
    * `:context_length_exceeded` - Input exceeds model context window
    * `:content_filtered` - Response blocked by safety filters
    * `:provider_error` - Generic provider-side error
    * `:provider_overloaded` - Provider capacity exceeded (503)

  ### Client Errors
    * `:invalid_request` - Malformed request parameters
    * `:unsupported_capability` - Provider lacks required capability

  ### Routing Errors
    * `:no_provider_available` - No healthy provider found
    * `:all_providers_failed` - All fallback providers exhausted
    * `:routing_failed` - Router could not determine a provider

  ## Examples

      iex> Prismatic.LLM.Error.new(:timeout, "Ollama did not respond within 30s")
      %Prismatic.LLM.Error{code: :timeout, message: "Ollama did not respond within 30s", ...}

      iex> Prismatic.LLM.Error.from_http(429, %{"error" => %{"message" => "Rate limit"}}, :anthropic)
      %Prismatic.LLM.Error{code: :rate_limited, ...}
  """

  @type error_code ::
          :connection_refused
          | :timeout
          | :dns_error
          | :authentication_failed
          | :rate_limited
          | :quota_exceeded
          | :model_not_found
          | :context_length_exceeded
          | :content_filtered
          | :provider_error
          | :provider_overloaded
          | :invalid_request
          | :unsupported_capability
          | :no_provider_available
          | :all_providers_failed
          | :routing_failed

  @type t :: %__MODULE__{
          code: error_code(),
          message: String.t() | nil,
          provider: atom() | nil,
          http_status: pos_integer() | nil,
          raw: term(),
          retryable: boolean(),
          fallback_eligible: boolean()
        }

  defstruct [
    :code,
    :message,
    :provider,
    :http_status,
    :raw,
    retryable: false,
    fallback_eligible: true
  ]

  @retryable_codes MapSet.new([
                     :timeout,
                     :connection_refused,
                     :rate_limited,
                     :provider_overloaded
                   ])

  @non_fallback_codes MapSet.new([
                        :authentication_failed,
                        :invalid_request,
                        :content_filtered
                      ])

  @doc "Create a new error with automatic retryable/fallback flags."
  @spec new(error_code(), String.t() | nil, keyword()) :: t()
  def new(code, message \\ nil, opts \\ []) do
    %__MODULE__{
      code: code,
      message: message,
      provider: Keyword.get(opts, :provider),
      http_status: Keyword.get(opts, :http_status),
      raw: Keyword.get(opts, :raw),
      retryable: MapSet.member?(@retryable_codes, code),
      fallback_eligible: not MapSet.member?(@non_fallback_codes, code)
    }
  end

  @doc "Normalize an HTTP status code and response body into an error."
  @spec from_http(pos_integer(), term(), atom()) :: t()
  def from_http(status, body, provider \\ nil) do
    {code, message} = classify_http(status, body)

    new(code, message,
      provider: provider,
      http_status: status,
      raw: body
    )
  end

  @doc "Normalize a transport/connection error into an error."
  @spec from_transport(term(), atom()) :: t()
  def from_transport(reason, provider \\ nil) do
    {code, message} = classify_transport(reason)
    new(code, message, provider: provider, raw: reason)
  end

  @doc "Check if this error should trigger a retry."
  @spec retryable?(t()) :: boolean()
  def retryable?(%__MODULE__{retryable: r}), do: r

  @doc "Check if this error should trigger fallback to another provider."
  @spec fallback_eligible?(t()) :: boolean()
  def fallback_eligible?(%__MODULE__{fallback_eligible: f}), do: f

  # --- Classification ---

  defp classify_http(401, _body), do: {:authentication_failed, "Invalid or missing API key"}
  defp classify_http(403, _body), do: {:authentication_failed, "Access denied"}

  defp classify_http(404, body),
    do: {:model_not_found, extract_message(body) || "Model not found"}

  defp classify_http(429, body),
    do: {:rate_limited, extract_message(body) || "Rate limit exceeded"}

  defp classify_http(400, body) do
    msg = extract_message(body) || ""

    cond do
      String.contains?(msg, "context_length") -> {:context_length_exceeded, msg}
      String.contains?(msg, "max_tokens") -> {:context_length_exceeded, msg}
      true -> {:invalid_request, msg}
    end
  end

  defp classify_http(503, body),
    do: {:provider_overloaded, extract_message(body) || "Provider overloaded"}

  defp classify_http(status, body) when status >= 500,
    do: {:provider_error, extract_message(body) || "Provider error (HTTP #{status})"}

  defp classify_http(status, body),
    do: {:provider_error, extract_message(body) || "Unexpected HTTP #{status}"}

  defp classify_transport(:timeout), do: {:timeout, "Request timed out"}
  defp classify_transport(:econnrefused), do: {:connection_refused, "Connection refused"}
  defp classify_transport(:nxdomain), do: {:dns_error, "DNS resolution failed"}
  defp classify_transport(:closed), do: {:connection_refused, "Connection closed"}

  defp classify_transport(reason),
    do: {:connection_refused, "Transport error: #{inspect(reason)}"}

  defp extract_message(%{"error" => %{"message" => msg}}) when is_binary(msg), do: msg
  defp extract_message(%{"error" => msg}) when is_binary(msg), do: msg
  defp extract_message(body) when is_binary(body), do: body
  defp extract_message(_), do: nil
end
