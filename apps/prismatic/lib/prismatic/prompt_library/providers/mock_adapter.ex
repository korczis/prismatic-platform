defmodule Prismatic.PromptLibrary.Providers.MockAdapter do
  @moduledoc """
  Deterministic in-memory test double implementing
  `Prismatic.PromptLibrary.Providers.Behaviour`.

  **MUST NEVER be selected implicitly in production.** It is only ever reached via
  an explicit `provider: :mock` in an `ExecutionRequest`, which itself only
  happens when a caller explicitly asks for it (tests, or an explicitly configured
  dev/test environment). There is deliberately **no** "fall back to mock on
  provider failure" behaviour anywhere in this subsystem — that anti-pattern is
  forbidden by the mission brief.

  Unlike the four real adapters, this module is fully self-contained: it performs
  no network I/O and reuses no existing LLM client.

  ## Scripting (all via `opts` on `execute/2`)

    * `:script` — a fun `(ExecutionRequest.t() -> {:ok, ProviderResponse.t()} |
      {:error, Error.t()})`. When present it fully determines the result.
    * `:response` — a canned `%ProviderResponse{}` to return, or a map of field
      overrides merged onto the deterministic default.
    * `:error` — a permanent `%Error{}` (or an error code atom) always returned.
    * `:fail_times` — fail the first N attempts with a transient error, then
      succeed. Attempt counting uses `:history_agent` (see below); pass one when
      using `:fail_times`.
    * `:transient_error` — the `%Error{}` (or code atom) used by `:fail_times`
      (default: retryable `:provider_unavailable`).
    * `:latency_ms` — a bounded `Process.sleep/1` before responding (test-only
      latency injection).
    * `:history_agent` — a plain OTP `Agent` (`Elixir.Agent`) pid/name; each
      request is prepended to its list so tests can assert what was called and so
      `:fail_times` can count attempts. Start one with `start_history_agent/0`.

  Determinism: given the same `ExecutionRequest` and the same `opts`, the default
  path returns the same response.

  ## Test hook

  `health_check/1` consults `Application.get_env(:prismatic, :prompt_library_mock_health, :ok)`:
  set it to `:error` to make the mock (which is always `configured?`) report an
  unhealthy status — used to exercise `Registry.health_report/0` resilience
  without any network.
  """

  @behaviour Prismatic.PromptLibrary.Providers.Behaviour

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.AdapterHelpers
  alias Prismatic.PromptLibrary.ProviderResponse

  @provider :mock
  @max_latency_ms 5_000

  @impl true
  def id, do: @provider

  @impl true
  def configured?, do: true

  @impl true
  def health_check(_opts \\ []) do
    case Application.get_env(:prismatic, :prompt_library_mock_health, :ok) do
      :error -> {:error, :simulated_mock_error}
      _ -> {:ok, %{provider: @provider, status: :ok, configured: true}}
    end
  end

  @impl true
  def list_models(_opts \\ []) do
    {:ok, [%{id: "mock-model-1"}, %{id: "mock-model-2"}]}
  end

  @impl true
  def capabilities(_model \\ nil) do
    %{streaming: false, structured_output: true, system_prompt: true, mock: true}
  end

  @impl true
  def execute(request, opts \\ [])

  def execute(%ExecutionRequest{} = request, opts) when is_list(opts) do
    record_history(request, opts)
    maybe_sleep(opts)
    resolve(request, opts)
  end

  @impl true
  def count_tokens(messages, _model, _opts \\ []) do
    AdapterHelpers.estimate_tokens(messages)
  end

  @doc """
  Starts a plain OTP `Agent` suitable for `:history_agent`. Returns
  `{:ok, pid}`. Each recorded request is prepended, so `history/1` returns them
  in call order (oldest first).
  """
  @spec start_history_agent() :: {:ok, pid()}
  def start_history_agent, do: Agent.start_link(fn -> [] end)

  @doc "Returns the recorded requests for a history agent, in call order (oldest first)."
  @spec history(pid() | atom()) :: [ExecutionRequest.t()]
  def history(agent), do: agent |> Agent.get(& &1) |> Enum.reverse()

  # ── private ────────────────────────────────────────────────────────────────

  defp resolve(request, opts) do
    cond do
      is_function(opts[:script], 1) ->
        opts[:script].(request)

      match?(%Error{}, opts[:error]) ->
        {:error, opts[:error]}

      is_atom(opts[:error]) and not is_nil(opts[:error]) ->
        {:error, Error.new(opts[:error], "scripted mock error", details: %{provider: @provider})}

      is_integer(opts[:fail_times]) and opts[:fail_times] > 0 ->
        resolve_fail_times(request, opts)

      true ->
        {:ok, response_for(request, opts)}
    end
  end

  defp resolve_fail_times(request, opts) do
    if attempt_number(opts) <= opts[:fail_times] do
      {:error, transient_error(opts)}
    else
      {:ok, response_for(request, opts)}
    end
  end

  defp response_for(request, opts) do
    case opts[:response] do
      %ProviderResponse{} = resp ->
        resp

      overrides when is_map(overrides) ->
        Map.merge(default_response(request), overrides)

      _ ->
        default_response(request)
    end
  end

  defp default_response(request) do
    %ProviderResponse{
      provider: @provider,
      model: model_of(request),
      raw_text: default_text(request),
      finish_reason: :stop,
      usage: %{input_tokens: 0, output_tokens: 0, total_tokens: 0},
      latency_ms: 0,
      metadata: %{mock: true}
    }
  end

  defp transient_error(opts) do
    case opts[:transient_error] do
      %Error{} = err ->
        err

      code when is_atom(code) and not is_nil(code) ->
        Error.new(code, "transient mock error", details: %{provider: @provider}, retryable?: true)

      _ ->
        Error.new(:provider_unavailable, "transient mock error",
          details: %{provider: @provider},
          retryable?: true
        )
    end
  end

  defp attempt_number(opts) do
    case opts[:history_agent] do
      nil -> 1
      agent -> length(Agent.get(agent, & &1))
    end
  end

  defp record_history(request, opts) do
    case opts[:history_agent] do
      nil -> :ok
      agent -> Agent.update(agent, fn list -> [request | list] end)
    end
  end

  defp maybe_sleep(opts) do
    case opts[:latency_ms] do
      ms when is_integer(ms) and ms > 0 -> Process.sleep(min(ms, @max_latency_ms))
      _ -> :ok
    end
  end

  defp model_of(%{model: model}) when is_binary(model), do: model
  defp model_of(%{model: model}), do: inspect(model)
  defp model_of(_), do: "mock-model-1"

  defp default_text(request) do
    "mock-response:" <> model_of(request) <> ":" <> last_user_content(request)
  end

  defp last_user_content(%{messages: messages}) when is_list(messages) do
    messages
    |> Enum.reverse()
    |> Enum.find_value("", fn
      %{role: :user, content: content} when is_binary(content) -> content
      %{role: "user", content: content} when is_binary(content) -> content
      _ -> nil
    end)
  end

  defp last_user_content(_), do: ""
end
