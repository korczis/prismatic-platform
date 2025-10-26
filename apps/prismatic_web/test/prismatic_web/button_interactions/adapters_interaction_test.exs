defmodule PrismaticWeb.ButtonInteraction.AdaptersTest do
  @moduledoc """
  STEP 3 - Button interaction tests for route: /adapters

  Tests generated from button inventory analysis.
  These tests ensure interactive elements don't crash when clicked.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "clicking 'New Adapter' button" do
    {:ok, view, _html} = live(build_conn(), "/adapters")

    result = render_click(view, "new_adapter")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  test "clicking 'Refresh Status' button" do
    {:ok, view, _html} = live(build_conn(), "/adapters")

    result = render_click(view, "refresh_status")
    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end

  @tag :skip
  test "submitting form 1 (create_adapter)" do
    {:ok, view, _html} = live(build_conn(), "/adapters")

    # TODO(PLAT-308): Add form data [priority:medium, testing]
    # result = render_submit(view, "create_adapter", %{})
    # assert is_binary(result)
  end
end
