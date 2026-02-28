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

  test "submitting form 1 (create_adapter)" do
    {:ok, view, _html} = live(build_conn(), "/adapters")

    # Submit create_adapter form with minimal valid data
    result =
      render_submit(view, "create_adapter", %{
        "adapter" => %{
          "name" => "test_adapter",
          "type" => "ets"
        }
      })

    # Assert view didn't crash
    assert is_binary(result) or is_map(result)
  end
end
