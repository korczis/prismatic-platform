defmodule PrismaticWeb.Components.Visualizations.ChartIntegrationTest do
  @moduledoc """
  Integration tests: component renders → config round-trip → hook ready.

  Validates the full server-side path from LiveView assigns through HTML
  rendering to the JSON payload the VisualizationChartJs hook consumes.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Visualizations.ChartJs
  alias PrismaticWeb.DashboardTheme

  describe "component → hook initialization" do
    test "rendered HTML contains hook binding and valid config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js
          id="int-1"
          type="line"
          title="Integration Test"
          datasets={[%{label: "Data", data: [10, 20, 30]}]}
          labels={["A", "B", "C"]}
        />
        """)

      assert html =~ ~s(phx-hook="VisualizationChartJs")
      config = extract_config(html)
      assert config["type"] == "line"
      assert config["data"]["labels"] == ["A", "B", "C"]
    end

    test "wrapper id follows convention X-chart" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="int-2" type="bar" />
        """)

      assert html =~ ~s(id="int-2-chart")
    end

    test "canvas id matches component id attr" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="int-3" type="bar" />
        """)

      assert html =~ ~s(id="int-3")
      assert html =~ "<canvas"
    end
  end

  describe "config round-trip — build_config/1 ↔ rendered HTML" do
    test "direct build_config/1 matches embedded data-config" do
      assigns_map = %{
        type: "line",
        datasets: [%{label: "Series", data: [5, 15, 25]}],
        labels: ["X", "Y", "Z"],
        theme: "dark",
        show_legend: true,
        show_grid: true
      }

      direct_config = Jason.decode!(ChartJs.build_config(assigns_map))

      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js
          id="rt-1"
          type="line"
          datasets={[%{label: "Series", data: [5, 15, 25]}]}
          labels={["X", "Y", "Z"]}
          theme="dark"
          show_legend={true}
          show_grid={true}
        />
        """)

      html_config = extract_config(html)
      assert direct_config["type"] == html_config["type"]
      assert direct_config["data"]["labels"] == html_config["data"]["labels"]
    end

    test "theme switch changes grid color in embedded config" do
      assigns = %{}

      dark_html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="theme-dark" type="line" theme="dark" />
        """)

      light_html =
        rendered_to_string(~H"""
        <ChartJs.chart_js id="theme-light" type="line" theme="light" />
        """)

      dark_config = extract_config(dark_html)
      light_config = extract_config(light_html)

      assert dark_config["theme"]["grid"] != light_config["theme"]["grid"]
    end

    test "dataset colors in config match DashboardTheme tokens" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ChartJs.chart_js
          id="color-1"
          type="line"
          datasets={[%{label: "A", data: [1, 2]}]}
        />
        """)

      config = extract_config(html)
      dataset = hd(config["data"]["datasets"])

      expected_border = DashboardTheme.chart_series_colors(0).border
      assert dataset["borderColor"] == expected_border
    end
  end

  describe "performance" do
    test "component render completes under 250ms" do
      assigns = %{}

      {micros, _html} =
        :timer.tc(fn ->
          rendered_to_string(~H"""
          <ChartJs.chart_js
            id="perf-1"
            type="line"
            title="Performance Test"
            datasets={[%{label: "Series", data: Enum.to_list(1..50)}]}
            labels={Enum.map(1..50, &"Label #{&1}")}
          />
          """)
        end)

      assert micros < 250_000, "Render took #{div(micros, 1000)}ms, expected <250ms"
    end

    test "build_config/1 completes under 100ms" do
      {micros, _config} =
        :timer.tc(fn ->
          ChartJs.build_config(%{
            type: "line",
            datasets: Enum.map(1..10, &%{label: "Series #{&1}", data: Enum.to_list(1..100)}),
            labels: Enum.map(1..100, &"L#{&1}"),
            theme: "dark",
            show_legend: true,
            show_grid: true
          })
        end)

      assert micros < 100_000, "build_config/1 took #{div(micros, 1000)}ms, expected <100ms"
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
        flunk("data-config attribute not found in HTML:\n#{html}")
    end
  end
end
