defmodule Prismatic.PromptLibrary.Providers.LMStudioAdapter do
  @moduledoc """
  Prompt Library provider adapter for LM Studio (local, OpenAI-compatible server),
  implementing `Prismatic.PromptLibrary.Providers.Behaviour`.

  Consolidation-by-delegation: no HTTP is performed here. This is a thin
  normalization wrapper around the pre-existing Cluster A1 client
  `Prismatic.LLM.Client.LMStudio` (which uses `Req` against the local
  OpenAI-compatible endpoint). The adapter:

    1. translates an `ExecutionRequest` into `Prismatic.LLM.Client.LMStudio.chat/2`
       call shape (`[%{role:, content:}]` + opts keyword),
    2. normalizes the `{:ok, %{content, model, usage}}` / `{:error, term}` result.

  ## `configured?/0` for a local provider

  LM Studio uses no API key. The underlying config reads its endpoint from
  `config :prismatic_claude, lmstudio_base_url: System.get_env("LMSTUDIO_BASE_URL", ...)`.
  To keep `configured?/0` a network-free, opt-in boolean (reporting `false` in an
  environment that has not deliberately enabled a local LM Studio), this adapter
  treats the presence of the `LMSTUDIO_BASE_URL` env var as the configuration
  signal — mirroring the exact env var the existing config reads.
  """

  @behaviour Prismatic.PromptLibrary.Providers.Behaviour

  alias Prismatic.LLM.Client.LMStudio
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.AdapterHelpers

  @provider :lm_studio

  @impl true
  def id, do: @provider

  @impl true
  def configured? do
    System.get_env("LMSTUDIO_BASE_URL") not in [nil, ""]
  end

  @impl true
  def health_check(_opts \\ []) do
    if configured?() do
      case LMStudio.health_check([]) do
        :ok -> {:ok, %{provider: @provider, status: :ok, configured: true}}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :provider_not_configured}
    end
  end

  @impl true
  def list_models(_opts \\ []) do
    if configured?() do
      LMStudio.list_models([])
    else
      {:error, :provider_not_configured}
    end
  end

  @impl true
  def capabilities(_model \\ nil) do
    %{
      streaming: false,
      structured_output: false,
      system_prompt: true,
      local: true,
      max_context_tokens: 32_768
    }
  end

  @impl true
  def execute(%ExecutionRequest{} = request, _opts \\ []) do
    if configured?() do
      do_execute(request)
    else
      {:error,
       Error.new(:provider_not_configured, "LMSTUDIO_BASE_URL is not set",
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
    messages = AdapterHelpers.to_role_maps(request.messages)

    opts =
      [model: request.model]
      |> maybe_put(:temperature, request.temperature)
      |> maybe_put(:max_tokens, request.max_output_tokens)

    started = AdapterHelpers.now_mono()

    case LMStudio.chat(messages, opts) do
      {:ok, %{content: text} = result} ->
        AdapterHelpers.ok_response(
          provider: @provider,
          model: Map.get(result, :model, request.model),
          raw_text: text,
          finish_reason: :stop,
          usage: Map.get(result, :usage),
          latency_ms: AdapterHelpers.elapsed_ms(started),
          metadata: %{underlying: :"Prismatic.LLM.Client.LMStudio"}
        )

      {:error, reason} ->
        AdapterHelpers.error_from(reason, details: %{provider: @provider})
    end
  end

  defp maybe_put(list, _key, nil), do: list
  defp maybe_put(list, key, value), do: Keyword.put(list, key, value)
end
