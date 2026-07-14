defmodule Prismatic.PromptLibrary.Providers.AdapterHelpers do
  @moduledoc """
  Shared normalization helpers for the real provider adapters
  (`AnthropicAdapter`, `OpenAIAdapter`, `OllamaAdapter`, `LMStudioAdapter`).

  Consolidation-by-delegation (mission "prefer consolidation over proliferation"):
  the four real adapters are thin wrappers over the pre-existing Cluster A1
  clients, so the repeated concerns — translating an `ExecutionRequest` message
  list into a provider's call shape, classifying underlying-client error terms
  into the closed `Prismatic.PromptLibrary.Error` code set, building a normalized
  `ProviderResponse`, and the chars/4 token heuristic — live here once rather
  than being copy-pasted five times.

  Nothing in here performs network I/O; it is pure translation/normalization.
  """

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.ProviderResponse

  @doc """
  Splits an `ExecutionRequest` message list into `{system_text_or_nil, chat_messages}`
  where `chat_messages` use string roles (`"user"` / `"assistant"`) suitable for
  Anthropic/OpenAI-style clients. `:system` and `:developer` messages are folded
  into the system preamble (joined by blank lines); everything else maps to
  `user`/`assistant`.
  """
  @spec system_and_messages([ExecutionRequest.message()]) ::
          {String.t() | nil, [%{role: String.t(), content: String.t()}]}
  def system_and_messages(messages) when is_list(messages) do
    {system_msgs, chat_msgs} =
      Enum.split_with(messages, fn m -> role_of(m) in [:system, :developer] end)

    system =
      case system_msgs do
        [] -> nil
        list -> list |> Enum.map_join("\n\n", &content_of/1)
      end

    chat =
      Enum.map(chat_msgs, fn m ->
        %{role: chat_role(role_of(m)), content: content_of(m)}
      end)

    {system, chat}
  end

  @doc """
  Flattens a message list into a single prompt string, preserving role context
  as line prefixes. Used for clients that only accept a single prompt string
  (e.g. the existing OpenAI/Ollama Cluster A1 clients that ignore multi-turn
  history).
  """
  @spec flatten_to_prompt([ExecutionRequest.message()]) :: String.t()
  def flatten_to_prompt(messages) when is_list(messages) do
    messages
    |> Enum.map_join("\n\n", fn m ->
      case role_of(m) do
        :user -> content_of(m)
        role -> "[#{role}] #{content_of(m)}"
      end
    end)
  end

  @doc """
  Maps a message list into role-map form (`%{role: role, content: content}`) with
  the original role atom preserved. Suitable for the Ollama/LM Studio Cluster A1
  clients which accept `[map()]` and normalize roles themselves.
  """
  @spec to_role_maps([ExecutionRequest.message()]) :: [%{role: atom(), content: String.t()}]
  def to_role_maps(messages) when is_list(messages) do
    Enum.map(messages, fn m -> %{role: role_of(m), content: content_of(m)} end)
  end

  @doc """
  Best-effort token estimate for a message list: total content characters divided
  by four. Never raises; always returns `{:ok, non_neg_integer()}`.
  """
  @spec estimate_tokens([ExecutionRequest.message()]) :: {:ok, non_neg_integer()}
  def estimate_tokens(messages) when is_list(messages) do
    chars =
      messages
      |> Enum.map(&content_of/1)
      |> Enum.map(&String.length/1)
      |> Enum.sum()

    {:ok, div(chars, 4)}
  end

  def estimate_tokens(_), do: {:ok, 0}

  @doc """
  Classifies an underlying-client error term into a `Prismatic.PromptLibrary.Error`
  code from the closed provider-execution set. Pure string/shape inspection, no
  assumptions about a specific provider.
  """
  @spec classify_error(term()) :: Error.error_code()
  def classify_error(reason) do
    text = describe(reason)
    down = String.downcase(text)

    cond do
      http_status(reason) == 429 or String.contains?(down, "rate limit") or
          String.contains?(down, "429") ->
        :rate_limited

      String.contains?(down, "timeout") or reason == :timeout ->
        :request_timeout

      http_status(reason) in [404] or
          (String.contains?(down, "model") and
             String.contains?(down, "not found")) ->
        :model_not_available

      String.contains?(down, "econnrefused") or String.contains?(down, "connection refused") or
        String.contains?(down, "closed") or String.contains?(down, "nxdomain") or
          reason == :closed ->
        :provider_unavailable

      String.contains?(down, "decode") or String.contains?(down, "unexpected response") ->
        :response_parse_error

      true ->
        :provider_error
    end
  end

  @doc """
  Builds an `{:error, %Error{}}` from an underlying-client failure term, choosing
  the code via `classify_error/1` and attaching the original term as `cause`.
  Retryability is inferred from the code.
  """
  @spec error_from(term(), keyword()) :: {:error, Error.t()}
  def error_from(reason, opts \\ []) do
    code = Keyword.get(opts, :code) || classify_error(reason)
    message = Keyword.get(opts, :message) || describe(reason)

    {:error,
     Error.new(code, message,
       details: Keyword.get(opts, :details, %{}),
       retryable?: retryable?(code),
       cause: reason
     )}
  end

  @doc """
  Builds a normalized `{:ok, %ProviderResponse{}}`. `usage` is normalized into the
  `%{input_tokens, output_tokens, total_tokens}` shape via `normalize_usage/1`.
  """
  @spec ok_response(keyword()) :: {:ok, ProviderResponse.t()}
  def ok_response(fields) do
    {:ok,
     %ProviderResponse{
       provider: Keyword.fetch!(fields, :provider),
       model: Keyword.fetch!(fields, :model),
       raw_text: Keyword.get(fields, :raw_text) || "",
       finish_reason: Keyword.get(fields, :finish_reason, :stop),
       usage: normalize_usage(Keyword.get(fields, :usage)),
       latency_ms: Keyword.get(fields, :latency_ms, 0),
       metadata: Keyword.get(fields, :metadata, %{})
     }}
  end

  @doc """
  Normalizes a provider usage map (string- or atom-keyed, OpenAI- or
  Anthropic-style) into `%{input_tokens, output_tokens, total_tokens}`. Missing
  values become `nil`; `total_tokens` is derived from input+output when absent
  but both parts are present.
  """
  @spec normalize_usage(map() | nil) :: ProviderResponse.usage()
  def normalize_usage(nil), do: %{input_tokens: nil, output_tokens: nil, total_tokens: nil}

  def normalize_usage(usage) when is_map(usage) do
    input = pick(usage, [:input_tokens, "input_tokens", :prompt_tokens, "prompt_tokens"])

    output =
      pick(usage, [:output_tokens, "output_tokens", :completion_tokens, "completion_tokens"])

    total = pick(usage, [:total_tokens, "total_tokens"])

    total =
      cond do
        is_integer(total) -> total
        is_integer(input) and is_integer(output) -> input + output
        true -> nil
      end

    %{input_tokens: input, output_tokens: output, total_tokens: total}
  end

  @doc """
  Milliseconds since an earlier `System.monotonic_time(:millisecond)` reading.
  """
  @spec elapsed_ms(integer()) :: non_neg_integer()
  def elapsed_ms(started_mono) do
    max(System.monotonic_time(:millisecond) - started_mono, 0)
  end

  @doc "Monotonic millisecond reading for latency measurement."
  @spec now_mono() :: integer()
  def now_mono, do: System.monotonic_time(:millisecond)

  # ── private ────────────────────────────────────────────────────────────────

  defp role_of(%{role: role}), do: normalize_role(role)
  defp role_of(%{"role" => role}), do: normalize_role(role)
  defp role_of(_), do: :user

  defp content_of(%{content: content}) when is_binary(content), do: content
  defp content_of(%{"content" => content}) when is_binary(content), do: content
  defp content_of(%{content: content}), do: to_string_safe(content)
  defp content_of(%{"content" => content}), do: to_string_safe(content)
  defp content_of(_), do: ""

  defp normalize_role(role) when is_atom(role), do: role
  defp normalize_role("system"), do: :system
  defp normalize_role("developer"), do: :developer
  defp normalize_role("assistant"), do: :assistant
  defp normalize_role("user"), do: :user
  defp normalize_role(_), do: :user

  defp chat_role(:assistant), do: "assistant"
  defp chat_role(_), do: "user"

  defp pick(_map, []), do: nil

  defp pick(map, [key | rest]) do
    case Map.get(map, key) do
      nil -> pick(map, rest)
      value -> value
    end
  end

  defp retryable?(code),
    do: code in [:rate_limited, :request_timeout, :provider_unavailable]

  defp http_status({:http_error, status, _body}) when is_integer(status), do: status
  defp http_status({:http_error, status}) when is_integer(status), do: status
  defp http_status(_), do: nil

  defp describe(reason) when is_binary(reason), do: reason
  defp describe(reason), do: inspect(reason)

  defp to_string_safe(value) when is_binary(value), do: value
  defp to_string_safe(value), do: inspect(value)
end
