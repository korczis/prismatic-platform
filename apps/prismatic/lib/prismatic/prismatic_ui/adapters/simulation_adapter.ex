# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.SimulationAdapter do
  @moduledoc """
  Adapter exposing Monte Carlo / bifurcation simulation surface.

  Tries canonical simulation modules. Falls back to a demo summary
  snapshot when no source is reachable. Each variant (`:monte_carlo` vs
  `:bifurcation`) is registered separately by the registry.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @candidate_modules [
    Prismatic.MonteCarlo,
    Prismatic.Bifurcation,
    Prismatic.Simulation,
    PrismaticMonteCarlo,
    PrismaticBifurcation
  ]

  @impl true
  def id, do: :monte_carlo_surface

  @impl true
  def label, do: "Monte Carlo simulation surface"

  @impl true
  def family, do: :simulation

  @impl true
  def capabilities, do: [:refresh, :simulate, :inspect, :drilldown]

  @impl true
  def default_params, do: %{variant: :monte_carlo}

  @impl true
  def snapshot(params) do
    variant = Map.get(params || %{}, :variant, :monte_carlo)

    case discover_sim(variant) do
      {:real, module, scenarios} -> {:ok, real_contract(module, variant, scenarios)}
      :unavailable -> {:ok, demo_contract(variant)}
    end
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp discover_sim(_variant) do
    Enum.find_value(@candidate_modules, :unavailable, fn module ->
      if Code.ensure_loaded?(module) and function_exported?(module, :scenarios, 0) do
        try do
          {:real, module, module.scenarios()}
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

  defp real_contract(module, variant, scenarios) do
    provenance =
      Provenance.real(:simulation, "#{inspect(module)} simulation registry",
        source_module: module,
        confidence: 0.85
      )

    count = if is_list(scenarios), do: length(scenarios), else: 0

    metric =
      MetricSnapshot.new(%{
        key: :"#{variant}_scenarios",
        label: "Scenarios",
        value: count,
        unit: nil,
        tone: :info,
        confidence: 0.85,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :"#{variant}_surface",
      key: "simulation.#{variant}",
      title: "Simulation · #{titlecase(variant)}",
      subtitle: "Live scenario registry from #{inspect(module)}",
      type: :simulation_panel,
      family: :simulation,
      variant: variant,
      status: :ok,
      capabilities: capabilities(),
      params: %{variant: variant},
      provenance: provenance,
      confidence: 0.85,
      payload: %{metrics: [metric], scenarios: scenarios},
      demo?: false
    })
  end

  defp demo_contract(variant) do
    provenance =
      Provenance.demo("simulation source for #{variant} not reachable",
        source_module: __MODULE__,
        warnings: ["Tried #{inspect(@candidate_modules)} — wire one to enable real scenarios."]
      )

    metric =
      MetricSnapshot.new(%{
        key: :"#{variant}_scenarios",
        label: "Scenarios",
        value: 0,
        unit: nil,
        tone: :warn,
        confidence: 0.0,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :"#{variant}_surface",
      key: "simulation.#{variant}",
      title: "Simulation · #{titlecase(variant)}",
      subtitle: "Demo fallback — simulation adapter not wired",
      type: :simulation_panel,
      family: :simulation,
      variant: variant,
      status: :ok,
      capabilities: capabilities(),
      params: %{variant: variant},
      provenance: provenance,
      confidence: 0.0,
      payload: %{metrics: [metric], scenarios: []},
      demo?: true
    })
  end

  defp titlecase(variant) do
    variant
    |> Atom.to_string()
    |> String.split("_")
    |> Enum.map_join(" ", &String.capitalize/1)
  end
end
