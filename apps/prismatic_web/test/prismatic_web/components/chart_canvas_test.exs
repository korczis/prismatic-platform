defmodule PrismaticWeb.Components.ChartCanvasTest do
  @moduledoc false
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.Components.ChartCanvas

  describe "chart_canvas/1 — bare (no height wrapper)" do
    test "renders canvas with id, phx-hook, and default class" do
      html = render_component(&ChartCanvas.chart_canvas/1, id: "x", hook: "MyHook")

      assert html =~ ~s(id="x")
      assert html =~ ~s(phx-hook="MyHook")
      assert html =~ ~s(class="w-full h-full")
      assert html =~ "<canvas"
      refute html =~ "<div"
    end

    test "respects explicit class override" do
      html =
        render_component(&ChartCanvas.chart_canvas/1,
          id: "x",
          hook: "MyHook",
          class: "h-32 w-32"
        )

      assert html =~ ~s(class="h-32 w-32")
    end
  end

  describe "chart_canvas/1 — with height wrapper" do
    test "wraps canvas in div with height class" do
      html =
        render_component(&ChartCanvas.chart_canvas/1,
          id: "y",
          hook: "OtherHook",
          height: "h-64"
        )

      assert html =~ ~s(<div class="h-64">)
      assert html =~ ~s(<canvas id="y" phx-hook="OtherHook")
      assert html =~ "</div>"
    end

    test "canvas keeps its own class even with wrapper" do
      html =
        render_component(&ChartCanvas.chart_canvas/1,
          id: "z",
          hook: "Z",
          class: "w-full",
          height: "h-48"
        )

      assert html =~ ~s(<div class="h-48">)
      assert html =~ ~s(class="w-full")
    end
  end

  describe "chart_canvas/1 — passthrough attrs" do
    test "phx-update is passed through via :rest global" do
      html =
        render_component(&ChartCanvas.chart_canvas/1,
          id: "x",
          hook: "H",
          "phx-update": "ignore"
        )

      assert html =~ ~s(phx-update="ignore")
    end
  end
end
