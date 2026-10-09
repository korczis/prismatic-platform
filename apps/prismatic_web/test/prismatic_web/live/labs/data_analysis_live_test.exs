defmodule PrismaticWeb.Labs.DataAnalysisLiveTest do
  @moduledoc """
  Covers the result-table cell formatter of the data analysis lab. It is a pure
  function, so no LiveView is mounted.
  """

  use ExUnit.Case, async: true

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
end
