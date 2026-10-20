defmodule PrismaticWeb.Labs.DataAnalysisLiveTest do
  @moduledoc """
  Covers the result-table cell formatter of the data analysis lab, and the
  performance stats its handle_params/3 assigns.

  DataAnalysisLive has no route and defines handle_params/3, which `live_isolated/3`
  refuses, so the handle_params tests run the callbacks directly: mount/3 on a
  disconnected socket, handle_params/3, then render/1.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias PrismaticWeb.Labs.DataAnalysisLive

  defp html(value, type) do
    value |> DataAnalysisLive.format_cell_value(type) |> Phoenix.HTML.safe_to_string()
  end

  describe "format_cell_value/2 for numbers" do
    test "groups thousands and keeps two decimal places" do
      assert DataAnalysisLive.format_cell_value(1_234_567, "number") == "1,234,567.00"
      assert DataAnalysisLive.format_cell_value(1234.5, "number") == "1,234.50"
      assert DataAnalysisLive.format_cell_value(-42, "number") == "-42.00"
      assert DataAnalysisLive.format_cell_value(0, "number") == "0.00"
    end
  end

  describe "format_cell_value/2 for other column types" do
    test "nil renders a dash placeholder whatever the type" do
      assert html(nil, "number") =~ "—"
      assert html(nil, "date") =~ "—"
    end

    test "dates are normalised and unparsable values pass through" do
      assert DataAnalysisLive.format_cell_value("2026-10-08", "date") == "2026-10-08"
      assert DataAnalysisLive.format_cell_value(~D[2026-10-08], "date") == "2026-10-08"
      assert DataAnalysisLive.format_cell_value("soon", "date") == "soon"
    end

    test "datetimes are rendered to the second" do
      assert DataAnalysisLive.format_cell_value("2026-10-08T12:30:45Z", "datetime") ==
               "2026-10-08 12:30:45"

      assert DataAnalysisLive.format_cell_value("later", "datetime") == "later"
    end

    test "booleans render a coloured badge" do
      assert html(true, "boolean") =~ "bg-green-900"
      assert html(false, "boolean") =~ "bg-red-900"
    end
  end

  defp params_then_render(params) do
    socket = %Phoenix.LiveView.Socket{
      assigns: %{__changed__: %{}, flash: %{}, live_action: :index}
    }

    {:ok, socket} = DataAnalysisLive.mount(%{}, %{}, socket)

    {:noreply, socket} =
      DataAnalysisLive.handle_params(params, "http://localhost/labs/data-analysis", socket)

    html = socket.assigns |> DataAnalysisLive.render() |> rendered_to_string()
    {socket, Floki.parse_fragment!(html)}
  end

  # GitLab #2133: every handle_params/3 clause loads sample data, which replaced
  # :performance_stats with a map without :rows_rendered, so the next render raised
  # KeyError :rows_rendered.
  describe "handle_params/3" do
    test "renders the row count of the loaded sample data for every params shape" do
      for params <- [
            %{},
            %{"preset" => "osint_results"},
            %{"preset" => "investigation_logs"},
            %{"preset" => "entity_relationships"},
            %{"dataset" => "dataset-1"}
          ] do
        {socket, html} = params_then_render(params)

        assert socket.assigns.performance_stats.rows_rendered == 100, inspect(params)
        rows = html |> Floki.find("#data-analysis-rows-rendered") |> Floki.text()
        assert rows =~ ~r/^\s*100\s+rows\s*$/, inspect(params)
      end
    end

    test "says render time is not measured instead of showing a number" do
      {socket, html} = params_then_render(%{})

      assert socket.assigns.performance_stats.render_time == nil
      assert is_integer(socket.assigns.performance_stats.generation_time)
      assert html |> Floki.find("#data-analysis-render-time") |> Floki.text() =~ "not measured"
    end

    test "a search keeps the stats' shape: rows shown, rows loaded, generation time" do
      {socket, _html} = params_then_render(%{})
      generation_time = socket.assigns.performance_stats.generation_time

      {:noreply, socket} =
        DataAnalysisLive.handle_event("search_data", %{"query" => "no-row-matches-this"}, socket)

      html = socket.assigns |> DataAnalysisLive.render() |> rendered_to_string()
      rows = html |> Floki.parse_fragment!() |> Floki.find("#data-analysis-rows-rendered")

      assert %{rows_rendered: 0, row_count: 100, generation_time: ^generation_time} =
               socket.assigns.performance_stats

      assert Floki.text(rows) =~ ~r/^\s*0\s+rows\s*$/
    end
  end
end
