defmodule PrismaticWeb.Components.Visualizations.ChartVisualizerHookTest do
  @moduledoc """
  Hook logic validation for VisualizationChartJs.

  Tests the server-side config generation that feeds the JS hook.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.Visualizations.ChartJs
  alias PrismaticWeb.DashboardTheme

  describe "build_config/1 — mount payload" do
    test "returns valid JSON string" do
      config = ChartJs.build_config(%{type: "line", datasets: [], labels: []})
      assert is_binary(config)
      assert {:ok, _} = Jason.decode(config)
    end

    test "config top-level keys match Chart.js API" do
      decoded = ChartJs.build_config(%{type: "line", datasets: [], labels: []}) |> Jason.decode!()
      assert Map.has_key?(decoded, "type")
      assert Map.has_key?(decoded, "data")
      assert Map.has_key?(decoded, "options")
      assert Map.has_key?(decoded, "theme")
    end

    test "type is preserved in config" do
      for type <- ["line", "bar", "pie", "doughnut", "radar"] do
        decoded = ChartJs.build_config(%{type: type, datasets: [], labels: []}) |> Jason.decode!()
        assert decoded["type"] == type
      end
    end

    test "labels are passed through to data.labels" do
      decoded =
        ChartJs.build_config(%{
          type: "line",
          datasets: [],
          labels: ["Q1", "Q2", "Q3", "Q4"]
        })
        |> Jason.decode!()

      assert decoded["data"]["labels"] == ["Q1", "Q2", "Q3", "Q4"]
    end

    test "options includes responsive: true" do
      decoded = ChartJs.build_config(%{type: "line", datasets: [], labels: []}) |> Jason.decode!()
      assert decoded["options"]["responsive"] == true
    end

    test "pie chart has no scales" do
      decoded =
        ChartJs.build_config(%{type: "pie", datasets: [], labels: []}) |> Jason.decode!()

      assert decoded["options"]["scales"] == %{}
    end

    test "line chart has x and y scales" do
      decoded =
        ChartJs.build_config(%{type: "line", datasets: [], labels: []}) |> Jason.decode!()

      assert Map.has_key?(decoded["options"]["scales"], "x")
      assert Map.has_key?(decoded["options"]["scales"], "y")
    end

    test "show_legend: false hides legend" do
      decoded =
        ChartJs.build_config(%{type: "line", datasets: [], labels: [], show_legend: false})
        |> Jason.decode!()

      assert decoded["options"]["plugins"]["legend"]["display"] == false
    end
  end

  describe "theme_tokens/1 — dark theme" do
    test "returns map with required keys" do
      tokens = ChartJs.theme_tokens(:dark)
      assert Map.has_key?(tokens, :grid)
      assert Map.has_key?(tokens, :text)
      assert Map.has_key?(tokens, :palette)
      assert Map.has_key?(tokens, :palette_extended)
      assert Map.has_key?(tokens, :bg)
    end

    test "grid color matches DashboardTheme" do
      tokens = ChartJs.theme_tokens(:dark)
      assert tokens.grid == DashboardTheme.chart_grid_color()
    end

    test "text color matches DashboardTheme" do
      tokens = ChartJs.theme_tokens(:dark)
      assert tokens.text == DashboardTheme.chart_text_color()
    end

    test "dark and light themes return different grid colors" do
      dark = ChartJs.theme_tokens(:dark)
      light = ChartJs.theme_tokens(:light)
      assert dark.grid != light.grid
    end

    test "dark theme is default when string 'dark' passed" do
      dark_atom = ChartJs.theme_tokens(:dark)
      dark_string = ChartJs.theme_tokens("dark")
      assert dark_atom == dark_string
    end
  end

  describe "build_config/1 — dataset enrichment" do
    test "enriches datasets with DashboardTheme border color" do
      decoded =
        ChartJs.build_config(%{
          type: "line",
          datasets: [%{label: "Series A", data: [1, 2, 3]}],
          labels: []
        })
        |> Jason.decode!()

      dataset = hd(decoded["data"]["datasets"])
      expected = DashboardTheme.chart_series_colors(0).border
      assert dataset["borderColor"] == expected
    end

    test "enriches datasets with DashboardTheme background color" do
      decoded =
        ChartJs.build_config(%{
          type: "line",
          datasets: [%{label: "Series A", data: [1, 2, 3]}],
          labels: []
        })
        |> Jason.decode!()

      dataset = hd(decoded["data"]["datasets"])
      expected = DashboardTheme.chart_series_colors(0).background
      assert dataset["backgroundColor"] == expected
    end

    test "preserves existing dataset label" do
      decoded =
        ChartJs.build_config(%{
          type: "bar",
          datasets: [%{label: "Revenue", data: [100, 200]}],
          labels: []
        })
        |> Jason.decode!()

      dataset = hd(decoded["data"]["datasets"])
      assert dataset["label"] == "Revenue"
    end
  end
end
