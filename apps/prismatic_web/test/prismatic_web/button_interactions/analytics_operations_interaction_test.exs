defmodule PrismaticWeb.ButtonInteraction.AnalyticsOperationsTest do
  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  @moduledoc """
  STEP 3 - Button interaction tests for route: /analytics/operations

  Tests generated from button inventory analysis.
  These tests ensure interactive elements don't crash when clicked.
  """

  test "clicking 'Refresh Chart' button" do
    {:ok, view, _html} = live(build_conn(), "/analytics/operations")

    result = render_click(view, "refresh_chart")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  test "clicking 'Change Timeframe' button" do
    {:ok, view, _html} = live(build_conn(), "/analytics/operations")

    result = render_click(view, "change_timeframe")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

end
