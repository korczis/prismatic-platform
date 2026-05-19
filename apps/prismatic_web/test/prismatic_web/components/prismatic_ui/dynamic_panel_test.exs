defmodule PrismaticWeb.Components.PrismaticUI.DynamicPanelTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.PrismaticUI.DynamicPanel

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  defp build_widget(opts \\ []) do
    prov = Keyword.get(opts, :provenance, Provenance.real(:runtime, "BEAM stats", confidence: 1.0))

    metrics =
      Keyword.get(opts, :metrics, [
        MetricSnapshot.new(%{
          key: :memory,
          label: "Memory",
          value: 256,
          unit: "MB",
          tone: :info,
          provenance: prov
        })
      ])

    WidgetContract.new(%{
      id: Keyword.get(opts, :id, :runtime_overview),
      key: "runtime.overview",
      title: Keyword.get(opts, :title, "Runtime · BEAM Health"),
      subtitle: Keyword.get(opts, :subtitle, "Memory, processes — live"),
      type: :metric_panel,
      family: :runtime,
      capabilities: [:refresh, :inspect, :pin],
      provenance: prov,
      payload: %{metrics: metrics},
      demo?: Keyword.get(opts, :demo?, false)
    })
  end

  test "renders widget title, subtitle, and family eyebrow" do
    html = render_component(&dynamic_panel/1, %{widget: build_widget()})

    assert html =~ "Runtime · BEAM Health"
    assert html =~ "Memory, processes — live"
    assert html =~ "runtime"
  end

  test "renders metric chips inside the body" do
    html = render_component(&dynamic_panel/1, %{widget: build_widget()})

    assert html =~ "Memory"
    assert html =~ "256"
    assert html =~ "MB"
  end

  test "renders refresh / inspect / pin capability buttons" do
    html = render_component(&dynamic_panel/1, %{widget: build_widget()})

    assert html =~ ~s(phx-click="refresh_widget")
    assert html =~ ~s(phx-click="inspect_widget")
    assert html =~ ~s(phx-click="pin_widget")
  end

  test "renders provenance source label" do
    html = render_component(&dynamic_panel/1, %{widget: build_widget()})
    assert html =~ "RUNTIME"
  end

  test "demo widget surfaces DEMO FALLBACK label" do
    widget =
      build_widget(
        demo?: true,
        provenance: Provenance.demo("test fallback", source_module: __MODULE__)
      )

    html = render_component(&dynamic_panel/1, %{widget: widget})
    assert html =~ "DEMO FALLBACK"
    assert html =~ "runtime · demo"
  end
end
