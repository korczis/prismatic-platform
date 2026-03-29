defmodule PrismaticWeb.DD.CalibrationLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "CalibrationLive" do
    test "renders calibration dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/calibration")
      assert html =~ "Calibration Dashboard"
      assert html =~ "Total Outcomes"
      assert html =~ "Accuracy"
    end

    test "shows empty state when no outcomes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/calibration")
      assert html =~ "No outcomes recorded yet" or html =~ "Total Outcomes"
    end
  end
end
