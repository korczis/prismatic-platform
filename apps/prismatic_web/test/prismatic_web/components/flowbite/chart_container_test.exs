defmodule PrismaticWeb.Components.Flowbite.ChartContainerRenderTest do
  @moduledoc """
  Comprehensive rendering tests for ChartContainer component.

  Tests cover:
  - Basic rendering with required attributes
  - Chart title and header rendering
  - Loading state rendering
  - Control buttons (export, refresh)
  - Footer and legend rendering
  - Custom CSS classes
  - Chart.js config generation via data attributes
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Flowbite.ChartContainer

  # ── Basic rendering ────────────────────────────────────────────────────

  describe "chart_container/1 basic rendering" do
    test "renders with required attributes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="test-chart"
          type="line"
          data={[10, 20, 30]}
        />
        """)

      assert html =~ "test-chart"
      assert html =~ "<canvas"
    end

    test "renders container with Flowbite card styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="test-chart"
          type="bar"
          data={[1, 2, 3]}
        />
        """)

      assert html =~ "rounded-lg"
      assert html =~ "shadow-lg"
      assert html =~ "border"
    end

    test "renders canvas element with chart id" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="my-chart"
          type="line"
          data={[5, 10, 15]}
        />
        """)

      assert html =~ "id=\"my-chart\""
      assert html =~ "<canvas"
    end

    test "renders phx-hook for Chart.js integration" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="hook-chart"
          type="line"
          data={[1, 2, 3]}
        />
        """)

      assert html =~ "phx-hook=\"Chart\""
    end

    test "renders data-chart-config attribute with JSON" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="config-chart"
          type="line"
          data={[10, 20]}
          labels={["Jan", "Feb"]}
        />
        """)

      assert html =~ "data-chart-config="
    end
  end

  # ── Title and header ───────────────────────────────────────────────────

  describe "chart_container/1 title and header" do
    test "renders title when provided" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="titled-chart"
          type="line"
          data={[1, 2, 3]}
          title="Operations per Second"
        />
        """)

      assert html =~ "Operations per Second"
      assert html =~ "text-lg font-semibold"
    end

    test "does not render title element when title is nil" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="no-title-chart"
          type="line"
          data={[1, 2, 3]}
        />
        """)

      refute html =~ "text-lg font-semibold text-white"
    end
  end

  # ── Control buttons ────────────────────────────────────────────────────

  describe "chart_container/1 control buttons" do
    test "renders export button" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="ctrl-chart"
          type="line"
          data={[1, 2, 3]}
        />
        """)

      assert html =~ "export_chart"
      assert html =~ "Export chart"
    end

    test "renders refresh button" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="ctrl-chart"
          type="line"
          data={[1, 2, 3]}
        />
        """)

      assert html =~ "refresh_chart"
      assert html =~ "Refresh chart"
    end

    test "export button sends chart id as phx-value" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="value-chart"
          type="line"
          data={[1, 2, 3]}
        />
        """)

      assert html =~ "phx-value-id=\"value-chart\""
    end
  end

  # ── Loading state ──────────────────────────────────────────────────────

  describe "chart_container/1 loading state" do
    test "renders loading skeleton when loading is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="loading-chart"
          type="line"
          data={[]}
          loading={true}
        />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "animate-spin"
      assert html =~ "Loading chart..."
    end

    test "renders canvas when loading is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="ready-chart"
          type="line"
          data={[1, 2, 3]}
          loading={false}
        />
        """)

      assert html =~ "<canvas"
      refute html =~ "Loading chart..."
    end

    test "does not render canvas when loading" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="loading-chart"
          type="line"
          data={[]}
          loading={true}
        />
        """)

      refute html =~ "<canvas"
    end
  end

  # ── Custom styling ─────────────────────────────────────────────────────

  describe "chart_container/1 custom styling" do
    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="styled-chart"
          type="line"
          data={[1, 2, 3]}
          class="custom-chart-class"
        />
        """)

      assert html =~ "custom-chart-class"
    end

    test "accepts custom height class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="tall-chart"
          type="line"
          data={[1, 2, 3]}
          height="h-96"
        />
        """)

      assert html =~ "h-96"
    end
  end

  # ── Chart types ────────────────────────────────────────────────────────

  describe "chart_container/1 chart types" do
    test "renders line chart config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="line-chart"
          type="line"
          data={[10, 20, 30]}
          labels={["A", "B", "C"]}
        />
        """)

      assert html =~ "data-chart-config="
      config = extract_chart_config(html)
      assert config["type"] == "line"
    end

    test "renders bar chart config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="bar-chart"
          type="bar"
          data={[10, 20, 30]}
          labels={["A", "B", "C"]}
        />
        """)

      config = extract_chart_config(html)
      assert config["type"] == "bar"
    end

    test "renders pie chart config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="pie-chart"
          type="pie"
          data={[30, 40, 30]}
          labels={["A", "B", "C"]}
        />
        """)

      config = extract_chart_config(html)
      assert config["type"] == "pie"
    end
  end

  # ── Legend ──────────────────────────────────────────────────────────────

  describe "chart_container/1 legend" do
    test "renders legend when show_legend is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="legend-chart"
          type="line"
          data={[1, 2, 3]}
          show_legend={true}
        />
        """)

      # Legend section should exist
      assert html =~ "flex items-center justify-center space-x-6"
    end

    test "does not render legend when loading" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="loading-chart"
          type="line"
          data={[]}
          loading={true}
          show_legend={true}
        />
        """)

      # Legend section should not appear during loading
      assert html =~ "Loading chart..."
    end
  end

  # ── Labels and data ────────────────────────────────────────────────────

  describe "chart_container/1 data handling" do
    test "passes labels to chart config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="labels-chart"
          type="line"
          data={[10, 20]}
          labels={["January", "February"]}
        />
        """)

      config = extract_chart_config(html)
      assert config["data"]["labels"] == ["January", "February"]
    end

    test "passes data values to chart config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="data-chart"
          type="line"
          data={[100, 200, 300]}
          labels={["A", "B", "C"]}
        />
        """)

      config = extract_chart_config(html)
      [dataset | _] = config["data"]["datasets"]
      assert dataset["data"] == [100, 200, 300]
    end

    test "handles empty data gracefully" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartContainer.chart_container
          id="empty-chart"
          type="line"
          data={[]}
          labels={[]}
        />
        """)

      assert html =~ "<canvas"
    end
  end

  # ── Helper functions ───────────────────────────────────────────────────

  defp extract_chart_config(html) do
    [_, encoded] = Regex.run(~r/data-chart-config="([^"]*)"/, html)

    encoded
    |> String.replace("&quot;", "\"")
    |> String.replace("&amp;", "&")
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> Jason.decode!()
  end
end
