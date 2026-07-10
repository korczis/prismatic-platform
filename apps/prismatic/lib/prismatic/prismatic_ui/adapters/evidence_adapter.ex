# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.EvidenceAdapter do
  @moduledoc """
  Adapter exposing the Prismatic evidence / provenance chain.

  Tries canonical evidence-store modules. Falls back to a demo summary
  describing the expected contract when no source is reachable.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @candidate_modules [Prismatic.Evidence, Prismatic.EvidenceChain, Prismatic.Audit]

  @impl true
  def id, do: :evidence_chain

  @impl true
  def label, do: "Evidence chain"

  @impl true
  def family, do: :evidence

  @impl true
  def capabilities, do: [:refresh, :inspect, :drilldown]

  @impl true
  def default_params, do: %{}

  @impl true
  def snapshot(_params) do
    case discover_evidence() do
      {:real, module, count} -> {:ok, real_contract(module, count)}
      :unavailable -> {:ok, demo_contract()}
    end
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp discover_evidence do
    Enum.find_value(@candidate_modules, :unavailable, fn module ->
      cond do
        Code.ensure_loaded?(module) and function_exported?(module, :count, 0) ->
          try_call(module, :count)

        Code.ensure_loaded?(module) and function_exported?(module, :entries_count, 0) ->
          try_call(module, :entries_count)

        true ->
          nil
      end
    end)
  end

  defp try_call(module, fun) do
    try do
      count = apply(module, fun, [])
      if is_integer(count), do: {:real, module, count}, else: nil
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

  defp real_contract(module, count) do
    provenance =
      Provenance.real(:evidence, "#{inspect(module)} ledger",
        source_module: module,
        confidence: 0.9
      )

    metric =
      MetricSnapshot.new(%{
        key: :evidence_entries,
        label: "Evidence entries",
        value: count,
        unit: nil,
        tone: :info,
        confidence: 0.9,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :evidence_chain,
      key: "evidence.chain",
      title: "Evidence · Provenance ledger",
      subtitle: "Live entry count from #{inspect(module)}",
      type: :metric_panel,
      family: :evidence,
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
      Provenance.demo("no evidence-store module reachable",
        source_module: __MODULE__,
        warnings: ["Tried #{inspect(@candidate_modules)} — wire one to enable real evidence."]
      )

    metric =
      MetricSnapshot.new(%{
        key: :evidence_entries,
        label: "Evidence entries",
        value: 0,
        unit: nil,
        tone: :warn,
        confidence: 0.0,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :evidence_chain,
      key: "evidence.chain",
      title: "Evidence · Provenance ledger",
      subtitle: "Demo fallback — evidence adapter not wired",
      type: :metric_panel,
      family: :evidence,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.0,
      payload: %{metrics: [metric]},
      demo?: true
    })
  end
end
