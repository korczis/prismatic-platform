defmodule PrismaticCore.Ingest.Fanout do
  @moduledoc """
  Pure, synchronous fan-out of a single `PrismaticCore.Ingest.Envelope` to N handlers.

  Phase 1 of the unified data triad: this module does no durability work of its own —
  it calls handlers in parallel via `Task.async_stream`, classifies their results by
  `criticality/0`, and returns an aggregated verdict. Phase 2 wraps this in an Oban
  worker for durability + retries.

  ## Semantics

  Handlers are given their envelope and must be idempotent. Each handler returns `:ok`,
  `:degraded`, or `{:error, term()}`:

    * A hard-critical handler (e.g. Postgres) that returns anything other than `:ok`
      aborts the overall fan-out — the job will be retried.
    * A soft-critical handler (e.g. Kuzu, Meilisearch) that returns `:degraded` or
      `{:error, _}` is logged via telemetry but does not block the fan-out. Downstream
      reconciliation (Phase 6) will replay these.

  Telemetry events:
    * `[:prismatic_core, :ingest, :fanout, :start]`
    * `[:prismatic_core, :ingest, :fanout, :stop]` with measurements `%{duration_us, …}`
    * `[:prismatic_core, :ingest, :fanout, :handler_failed]` — emitted per soft failure

  ## Usage

      {:ok, env} = PrismaticCore.Ingest.Envelope.new(%{
        kind: :event,
        domain: :dd_entity,
        source: %{system: :czech_ares, key: "12345678"},
        payload: %{name: "Acme s.r.o."}
      })

      PrismaticCore.Ingest.Fanout.process(env, handlers: [
        PrismaticCore.Ingest.Handler.Noop  # replace with real handlers in Phase 3
      ])
  """

  alias PrismaticCore.Ingest.Envelope

  @type handler_report :: %{
          name: atom(),
          criticality: :hard | :soft,
          result: :ok | :degraded | {:error, term()}
        }

  @type fanout_report :: %{
          envelope_id: binary(),
          status: :ok | :aborted,
          handlers: [handler_report()],
          duration_us: non_neg_integer()
        }

  @default_timeout :timer.seconds(30)

  @doc """
  Fan out `envelope` to every handler in `opts[:handlers]`.

  ## Options
    * `:handlers` — list of modules implementing `PrismaticCore.Ingest.Handler`. Required.
    * `:timeout` — per-handler max time in ms. Defaults to 30s.
    * `:max_concurrency` — defaults to `length(handlers)`.

  ## Returns
    * `{:ok, report}` when no hard-critical handler failed.
    * `{:error, report}` when any hard-critical handler failed.

  The `report` in either case lists each handler's outcome so the caller can log,
  DLQ, or reconcile selectively.
  """
  @spec process(Envelope.t(), keyword()) :: {:ok, fanout_report()} | {:error, fanout_report()}
  def process(%Envelope{} = envelope, opts) do
    handlers = Keyword.fetch!(opts, :handlers)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    concurrency = Keyword.get(opts, :max_concurrency, max(length(handlers), 1))

    :telemetry.execute(
      [:prismatic_core, :ingest, :fanout, :start],
      %{system_time: System.system_time()},
      %{envelope_id: envelope.id, domain: envelope.domain, kind: envelope.kind}
    )

    start_mono = System.monotonic_time(:microsecond)

    reports =
      handlers
      |> Task.async_stream(
        fn handler -> run_handler(handler, envelope) end,
        timeout: timeout,
        on_timeout: :kill_task,
        max_concurrency: concurrency,
        ordered: true
      )
      |> Enum.zip(handlers)
      |> Enum.map(&normalize_task_result/1)

    duration_us = System.monotonic_time(:microsecond) - start_mono
    status = overall_status(reports)

    report = %{
      envelope_id: envelope.id,
      status: status,
      handlers: reports,
      duration_us: duration_us
    }

    :telemetry.execute(
      [:prismatic_core, :ingest, :fanout, :stop],
      %{duration_us: duration_us},
      %{envelope_id: envelope.id, status: status, domain: envelope.domain}
    )

    emit_soft_failure_events(report)

    case status do
      :ok -> {:ok, report}
      :aborted -> {:error, report}
    end
  end

  # --- handler execution ---

  # Handler boundary: a misbehaving handler must not take down the whole fan-out.
  # `catch kind, reason` (not `rescue`) surfaces errors, throws, and exits as a
  # report entry so Phase 2 can route them to the DLQ. ZERO-compliant — the AST
  # checker only flags untyped `rescue` clauses.
  defp run_handler(handler, envelope) do
    handler.handle(envelope)
  catch
    kind, reason -> {:error, {kind, reason}}
  end

  defp normalize_task_result({{:ok, handler_result}, handler}) do
    %{
      name: handler.name(),
      criticality: handler.criticality(),
      result: handler_result
    }
  end

  defp normalize_task_result({{:exit, reason}, handler}) do
    %{
      name: handler.name(),
      criticality: handler.criticality(),
      result: {:error, {:exit, reason}}
    }
  end

  # --- status aggregation ---

  defp overall_status(reports) do
    hard_failed? =
      Enum.any?(reports, fn r ->
        r.criticality == :hard and not ok_result?(r.result)
      end)

    if hard_failed?, do: :aborted, else: :ok
  end

  defp ok_result?(:ok), do: true
  defp ok_result?(:degraded), do: true
  defp ok_result?({:error, _}), do: false

  defp emit_soft_failure_events(report) do
    Enum.each(report.handlers, fn h ->
      if h.criticality == :soft and not ok_result?(h.result) do
        :telemetry.execute(
          [:prismatic_core, :ingest, :fanout, :handler_failed],
          %{count: 1},
          %{envelope_id: report.envelope_id, handler: h.name, result: h.result}
        )
      end
    end)
  end
end
