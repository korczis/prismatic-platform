defmodule PrismaticWeb.Components.PrismaticUI.WidgetInspectorTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.PrismaticUI.WidgetInspector

  alias Prismatic.PrismaticUI.{Provenance, WidgetContract}

  test "renders nothing when widget is nil" do
    assert render_component(&widget_inspector/1, %{widget: nil}) =~ "no widget selected"
  end

  test "renders capabilities, id, family, and confidence" do
    contract =
      WidgetContract.new(%{
        id: :foo,
        key: "foo.bar",
        title: "Foo",
        type: :metric_panel,
        family: :runtime,
        capabilities: [:refresh, :inspect],
        provenance: Provenance.real(:runtime, "demo", confidence: 0.9),
        confidence: 0.9
      })

    html = render_component(&widget_inspector/1, %{widget: contract})

    assert html =~ "Foo"
    assert html =~ "foo.bar"
    assert html =~ "runtime"
    assert html =~ "refresh"
    assert html =~ "inspect"
    assert html =~ "90%"
  end

  test "renders error block when widget has an error" do
    contract =
      WidgetContract.new(%{
        id: :foo,
        key: "foo.bar",
        title: "Foo",
        type: :metric_panel,
        family: :runtime,
        capabilities: [],
        provenance: Provenance.demo("missing"),
        confidence: 0.0
      })
      |> WidgetContract.mark_error(:boom)

    html = render_component(&widget_inspector/1, %{widget: contract})
    assert html =~ "errors"
    assert html =~ ":boom"
  end
end
