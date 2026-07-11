defmodule Prismatic.PromptLibrary.Execution.Executor do
  @moduledoc """
  Canonical synchronous, in-process execution pipeline for the Prompt Library
  (Phase 4).

  Given a provider-neutral `Prismatic.PromptLibrary.ExecutionRequest` and a
  *module* implementing `Prismatic.PromptLibrary.Providers.Behaviour`, the
  executor:

    1. validates the request's timing/token bounds;
    2. calls the provider through the behaviour (never a concrete provider
       directly), wrapped in a hard timeout derived from `request.timeout_ms`;
    3. retries transient failures per `Prismatic.PromptLibrary.Execution.RetryPolicy`
       (exponential backoff), recording every attempt;
    4. on a *non-retryable* error — or after exhausting retries — returns the last
       error, with the full attempt history preserved. It NEVER silently falls
       back to a different provider or a mock: fallback, if ever wanted, must be
       an explicit opt-in policy at a higher layer;
    5. on a network-level success, validates the raw text against the request's
       output contract via `Prismatic.PromptLibrary.OutputContract.validate/2`.
       A contract *content* failure is NOT a provider retry trigger (the network
       call succeeded); it is returned as a `:response_validation_error`;
    6. emits `:telemetry` spans for the overall execution and each provider call.

  The `provider_module` is **injected**, not resolved from a registry — that
  keeps the executor decoupled and independently testable (a caller/integration
  layer owns provider selection).

  ## A note on blocking

  Retry backoff uses `Process.sleep/1`, which blocks the *calling* process for
  the duration of the backoff. That is acceptable for this synchronous executor:
  the caller explicitly asked to run to completion. A future async/queued variant
  (bridging to the durable Postgres-backed queue) would schedule the next attempt
  instead of sleeping, freeing the caller — but that is a later, non-parallel
  integration phase and out of scope here.

  ## Telemetry

  Outer span `[:prismatic, :prompt_library, :execute]`:

    * `:start` — metadata `%{provider, model, prompt_definition_id, prompt_version_id}`
    * `:stop`  — measurements `%{duration, attempt_count, input_tokens, output_tokens}`,
      metadata `%{provider, model, status, error_code}` (`status` ∈ `:ok | :error`)
    * `:exception` — only on an *unexpected* raise/exit (business errors surface as
      `:stop` with `status: :error`); the span re-raises after emitting.

  Nested per-attempt span `[:prismatic, :prompt_library, :provider, :request]`
  wraps each individual provider call.
  """

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Execution.Result
  alias Prismatic.PromptLibrary.Execution.RetryPolicy
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.OutputContract
  alias Prismatic.PromptLibrary.ProviderResponse

  @execute_event [:prismatic, :prompt_library, :execute]
  @provider_event [:prismatic, :prompt_library, :provider, :request]

  @doc """
  Executes `request` against `provider_module` (a `Providers.Behaviour` module).

  Returns `{:ok, %Result{}}` on success or `{:error, %Error{}}` on failure. Never
  raises for expected failures; an unexpected internal raise still emits a
  telemetry `:exception` event (via the outer span) before propagating.

  ## Options

    * `:retry_policy` — a `%RetryPolicy{}` (default `%RetryPolicy{}`)

  Any remaining options are passed through to `provider_module.execute/2`.
  """
  @spec execute(ExecutionRequest.t(), module(), keyword()) ::
          {:ok, Result.t()} | {:error, Error.t()}
  def execute(%ExecutionRequest{} = request, provider_module, opts \\ [])
      when is_atom(provider_module) and is_list(opts) do
    retry_policy = Keyword.get(opts, :retry_policy, %RetryPolicy{})

    start_metadata = %{
      provider: request.provider,
      model: request.model,
      prompt_definition_id: request.prompt_definition_id,
      prompt_version_id: request.prompt_version_id
    }

    :telemetry.span(@execute_event, start_metadata, fn ->
      raw_outcome = run_pipeline(request, provider_module, retry_policy, opts)
      {measurements, stop_meta} = summarize(raw_outcome, start_metadata)
      {summarize_result(raw_outcome), measurements, stop_meta}
    end)
  end

  # --- pipeline ---

  defp run_pipeline(request, provider_module, retry_policy, opts) do
    case validate_request(request) do
      :ok ->
        {call_outcome, attempts} =
          attempt_loop(request, provider_module, retry_policy, opts, 1, [])

        finalize(request, call_outcome, attempts)

      {:error, %Error{} = error} ->
        {:error, error}
    end
  end

  defp attempt_loop(request, provider_module, retry_policy, opts, attempt_number, acc) do
    {call_result, duration_ms} =
      timed_provider_call(request, provider_module, opts, attempt_number)

    entry = %{
      attempt: attempt_number,
      provider: request.provider,
      model: request.model,
      outcome: attempt_outcome(call_result),
      error_code: attempt_error_code(call_result),
      duration_ms: duration_ms
    }

    attempts = acc ++ [entry]

    case call_result do
      {:ok, %ProviderResponse{}} = ok ->
        {ok, attempts}

      {:error, %Error{} = error} ->
        if attempt_number < retry_policy.max_attempts and RetryPolicy.retryable_error?(error) do
          Process.sleep(RetryPolicy.backoff_ms(retry_policy, attempt_number))
          attempt_loop(request, provider_module, retry_policy, opts, attempt_number + 1, attempts)
        else
          {{:error, error}, attempts}
        end
    end
  end

  # Wraps a single provider call in a per-attempt telemetry span and returns
  # `{result, duration_ms}` where `result` is `{:ok, %ProviderResponse{}}` or
  # `{:error, %Error{}}`.
  defp timed_provider_call(request, provider_module, opts, attempt_number) do
    started_at = System.monotonic_time()

    result =
      :telemetry.span(
        @provider_event,
        %{provider: request.provider, model: request.model, attempt: attempt_number},
        fn ->
          call_result = call_provider_with_timeout(request, provider_module, opts)

          meta = %{
            provider: request.provider,
            model: request.model,
            attempt: attempt_number,
            status: attempt_outcome(call_result),
            error_code: attempt_error_code(call_result)
          }

          {call_result, %{}, meta}
        end
      )

    duration_ms =
      System.convert_time_unit(System.monotonic_time() - started_at, :native, :millisecond)

    {result, duration_ms}
  end

  # Calls the provider through the behaviour with a hard timeout.
  #
  # Uses `spawn_monitor/1` (an *unlinked* worker) rather than `Task.async/1`:
  # `Task.async` links the worker to the caller, so a provider that raises would
  # propagate an exit signal that kills the caller *asynchronously* — bypassing
  # the outer `:telemetry.span` exception handling and the pipeline's error
  # normalization. With `spawn_monitor` a crash arrives as a `:DOWN` message we
  # convert into a `:provider_error`, and on timeout we forcibly stop the
  # worker and demonitor-with-flush, guaranteeing it never leaks.
  defp call_provider_with_timeout(request, provider_module, opts) do
    timeout = request.timeout_ms
    parent = self()
    ref = make_ref()

    {pid, monitor_ref} =
      spawn_monitor(fn ->
        send(parent, {ref, provider_module.execute(request, opts)})
      end)

    receive do
      {^ref, result} ->
        Process.demonitor(monitor_ref, [:flush])
        interpret_provider_result(result)

      {:DOWN, ^monitor_ref, :process, ^pid, reason} ->
        {:error, provider_crash_error(reason)}
    after
      timeout ->
        # ZERO:PROCESS_EXIT_OK - bounded timeout cleanup of an unlinked
        # spawn_monitor worker we own directly, not supervision.
        Process.exit(pid, :kill)
        Process.demonitor(monitor_ref, [:flush])
        {:error, timeout_error(timeout)}
    end
  end

  defp interpret_provider_result({:ok, %ProviderResponse{} = response}), do: {:ok, response}
  defp interpret_provider_result({:error, %Error{} = error}), do: {:error, classify(error)}
  defp interpret_provider_result(other), do: {:error, unexpected_return_error(other)}

  # --- finalize (output-contract validation) ---

  defp finalize(_request, {:error, %Error{}} = error, attempts) do
    {:error, elem(error, 1)} |> tap_attempts(attempts)
  end

  defp finalize(request, {:ok, %ProviderResponse{} = response}, attempts) do
    case validate_output(request.response_contract, response.raw_text) do
      {:no_contract, raw} ->
        {:ok, build_result(request, response, attempts, raw, true, nil)}

      {:ok, validated} ->
        {:ok, build_result(request, response, attempts, validated, true, {:ok, validated})}

      {:error, %Error{} = contract_error} ->
        error =
          Error.new(:response_validation_error, "output failed contract validation",
            details: contract_error.details,
            path: contract_error.path,
            cause: contract_error,
            retryable?: false
          )

        {:error, error} |> tap_attempts(attempts)
    end
  end

  # Carry the attempt history alongside the error so `summarize/2` can count it.
  defp tap_attempts({:error, error}, attempts), do: {:error, error, attempts}

  defp validate_output(nil, raw_text), do: {:no_contract, raw_text}
  defp validate_output(contract, raw_text), do: OutputContract.validate(contract, raw_text)

  defp build_result(request, %ProviderResponse{} = response, attempts, output, valid?, validation) do
    %Result{
      execution_id: Ecto.UUID.generate(),
      prompt_definition_id: request.prompt_definition_id,
      prompt_version_id: request.prompt_version_id,
      prompt_content_hash: content_hash(request.messages),
      provider: response.provider,
      model: response.model,
      output: output,
      raw_text: response.raw_text,
      output_valid?: valid?,
      usage: response.usage,
      latency_ms: total_latency(attempts),
      attempts: attempts,
      validation: validation,
      inserted_at: DateTime.utc_now()
    }
  end

  # --- telemetry summarization ---

  defp summarize({:ok, %Result{} = result}, base) do
    usage = result.usage || %{}

    measurements = %{
      attempt_count: length(result.attempts),
      input_tokens: token(usage, :input_tokens),
      output_tokens: token(usage, :output_tokens)
    }

    {measurements, Map.merge(base, %{status: :ok, error_code: nil})}
  end

  defp summarize({:error, %Error{} = error, attempts}, base) do
    measurements = %{attempt_count: length(attempts), input_tokens: 0, output_tokens: 0}
    {measurements, Map.merge(base, %{status: :error, error_code: error.code})}
  end

  defp summarize({:error, %Error{} = error}, base) do
    # Pre-provider-call failure (e.g. request validation): no attempts recorded.
    measurements = %{attempt_count: 0, input_tokens: 0, output_tokens: 0}
    {measurements, Map.merge(base, %{status: :error, error_code: error.code})}
  end

  # The value returned to the caller from `execute/3` must be the plain
  # `{:ok, result}` / `{:error, error}` tuple, so strip the attempts tail that
  # `summarize/2` consumed.
  defp summarize_result({:error, error, _attempts}), do: {:error, error}
  defp summarize_result(other), do: other

  # --- request validation ---

  defp validate_request(%ExecutionRequest{timeout_ms: timeout_ms})
       when not (is_integer(timeout_ms) and timeout_ms > 0) do
    {:error,
     Error.new(:invalid_request, "timeout_ms must be a positive integer",
       details: %{timeout_ms: timeout_ms},
       path: ["timeout_ms"]
     )}
  end

  defp validate_request(%ExecutionRequest{max_output_tokens: max})
       when not is_nil(max) and not (is_integer(max) and max > 0) do
    {:error,
     Error.new(:invalid_request, "max_output_tokens must be a positive integer when set",
       details: %{max_output_tokens: max},
       path: ["max_output_tokens"]
     )}
  end

  defp validate_request(%ExecutionRequest{}), do: :ok

  # --- error construction / classification ---

  # Recompute `retryable?` from the canonical classifier so callers can trust
  # the field regardless of what the provider set.
  defp classify(%Error{} = error), do: %{error | retryable?: RetryPolicy.retryable_error?(error)}

  defp timeout_error(timeout) do
    classify(
      Error.new(:request_timeout, "provider request exceeded #{timeout}ms",
        details: %{timeout_ms: timeout}
      )
    )
  end

  defp provider_crash_error(reason) do
    classify(
      Error.new(:provider_error, "provider call crashed",
        details: %{reason: inspect(reason)},
        cause: reason
      )
    )
  end

  # A provider returned a value that is neither {:ok, %ProviderResponse{}} nor
  # {:error, %Error{}} — a contract violation we cannot parse. Non-retryable:
  # retrying a malformed adapter will not fix it.
  defp unexpected_return_error(other) do
    classify(
      Error.new(:response_parse_error, "provider returned an unexpected value",
        details: %{returned: inspect(other)}
      )
    )
  end

  # --- small helpers ---

  defp attempt_outcome({:ok, _}), do: :ok
  defp attempt_outcome({:error, _}), do: :error

  defp attempt_error_code({:ok, _}), do: nil
  defp attempt_error_code({:error, %Error{code: code}}), do: code

  defp total_latency(attempts), do: Enum.reduce(attempts, 0, &(&1.duration_ms + &2))

  defp token(usage, key) do
    case Map.get(usage, key) do
      value when is_integer(value) -> value
      _ -> 0
    end
  end

  defp content_hash(messages) do
    digest = :crypto.hash(:sha256, :erlang.term_to_binary(messages))
    "sha256:" <> Base.encode16(digest, case: :lower)
  end
end
