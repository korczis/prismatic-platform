defmodule PrismaticWeb.Components.Visualizations.ChartJsTest do
  @moduledoc """
  Component rendering tests for ChartJs visualization component.

  Covers attribute rendering, states, accessibility, theme tokens,
  and hook binding — pattern mirrors chart_container_test.exs.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Visualizations.ChartJs

  describe "chart_js/1 attributes" do
    test "renders with required id attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-1" type="line" />
        """)

      assert html =~ ~s(id="chart-1")
    end

    test "renders with required type attribute in data-config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-2" type="bar" />
        """)

      config = extract_config(html)
      assert config["type"] == "bar"
    end

    test "renders title in heading element" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-3" type="line" title="Sales Data" />
        """)

      assert html =~ "Sales Data"
    end

    test "passes labels to chart config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js
          id="chart-5"
          type="line"
          labels={["Jan", "Feb", "Mar"]}
        />
        """)

      config = extract_config(html)
      assert config["data"]["labels"] == ["Jan", "Feb", "Mar"]
    end

    test "applies custom height class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-7" type="line" height="h-96" />
        """)

      assert html =~ "h-96"
    end
  end

  describe "chart_js/1 loading state" do
    test "renders skeleton when loading is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-9" type="line" loading={true} />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "Loading chart..."
    end

    test "does not render canvas when loading" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-10" type="line" loading={true} />
        """)

      refute html =~ "<canvas"
    end
  end

  describe "chart_js/1 error state" do
    test "renders error message when error is set" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-12" type="line" error="Data unavailable" />
        """)

      assert html =~ "Data unavailable"
    end

    test "does not render canvas when error is set" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-14" type="line" error="Network error" />
        """)

      refute html =~ "<canvas"
    end
  end

  describe "chart_js/1 accessibility" do
    test "wrapper has role=figure" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-17" type="line" title="My Chart" />
        """)

      assert html =~ ~s(role="figure")
    end

    test "wrapper has aria-label with title" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-17b" type="line" title="Revenue Chart" />
        """)

      assert html =~ ~s(aria-label="Revenue Chart")
    end

    test "canvas has aria-hidden attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-16" type="line" />
        """)

      assert html =~ ~s(aria-hidden="true")
    end
  end

  describe "chart_js/1 hook" do
    test "binds VisualizationChartJs hook" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-19" type="line" />
        """)

      assert html =~ ~s(phx-hook="VisualizationChartJs")
    end

    test "includes data-config attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="chart-20" type="line" />
        """)

      assert html =~ "data-config="
    end
  end

  describe "chart_js/1 chart types" do
    test "line chart config has type=line" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="line-1" type="line" />
        """)

      config = extract_config(html)
      assert config["type"] == "line"
    end

    test "bar chart config has type=bar" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="bar-1" type="bar" />
        """)

      config = extract_config(html)
      assert config["type"] == "bar"
    end

    test "pie chart config has type=pie" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="pie-1" type="pie" />
        """)

      config = extract_config(html)
      assert config["type"] == "pie"
    end
  end

  describe "chart_js/1 theme" do
    test "dark theme config includes grid color token" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="dark-1" type="line" theme="dark" />
        """)

      config = extract_config(html)
      assert config["theme"]["grid"] == "rgba(255, 255, 255, 0.06)"
    end

    test "light theme config has different grid color" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="light-1" type="line" theme="light" />
        """)

      config = extract_config(html)
      assert config["theme"]["grid"] == "rgba(0, 0, 0, 0.08)"
    end

    test "theme config includes palette array" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="palette-1" type="line" theme="dark" />
        """)

      config = extract_config(html)
      assert is_list(config["theme"]["palette"])
    end
  end

  defp extract_config(html) do
    case Regex.run(~r/data-config="([^"]*)"/, html) do
      [_, encoded] ->
        encoded
        |> String.replace("&quot;", "\"")
        |> String.replace("&amp;", "&")
        |> String.replace("&#39;", "'")
        |> Jason.decode!()

      _nil ->
        flunk("data-config attribute not found in HTML")
    end
  end
end
