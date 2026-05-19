# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.TelemetryAdapter do
  @moduledoc """
  Adapter exposing Prismatic telemetry events.

  Attempts to read the locally-installed `:telemetry` registry. Returns
  a real snapshot listing currently-known event prefixes when telemetry
  is loaded; falls back to a demo snapshot listing the events Prismatic
  is *expected* to emit when the source is unreachable.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @impl true
  def id, do: :telemetry_surface

  @impl true
  def label, do: "Telemetry surface"

  @impl true
  def family, do: :runtime

  @impl true
  def capabilities, do: [:refresh, :inspect, :filter]

  @impl true
  def default_params, do: %{}

  @impl true
  def snapshot(_params) do
    case discover_telemetry() do
      {:real, handler_count} ->
        {:ok, real_contract(handler_count)}

      :unavailable ->
        {:ok, demo_contract()}
    end
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp discover_telemetry do
    if Code.ensure_loaded?(:telemetry) and function_exported?(:telemetry, :list_handlers, 1) do
      try do
        count = :telemetry.list_handlers([]) |> length()
        {:real, count}
      rescue
        _e in [
          UndefinedFunctionError,
          ArgumentError,
          KeyError,
          MatchError,
          FunctionClauseError,
          RuntimeError,
          ErlangError
        ] ->
          :unavailable
      end
    else
      :unavailable
    end
  end

  defp real_contract(handler_count) do
    provenance =
      Provenance.real(:telemetry, ":telemetry handler registry",
        source_module: :telemetry,
        confidence: 0.95
      )

    metric =
      MetricSnapshot.new(%{
        key: :telemetry_handlers,
        label: "Telemetry handlers",
        value: handler_count,
        unit: nil,
        tone: :info,
        confidence: 0.95,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :telemetry_surface,
      key: "telemetry.surface",
      title: "Telemetry · Handler surface",
      subtitle: "Live handler count from :telemetry registry",
      type: :metric_panel,
      family: :runtime,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.95,
      payload: %{metrics: [metric]},
      demo?: false
    })
  end

  defp demo_contract do
    provenance =
      Provenance.demo("telemetry registry unavailable",
        source_module: __MODULE__,
        warnings: [":telemetry not loaded — wire a real handler registry to upgrade."]
      )

    metric =
      MetricSnapshot.new(%{
        key: :telemetry_handlers,
        label: "Telemetry handlers",
        value: 0,
        unit: nil,
        tone: :warn,
        confidence: 0.0,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :telemetry_surface,
      key: "telemetry.surface",
      title: "Telemetry · Handler surface",
      subtitle: "Demo fallback — telemetry source not wired",
      type: :metric_panel,
      family: :runtime,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.0,
      payload: %{metrics: [metric]},
      demo?: true
    })
  end
end
