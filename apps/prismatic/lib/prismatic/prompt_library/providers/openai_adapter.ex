defmodule Prismatic.PromptLibrary.Providers.OpenAIAdapter do
  @moduledoc """
  Prompt Library provider adapter for OpenAI, implementing
  `Prismatic.PromptLibrary.Providers.Behaviour`.

  Consolidation-by-delegation: no HTTP is performed here. This is a thin
  normalization wrapper around the pre-existing Cluster A1 client
  `Prismatic.LLM.Clients.OpenAI` (Finch + hand-rolled SSE). The adapter:

    1. translates an `ExecutionRequest` into that client's `execute/2` call shape,
    2. normalizes the `{:ok, %{response, model, usage}}` / `{:error, term}` result.

  ## Multi-turn limitation (documented deviation)

  The underlying `Prismatic.LLM.Clients.OpenAI.execute/2` accepts only a single
  prompt string (it builds a one-message `[%{role: "user", ...}]` body and has no
  system-message channel). To preserve the caller's system/developer context
  without re-implementing an OpenAI HTTP client, this adapter flattens the
  request's message list into a single role-prefixed prompt string via
  `AdapterHelpers.flatten_to_prompt/1`. This is a deliberate reuse trade-off, not
  a fidelity guarantee; a future OpenAI client that accepts a full `messages`
  array should be delegated to directly instead.

  `configured?/0` mirrors the underlying client's `OPENAI_API_KEY` check without a
  network call; when unconfigured `execute/2` short-circuits rather than letting
  the underlying client fall back to a local model.
  """

  @behaviour Prismatic.PromptLibrary.Providers.Behaviour

  alias Prismatic.LLM.Clients.OpenAI
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.AdapterHelpers

  @provider :openai

  @impl true
  def id, do: @provider

  @impl true
  def configured? do
    System.get_env("OPENAI_API_KEY") not in [nil, ""]
  end

  @impl true
  def health_check(_opts \\ []) do
    if configured?() do
      case OpenAI.health_check([]) do
        :ok -> {:ok, %{provider: @provider, status: :ok, configured: true}}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :provider_not_configured}
    end
  end

  @impl true
  def list_models(_opts \\ []) do
    {:ok, Enum.map(OpenAI.list_models(), &%{id: &1})}
  end

  @impl true
  def capabilities(_model \\ nil) do
    %{
      streaming: true,
      structured_output: true,
      system_prompt: true,
      max_context_tokens: 128_000
    }
  end

  @impl true
  def execute(%ExecutionRequest{} = request, _opts \\ []) do
    if configured?() do
      do_execute(request)
    else
      {:error,
       Error.new(:provider_not_configured, "OPENAI_API_KEY is not set",
         details: %{provider: @provider}
       )}
    end
  end

  @impl true
  def count_tokens(messages, _model, _opts \\ []) do
    AdapterHelpers.estimate_tokens(messages)
  end

  # ── private ────────────────────────────────────────────────────────────────

  defp do_execute(%ExecutionRequest{} = request) do
    prompt = AdapterHelpers.flatten_to_prompt(request.messages)

    opts =
      %{model: request.model}
      |> maybe_put(:temperature, request.temperature)
      |> maybe_put(:max_tokens, request.max_output_tokens)

    started = AdapterHelpers.now_mono()

    case OpenAI.execute(prompt, opts) do
      {:ok, %{response: text} = result} ->
        AdapterHelpers.ok_response(
          provider: @provider,
          model: Map.get(result, :model, request.model),
          raw_text: text,
          finish_reason: :stop,
          usage: Map.get(result, :usage),
          latency_ms: AdapterHelpers.elapsed_ms(started),
          metadata: %{underlying: :"Prismatic.LLM.Clients.OpenAI"}
        )

      {:error, reason} ->
        AdapterHelpers.error_from(reason, details: %{provider: @provider})
    end
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
