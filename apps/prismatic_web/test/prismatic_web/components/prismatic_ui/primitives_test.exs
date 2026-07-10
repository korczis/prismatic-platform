defmodule PrismaticWeb.Components.PrismaticUI.PrimitivesTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.PrismaticUI.Primitives

  describe "metric_chip/1" do
    test "renders label, value and unit" do
      html =
        render_component(&metric_chip/1, %{
          label: "Latency",
          value: 42,
          unit: "ms",
          tone: :info
        })

      assert html =~ "Latency"
      assert html =~ "42"
      assert html =~ "ms"
      assert html =~ ~s(data-prismatic-metric-chip)
      assert html =~ ~s(data-tone="info")
    end

    test "compact variant renders smaller paddings" do
      html =
        render_component(&metric_chip/1, %{
          label: "X",
          value: 1,
          compact: true
        })

      assert html =~ "px-3"
    end

    test "renders trend glyph when trend is provided" do
      assert render_component(&metric_chip/1, %{label: "x", value: 1, trend: :up}) =~ "▲"
      assert render_component(&metric_chip/1, %{label: "x", value: 1, trend: :down}) =~ "▼"
    end
  end

  describe "status_pill/1" do
    test "renders status and humanised label" do
      html = render_component(&status_pill/1, %{status: :online})

      assert html =~ "online"
      assert html =~ ~s(data-status="online")
    end

    test "renders pulse dot when pulse is true" do
      html = render_component(&status_pill/1, %{status: :running, pulse: true})
      assert html =~ "animate-ping"
    end

    test "supports custom label" do
      html = render_component(&status_pill/1, %{status: :critical, label: "page!"})
      assert html =~ "page!"
    end
  end

  describe "signal_meter/1" do
    test "clamps values above 100 to 100" do
      html = render_component(&signal_meter/1, %{label: "Confidence", value: 250})
      assert html =~ ~s(data-value="100")
      assert html =~ "width: 100%"
    end

    test "clamps negative values to 0" do
      html = render_component(&signal_meter/1, %{label: "Confidence", value: -5})
      assert html =~ ~s(data-value="0")
      assert html =~ "width: 0%"
    end

    test "renders integer percent" do
      html = render_component(&signal_meter/1, %{label: "Confidence", value: 73})
      assert html =~ ~s(data-value="73")
      assert html =~ "73%"
    end
  end

  describe "doctrine_badge/1" do
    test "renders uppercase badge with tone" do
      html = render_component(&doctrine_badge/1, %{label: "GRAPH NATIVE", tone: :violet})
      assert html =~ "GRAPH NATIVE"
      assert html =~ ~s(data-tone="violet")
    end
  end
end
