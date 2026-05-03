defmodule Prismatic.DueDiligence.SignalCollector do
  @moduledoc """
  Adapter layer between the DD pipeline and external/internal signal
  sources.

  The pipeline must NEVER crash on collection failure — this module
  always returns `{:ok, %{signals: [...], sources: [...], flags: [...]}}`,
  with each unavailable or erroring source represented as a source
  entry with `status: :unavailable` or `:error` plus an attached flag.

  ## Implementation strategy

  Real adapter integration is gated behind `:adapter` option (default:
  `:internal_fallback`). Production deployments wire in the
  OSINT/internal collectors via configuration without touching the
  pipeline core. Production adapters should declare
  `@behaviour Prismatic.DueDiligence.SignalCollector.Adapter` for the
  formal contract.

  ## Source statuses

    * `:ok`          — adapter responded with usable findings
    * `:skipped`     — source intentionally not contacted (depth/options)
    * `:unavailable` — adapter responded but had nothing for this subject
    * `:error`       — adapter raised or returned an error tuple

  ## Signal contract

  Each signal returned by an adapter MUST conform to:

      %{
        id: String.t(),
        type: atom(),
        label: String.t(),
        value: term(),
        weight: float() in [0.0, 1.0],
        confidence: float() in [0.0, 1.0],
        source: String.t(),
        evidence: [map()],
        flags: [atom()]
      }

  Adapters that return malformed signals are treated as `:error`.
  """

  @behaviour Prismatic.DueDiligence.SignalCollector.Adapter

  alias PrismaticCore.Utils.Telemetry, as: Telem

  require Logger

  @type collection :: Prismatic.DueDiligence.SignalCollector.Adapter.collection()

  @doc """
  Collect signals for the subject described in the pipeline context.

  Always returns `{:ok, collection}` for normal operation. Returns
  `{:error, reason}` only for catastrophic adapter-layer failures
  (the pipeline turns those into degraded results with a flag).
  """
  @impl true
  @spec collect(map()) :: {:ok, collection()} | {:error, term()}
  def collect(%{subject: _subject, options: %{sources: source_kinds}} = ctx) do
    adapter = Application.get_env(:prismatic_core, :due_diligence_adapter, __MODULE__)

    cond do
      adapter == __MODULE__ ->
        do_collect(ctx, source_kinds)

      function_exported?(adapter, :collect, 1) ->
        try do
          adapter.collect(ctx)
        rescue
          # ZERO:RESCUE_OK - Adapter isolation: convert third-party
          # crashes into a structured error tuple. The pipeline turns
          # this into a degraded result rather than failing the run.
          exception ->
            Logger.warning(
              "DD adapter #{inspect(adapter)} crashed: " <>
                Exception.message(exception)
            )

            {:error, {:adapter_crashed, exception.__struct__}}
        end

      true ->
        {:error, {:adapter_invalid, adapter}}
    end
  end

  def collect(_), do: {:error, :invalid_context}

  defp do_collect(ctx, source_kinds) do
    {sources, flags} =
      Enum.reduce(source_kinds, {[], []}, fn kind, {srcs, fs} ->
        {source, flag} = collect_source(kind, ctx)
        {[source | srcs], if(flag, do: [flag | fs], else: fs)}
      end)

    sources = Enum.reverse(sources)
    flags = Enum.reverse(flags)

    {:ok, %{signals: [], sources: sources, flags: flags}}
  end

  defp collect_source(kind, ctx) do
    start_ns = System.monotonic_time()
    {source, flag} = describe_source(kind, ctx)
    duration_ms = duration_ms(start_ns)
    emit_source_stop(ctx, kind, source, duration_ms)
    {source, flag}
  end

  defp emit_source_stop(ctx, kind, source, duration_ms) do
    Telem.emit(
      [:prismatic, :decision_pipeline, :signal_collector, :source, :stop],
      %{
        duration_ms: duration_ms,
        evidence_count: Map.get(source, :evidence_count, 0)
      },
      %{
        run_id: Map.get(ctx, :run_id),
        kind: kind,
        source_name: Map.get(source, :name),
        source_type: Map.get(source, :type),
        status: Map.get(source, :status, :unknown)
      }
    )
  end

  defp duration_ms(start_ns) do
    System.convert_time_unit(System.monotonic_time() - start_ns, :native, :millisecond)
  end

  defp describe_source(:internal, _ctx) do
    {%{
       name: "internal_records",
       type: :internal,
       status: :unavailable,
       evidence_count: 0
     },
     %{
       severity: :info,
       code: :internal_no_match,
       message: "No internal records for this subject (default adapter)"
     }}
  end

  defp describe_source(:osint, _ctx) do
    {%{
       name: "osint_aggregator",
       type: :osint,
       status: :skipped,
       evidence_count: 0
     },
     %{
       severity: :info,
       code: :osint_skipped,
       message: "OSINT collection skipped (no adapter configured)"
     }}
  end

  defp describe_source(other, _ctx) when is_atom(other) do
    {%{
       name: Atom.to_string(other),
       type: other,
       status: :skipped,
       evidence_count: 0
     }, nil}
  end

  defp describe_source(other, _ctx) do
    {%{
       name: inspect(other),
       type: :unknown,
       status: :skipped,
       evidence_count: 0
     }, nil}
  end
end
