# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
# OTEL:NO_LOGGING_OK - Read-only BEAM introspection
defmodule Prismatic.PrismaticUI.Adapters.RuntimeAdapter do
  @moduledoc """
  Real-data adapter exposing BEAM runtime health as a Prismatic widget.

  Data source: `:erlang.memory/0`, `:erlang.system_info/1`, `Process.list/0`.
  These are always available — this adapter is always `real_data?: true`.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @impl true
  def id, do: :runtime_overview

  @impl true
  def label, do: "BEAM runtime overview"

  @impl true
  def family, do: :runtime

  @impl true
  def capabilities, do: [:refresh, :inspect, :pin, :expand]

  @impl true
  def default_params, do: %{}

  @impl true
  def snapshot(_params) do
    provenance =
      Provenance.real(:runtime, "BEAM :erlang introspection",
        source_module: __MODULE__,
        confidence: 1.0
      )

    metrics = build_metrics(provenance)

    contract =
      WidgetContract.new(%{
        id: :runtime_overview,
        key: "runtime.overview",
        title: "Runtime · BEAM Health",
        subtitle: "Memory, processes, schedulers — live introspection",
        type: :metric_panel,
        family: :runtime,
        variant: :runtime,
        status: :ok,
        capabilities: capabilities(),
        params: %{},
        refresh_interval_ms: 5_000,
        provenance: provenance,
        confidence: 1.0,
        payload: %{metrics: metrics},
        demo?: false
      })

    {:ok, contract}
  rescue
    error in [
      UndefinedFunctionError,
      ArgumentError,
      KeyError,
      MatchError,
      FunctionClauseError,
      RuntimeError,
      ErlangError
    ] ->
      {:error, error}
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp build_metrics(provenance) do
    mem = :erlang.memory()
    procs = length(Process.list())
    schedulers = :erlang.system_info(:schedulers_online)
    total_mb = Float.round(Keyword.get(mem, :total, 0) / 1_048_576, 1)
    processes_mb = Float.round(Keyword.get(mem, :processes, 0) / 1_048_576, 1)

    [
      MetricSnapshot.new(%{
        key: :memory_total_mb,
        label: "Total memory",
        value: total_mb,
        unit: "MB",
        tone: :info,
        confidence: 1.0,
        formatter: :number,
        provenance: provenance
      }),
      MetricSnapshot.new(%{
        key: :memory_processes_mb,
        label: "Process memory",
        value: processes_mb,
        unit: "MB",
        tone: :info,
        confidence: 1.0,
        formatter: :number,
        provenance: provenance
      }),
      MetricSnapshot.new(%{
        key: :processes,
        label: "Processes",
        value: procs,
        unit: nil,
        tone: tone_for_processes(procs),
        confidence: 1.0,
        formatter: :count,
        provenance: provenance
      }),
      MetricSnapshot.new(%{
        key: :schedulers_online,
        label: "Schedulers",
        value: schedulers,
        unit: nil,
        tone: :neutral,
        confidence: 1.0,
        formatter: :count,
        provenance: provenance
      })
    ]
  end

  @doc """
  Maps a BEAM process count to a UI tone bucket.

  Made public so tests can verify the threshold boundaries directly;
  the guard ordering matters because earlier clauses shadow later ones.
  """
  @spec tone_for_processes(non_neg_integer()) :: :good | :warn | :bad
  def tone_for_processes(count) when count > 100_000, do: :bad
  def tone_for_processes(count) when count > 50_000, do: :warn
  def tone_for_processes(count) when is_integer(count) and count >= 0, do: :good
end
