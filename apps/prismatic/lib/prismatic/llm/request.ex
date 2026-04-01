defmodule Prismatic.LLM.Request do
  @moduledoc """
  Normalized LLM request struct used across all providers.

  All provider adapters accept this struct and translate it into
  provider-specific API payloads. This ensures a single request
  format flows through the router, telemetry, and logging layers
  regardless of which provider ultimately handles the request.

  ## Examples

      iex> Prismatic.LLM.Request.new(:chat, "Summarize this text", system: "You are a helpful assistant")
      %Prismatic.LLM.Request{
        type: :chat,
        prompt: "Summarize this text",
        system: "You are a helpful assistant",
        ...
      }

      iex> Prismatic.LLM.Request.new(:embed, "some text to embed")
      %Prismatic.LLM.Request{type: :embed, prompt: "some text to embed", ...}
  """

  @type request_type :: :chat | :stream | :embed | :complete | :list_models | :health_check

  @type t :: %__MODULE__{
          id: String.t(),
          type: request_type(),
          prompt: String.t() | nil,
          messages: [message()] | nil,
          system: String.t() | nil,
          model: String.t() | nil,
          provider: atom() | nil,
          task_profile: atom() | nil,
          temperature: float() | nil,
          max_tokens: pos_integer() | nil,
          top_p: float() | nil,
          stop: [String.t()] | nil,
          stream: boolean(),
          timeout: pos_integer() | nil,
          metadata: map(),
          created_at: integer()
        }

  @type message :: %{role: String.t(), content: String.t()}

  @enforce_keys [:id, :type]
  defstruct [
    :id,
    :type,
    :prompt,
    :messages,
    :system,
    :model,
    :provider,
    :task_profile,
    :temperature,
    :max_tokens,
    :top_p,
    :stop,
    :timeout,
    stream: false,
    metadata: %{},
    created_at: 0
  ]

  @doc """
  Create a new request with a generated ID and timestamp.

  ## Options

    * `:system` - System prompt
    * `:messages` - Pre-built message list (overrides prompt)
    * `:model` - Target model name
    * `:provider` - Force a specific provider
    * `:task_profile` - Task profile atom for routing (e.g., `:draft`, `:review`)
    * `:temperature` - Sampling temperature (0.0-2.0)
    * `:max_tokens` - Maximum tokens to generate
    * `:top_p` - Nucleus sampling parameter
    * `:stop` - Stop sequences
    * `:stream` - Whether to stream the response
    * `:timeout` - Request timeout in milliseconds
    * `:metadata` - Arbitrary metadata map
  """
  @spec new(request_type(), String.t() | nil, keyword()) :: t()
  def new(type, prompt \\ nil, opts \\ []) do
    %__MODULE__{
      id: generate_id(),
      type: type,
      prompt: prompt,
      messages: Keyword.get(opts, :messages),
      system: Keyword.get(opts, :system),
      model: Keyword.get(opts, :model),
      provider: Keyword.get(opts, :provider),
      task_profile: Keyword.get(opts, :task_profile),
      temperature: Keyword.get(opts, :temperature),
      max_tokens: Keyword.get(opts, :max_tokens),
      top_p: Keyword.get(opts, :top_p),
      stop: Keyword.get(opts, :stop),
      stream: Keyword.get(opts, :stream, false),
      timeout: Keyword.get(opts, :timeout),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: System.monotonic_time(:millisecond)
    }
  end

  @doc """
  Build an OpenAI-style messages list from prompt and system fields.
  """
  @spec to_messages(t()) :: [message()]
  def to_messages(%__MODULE__{messages: messages}) when is_list(messages), do: messages

  def to_messages(%__MODULE__{prompt: prompt, system: system}) do
    base = if system, do: [%{role: "system", content: system}], else: []
    if prompt, do: base ++ [%{role: "user", content: prompt}], else: base
  end

  @doc """
  Estimate token count for this request (rough approximation: ~4 chars per token).
  """
  @spec estimate_tokens(t()) :: non_neg_integer()
  def estimate_tokens(%__MODULE__{} = req) do
    text =
      [req.system, req.prompt | Enum.map(req.messages || [], & &1.content)]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")

    div(String.length(text), 4)
  end

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.hex_encode32(case: :lower, padding: false)
  end
end
