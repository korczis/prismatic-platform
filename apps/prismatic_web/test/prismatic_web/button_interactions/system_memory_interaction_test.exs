defmodule PrismaticWeb.ButtonInteraction.SystemMemoryTest do
  @moduledoc """
  STEP 3 - Button interaction tests for route: /system/memory

  Tests generated from button inventory analysis.
  These tests ensure interactive elements don't crash when clicked.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "clicking 'Refresh' button" do
    {:ok, view, _html} = live(build_conn(), "/system/memory")

    result = render_click(view, "refresh")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  test "clicking 'Force GC' button" do
    {:ok, view, _html} = live(build_conn(), "/system/memory")

    result = render_click(view, "force_gc")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end
end
