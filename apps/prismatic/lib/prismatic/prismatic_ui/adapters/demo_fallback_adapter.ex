# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.DemoFallbackAdapter do
  @moduledoc """
  Pure-demo adapter used when:

    1. A widget has no real source yet (placeholder slot).
    2. Tests need a guaranteed demo widget to assert the DEMO FALLBACK
       UI marker.

  Every contract emitted carries `provenance.demo? = true` and a warning
  that the UI must surface visibly.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @impl true
  def id, do: :demo_fallback

  @impl true
  def label, do: "Demo fallback widget"

  @impl true
  def family, do: :runtime

  @impl true
  def capabilities, do: [:refresh, :inspect]

  @impl true
  def default_params, do: %{}

  @impl true
  def snapshot(_params) do
    provenance =
      Provenance.demo("explicit demo adapter",
        source_module: __MODULE__,
        warnings: ["This widget is a hard-coded demo placeholder. Replace with a real adapter."]
      )

    metric =
      MetricSnapshot.new(%{
        key: :demo_value,
        label: "Demo signal",
        value: 42,
        unit: nil,
        tone: :violet,
        confidence: 0.0,
        formatter: :number,
        provenance: provenance
      })

    contract =
      WidgetContract.new(%{
        id: :demo_fallback,
        key: "demo.fallback",
        title: "Demo · Fallback widget",
        subtitle: "Contract-valid placeholder — replace with a real adapter",
        type: :metric_panel,
        family: :runtime,
        status: :ok,
        capabilities: capabilities(),
        provenance: provenance,
        confidence: 0.0,
        payload: %{metrics: [metric]},
        demo?: true
      })

    {:ok, contract}
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}
end
