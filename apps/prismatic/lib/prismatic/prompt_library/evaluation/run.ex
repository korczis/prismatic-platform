defmodule Prismatic.PromptLibrary.Evaluation.Run do
  @moduledoc """
  Executes a golden-dataset evaluation over a list of cases (Phase 8).

  `run/3` takes a list of `Prismatic.PromptLibrary.Evaluation.Case` structs and a
  caller-injected `execute_fn` that, given a case's `variables`, produces the
  actual-output map. It runs every case's deterministic assertions and rolls the
  per-case outcomes up into a `Summary`.

  ## Dependency injection

  `execute_fn` is the single seam between "how a prompt gets rendered+executed"
  (owned by the execution track) and "how its output is judged" (this track).
  It must return `{:ok, actual_map}` — where `actual_map` matches the shape
  documented in `Prismatic.PromptLibrary.Evaluation.Assertions` (`:output`,
  `:raw_text`, `:latency_ms`, `:usage`, `:valid?`) — or `{:error, reason}` when
  the render/execute step itself fails. This module never renders or calls a
  provider directly, so it has no compile-time dependency on the execution track.

  ## Concurrency & timeouts

  Cases run under bounded concurrency via `Task.async_stream/3` with
  `ordered: true`. Ordered delivery lets us attribute a `{:exit, :timeout}`
  stream element back to the exact case at that position (a killed task can't
  report its own `case_id`); each case is still bounded by `:case_timeout_ms`
  with `on_timeout: :kill_task`, so a single hung `execute_fn` becomes that
  case's `:error` outcome instead of hanging the whole run.

  ## Telemetry

  - `[:prismatic, :prompt_library, :evaluation, :start]` —
    measurements `%{case_count: n}`
  - `[:prismatic, :prompt_library, :evaluation, :stop]` —
    measurements `%{duration: native, pass_rate: float, total: n}`

  ## Options

  - `:max_concurrency` — max concurrent `execute_fn` calls (default `4`)
  - `:case_timeout_ms` — per-case timeout (default `60_000`)
  - `:custom_registry` — map passed through to `Assertions.run_assertion/3`
    (default `%{}`)
  """

  alias Prismatic.PromptLibrary.Evaluation.{Assertions, Case}

  defmodule CaseResult do
    @moduledoc """
    Outcome of a single evaluation case.

    `:outcome` is one of:

    - `:pass` — the case executed and *all* assertions passed
    - `:fail` — the case executed but at least one assertion failed
    - `:error` — the render/execute step (`execute_fn`) itself failed (or timed
      out); no assertions were run
    """

    @type outcome :: :pass | :fail | :error
    @type assertion_result :: %{
            assertion: map(),
            result: {:pass, term()} | {:fail, String.t()}
          }

    @type t :: %__MODULE__{
            case_id: String.t(),
            outcome: outcome(),
            assertion_results: [assertion_result()],
            latency_ms: integer() | nil,
            usage: map() | nil,
            error: term() | nil
          }

    defstruct [:case_id, :outcome, :latency_ms, :usage, :error, assertion_results: []]
  end

  defmodule Summary do
    @moduledoc """
    Aggregate result of an evaluation run over many cases.
    """

    @type t :: %__MODULE__{
            total: non_neg_integer(),
            passed: non_neg_integer(),
            failed: non_neg_integer(),
            errored: non_neg_integer(),
            pass_rate: float(),
            latency_p50_ms: number() | nil,
            latency_p95_ms: number() | nil,
            total_usage: map(),
            case_results: [CaseResult.t()]
          }

    defstruct total: 0,
              passed: 0,
              failed: 0,
              errored: 0,
              pass_rate: 0.0,
              latency_p50_ms: nil,
              latency_p95_ms: nil,
              total_usage: %{},
              case_results: []
  end

  @default_max_concurrency 4
  @default_case_timeout_ms 60_000

  @type actual_map :: %{
          optional(:output) => term(),
          optional(:raw_text) => String.t(),
          optional(:latency_ms) => integer(),
          optional(:usage) => map(),
          optional(:valid?) => boolean()
        }

  @type execute_fn :: (map() -> {:ok, actual_map()} | {:error, term()})

  @doc """
  Runs `cases` through `execute_fn` and returns an aggregate `Summary`.
  """
  @spec run([Case.t()], execute_fn(), keyword()) :: Summary.t()
  def run(cases, execute_fn, opts \\ [])
      when is_list(cases) and is_function(execute_fn, 1) and is_list(opts) do
    max_concurrency = Keyword.get(opts, :max_concurrency, @default_max_concurrency)
    case_timeout_ms = Keyword.get(opts, :case_timeout_ms, @default_case_timeout_ms)
    custom_registry = Keyword.get(opts, :custom_registry, %{})

    case_count = length(cases)
    start_time = System.monotonic_time()

    :telemetry.execute(
      [:prismatic, :prompt_library, :evaluation, :start],
      %{case_count: case_count},
      %{}
    )

    case_results =
      cases
      |> Task.async_stream(
        fn evaluation_case -> run_case(evaluation_case, execute_fn, custom_registry) end,
        max_concurrency: max_concurrency,
        timeout: case_timeout_ms,
        on_timeout: :kill_task,
        ordered: true
      )
      |> Enum.zip(cases)
      |> Enum.map(fn
        {{:ok, result}, _evaluation_case} ->
          result

        {{:exit, :timeout}, evaluation_case} ->
          %CaseResult{
            case_id: case_id(evaluation_case),
            outcome: :error,
            error: {:timeout, case_timeout_ms}
          }

        {{:exit, reason}, evaluation_case} ->
          %CaseResult{
            case_id: case_id(evaluation_case),
            outcome: :error,
            error: {:exit, reason}
          }
      end)

    summary = summarize(case_results)
    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :prompt_library, :evaluation, :stop],
      %{duration: duration, pass_rate: summary.pass_rate, total: summary.total},
      %{}
    )

    summary
  end

  # --- per-case execution ---

  defp run_case(evaluation_case, execute_fn, custom_registry) do
    case safe_execute(execute_fn, evaluation_case.variables) do
      {:ok, actual} ->
        assertion_results =
          Enum.map(evaluation_case.assertions, fn assertion ->
            %{
              assertion: assertion,
              result: Assertions.run_assertion(actual, assertion, custom_registry)
            }
          end)

        outcome =
          if Enum.all?(assertion_results, fn %{result: r} -> match?({:pass, _}, r) end) do
            :pass
          else
            :fail
          end

        %CaseResult{
          case_id: evaluation_case.id,
          outcome: outcome,
          assertion_results: assertion_results,
          latency_ms: Map.get(actual, :latency_ms) || Map.get(actual, "latency_ms"),
          usage: Map.get(actual, :usage) || Map.get(actual, "usage")
        }

      {:error, reason} ->
        %CaseResult{
          case_id: evaluation_case.id,
          outcome: :error,
          error: reason
        }
    end
  end

  defp safe_execute(execute_fn, variables) do
    case execute_fn.(variables) do
      {:ok, actual} when is_map(actual) -> {:ok, actual}
      {:error, reason} -> {:error, reason}
      other -> {:error, {:invalid_execute_fn_return, other}}
    end

    # ZERO:BARE_RESCUE_OK - execute_fn is caller-supplied and runs inside a
    # Task; a raise must degrade to a per-case :error, never crash the run.
  rescue
    error -> {:error, {:execute_raised, error}}
  catch
    kind, value -> {:error, {:execute_threw, {kind, value}}}
  end

  defp case_id(%Case{id: id}), do: id
  defp case_id(_other), do: nil

  # --- summary aggregation ---

  defp summarize(case_results) do
    total = length(case_results)
    passed = Enum.count(case_results, &(&1.outcome == :pass))
    failed = Enum.count(case_results, &(&1.outcome == :fail))
    errored = Enum.count(case_results, &(&1.outcome == :error))

    pass_rate = if total == 0, do: 0.0, else: passed / total

    latencies =
      case_results
      |> Enum.reject(&(&1.outcome == :error))
      |> Enum.map(& &1.latency_ms)
      |> Enum.filter(&is_number/1)

    %Summary{
      total: total,
      passed: passed,
      failed: failed,
      errored: errored,
      pass_rate: pass_rate,
      latency_p50_ms: percentile(latencies, 50),
      latency_p95_ms: percentile(latencies, 95),
      total_usage: aggregate_usage(case_results),
      case_results: case_results
    }
  end

  # Nearest-rank percentile over a small sample (no statistics dependency).
  defp percentile([], _p), do: nil

  defp percentile(values, p) when is_list(values) do
    sorted = Enum.sort(values)
    count = length(sorted)
    rank = Float.ceil(p / 100 * count) |> trunc()
    index = rank |> max(1) |> min(count)
    Enum.at(sorted, index - 1)
  end

  defp aggregate_usage(case_results) do
    case_results
    |> Enum.map(& &1.usage)
    |> Enum.filter(&is_map/1)
    |> Enum.reduce(%{input_tokens: 0, output_tokens: 0, total_tokens: 0}, fn usage, acc ->
      %{
        input_tokens: acc.input_tokens + usage_field(usage, :input_tokens),
        output_tokens: acc.output_tokens + usage_field(usage, :output_tokens),
        total_tokens: acc.total_tokens + usage_field(usage, :total_tokens)
      }
    end)
  end

  defp usage_field(usage, key) do
    value = Map.get(usage, key) || Map.get(usage, Atom.to_string(key))
    if is_number(value), do: value, else: 0
  end
end
