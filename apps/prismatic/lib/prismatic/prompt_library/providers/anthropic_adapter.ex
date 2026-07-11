defmodule Prismatic.PromptLibrary.Providers.AnthropicAdapter do
  @moduledoc """
  Prompt Library provider adapter for Anthropic (Claude), implementing
  `Prismatic.PromptLibrary.Providers.Behaviour`.

  Consolidation-by-delegation: this adapter performs **no** HTTP itself. It is a
  thin normalization wrapper around the pre-existing Cluster A1 client
  `Prismatic.LLM.Clients.Claude` (which uses the `anthropix` hex package). The
  adapter's only jobs are:

    1. translate an `ExecutionRequest` into the `Prismatic.LLM.Clients.Claude.execute/2`
       call shape (system preamble + string-role chat messages + opts),
    2. translate that client's `{:ok, %{response, model, usage, ...}}` /
       `{:error, term}` result into a normalized `ProviderResponse` / `Error`.

  `configured?/0` mirrors the underlying client's own credential check
  (`ANTHROPIC_API_KEY`) without a network call. When unconfigured, `execute/2`
  short-circuits to `{:error, %Error{code: :provider_not_configured}}` and never
  invokes the underlying client (which would otherwise silently fall back to a
  local model — undesired for a Prompt Library execution).
  """

  @behaviour Prismatic.PromptLibrary.Providers.Behaviour

  alias Prismatic.LLM.Clients.Claude
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.AdapterHelpers

  @provider :anthropic

  @known_models [
    "claude-3-5-sonnet-20241022",
    "claude-3-5-haiku-20241022",
    "claude-3-opus-20240229"
  ]

  @impl true
  def id, do: @provider

  @impl true
  def configured? do
    System.get_env("ANTHROPIC_API_KEY") not in [nil, ""]
  end

  @impl true
  def health_check(_opts \\ []) do
    if configured?() do
      case Claude.health_check([]) do
        :ok -> {:ok, %{provider: @provider, status: :ok, configured: true}}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :provider_not_configured}
    end
  end

  @impl true
  def list_models(_opts \\ []) do
    {:ok, Enum.map(@known_models, &%{id: &1})}
  end

  @impl true
  def capabilities(_model \\ nil) do
    %{
      streaming: true,
      structured_output: true,
      system_prompt: true,
      max_context_tokens: 200_000
    }
  end

  @impl true
  def execute(%ExecutionRequest{} = request, _opts \\ []) do
    if configured?() do
      do_execute(request)
    else
      {:error,
       Error.new(:provider_not_configured, "ANTHROPIC_API_KEY is not set",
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
    {system, chat_messages} = AdapterHelpers.system_and_messages(request.messages)

    opts =
      %{model: request.model}
      |> maybe_put(:temperature, request.temperature)
      |> maybe_put(:max_tokens, request.max_output_tokens)
      |> maybe_put(:system, system)

    started = AdapterHelpers.now_mono()

    case Claude.execute(%{messages: chat_messages}, opts) do
      {:ok, %{response: text} = result} ->
        AdapterHelpers.ok_response(
          provider: @provider,
          model: Map.get(result, :model, request.model),
          raw_text: text,
          finish_reason: :stop,
          usage: Map.get(result, :usage),
          latency_ms: AdapterHelpers.elapsed_ms(started),
          metadata: %{underlying: :"Prismatic.LLM.Clients.Claude"}
        )

      {:error, reason} ->
        AdapterHelpers.error_from(reason, details: %{provider: @provider})
    end
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
