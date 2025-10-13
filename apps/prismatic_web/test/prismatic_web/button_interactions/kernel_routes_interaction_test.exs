defmodule PrismaticWeb.ButtonInteraction.KernelRoutesTest do
  @moduledoc """
  STEP 3 - Button interaction tests for route: /kernel/routes

  Tests generated from button inventory analysis.
  These tests ensure interactive elements don't crash when clicked.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "clicking 'Generate Snapshot' button" do
    {:ok, view, _html} = live(build_conn(), "/kernel/routes")

    result = render_click(view, "generate_snapshot")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  test "clicking 'Analyze Coverage' button" do
    {:ok, view, _html} = live(build_conn(), "/kernel/routes")

    result = render_click(view, "analyze_coverage")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  test "clicking 'Scaffold Tests' button" do
    {:ok, view, _html} = live(build_conn(), "/kernel/routes")

    result = render_click(view, "scaffold_tests")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end
end
