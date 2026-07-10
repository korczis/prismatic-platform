# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.AgentAdapter do
  @moduledoc """
  Adapter exposing Prismatic agent / orchestration state.

  Attempts to call `Prismatic.Agents.list/0` (or the canonical registry
  module) at runtime via `Code.ensure_loaded?` to avoid compile-time
  coupling. Falls back to a demo snapshot when the registry is missing.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @candidate_modules [Prismatic.Agents, Prismatic.AgentRegistry, Prismatic.AgentCoordination]

  @impl true
  def id, do: :agent_orchestration

  @impl true
  def label, do: "Agent orchestration"

  @impl true
  def family, do: :orchestration

  @impl true
  def capabilities, do: [:refresh, :inspect, :select, :filter, :drilldown]

  @impl true
  def default_params, do: %{}

  @impl true
  def snapshot(_params) do
    case discover_agents() do
      {:real, module, count} -> {:ok, real_contract(module, count)}
      :unavailable -> {:ok, demo_contract()}
    end
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp discover_agents do
    Enum.find_value(@candidate_modules, :unavailable, fn module ->
      if Code.ensure_loaded?(module) and function_exported?(module, :list, 0) do
        try do
          count = module.list() |> Enum.count()
          {:real, module, count}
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
            nil
        end
      end
    end)
  end

  defp real_contract(module, count) do
    provenance =
      Provenance.real(:agent, "#{inspect(module)}.list/0",
        source_module: module,
        confidence: 0.9
      )

    metric =
      MetricSnapshot.new(%{
        key: :agent_count,
        label: "Registered agents",
        value: count,
        unit: nil,
        tone: :info,
        confidence: 0.9,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :agent_orchestration,
      key: "orchestration.agents",
      title: "Orchestration · Agent registry",
      subtitle: "Live registry count from #{inspect(module)}",
      type: :metric_panel,
      family: :orchestration,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.9,
      payload: %{metrics: [metric]},
      demo?: false
    })
  end

  defp demo_contract do
    provenance =
      Provenance.demo("agent registry module not found",
        source_module: __MODULE__,
        warnings: ["No #{inspect(@candidate_modules)} module exposed list/0 — fallback."]
      )

    metric =
      MetricSnapshot.new(%{
        key: :agent_count,
        label: "Registered agents",
        value: 552,
        unit: nil,
        tone: :warn,
        confidence: 0.0,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :agent_orchestration,
      key: "orchestration.agents",
      title: "Orchestration · Agent registry",
      subtitle: "Demo fallback — registry adapter not wired",
      type: :metric_panel,
      family: :orchestration,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.0,
      payload: %{metrics: [metric]},
      demo?: true
    })
  end
end
