defmodule PrismaticWeb.ButtonInteraction.DashboardTest do
  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  @moduledoc """
  STEP 3 - Button interaction tests for route: /dashboard

  Tests generated from button inventory analysis.
  These tests ensure interactive elements don't crash when clicked.
  """

  test "clicking 'Refresh Metrics' button" do
    {:ok, view, _html} = live(build_conn(), "/dashboard")

    result = render_click(view, "refresh_metrics")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  test "clicking 'Export Data' button" do
    {:ok, view, _html} = live(build_conn(), "/dashboard")

    result = render_click(view, "export_data")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  test "clicking 'View All Adapters' link with phx-click" do
    {:ok, view, _html} = live(build_conn(), "/dashboard")

    result = render_click(view, "navigate")
    assert is_binary(result) or is_map(result)
  end

end
