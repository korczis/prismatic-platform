defmodule PrismaticWeb.DD.CasesLiveNewDropdownTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticDd.Case

  describe "dropdown state persistence across tab changes" do
    setup do
      # Create a test case
      {:ok, case_data} =
        PrismaticDd.create_case("Dropdown Test Case", %{
          description: "Testing dropdown persistence",
          status: :draft,
          risk_level: :low
        })

      %{case_id: case_data.id, case_data: case_data}
    end

    test "status dropdown persists after tab change", %{conn: conn, case_id: case_id} do
      # Mount the LiveView on overview tab
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=overview")

      # Change status dropdown to "review" using phx-change event
      view
      |> element("select[name='status']")
      |> render_change(%{"status" => "review"})

      # Give it time to persist
      Process.sleep(100)

      # Navigate to entities tab via URL (simulating tab click)
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=entities")

      # Navigate back to overview tab
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=overview")

      # Verify dropdown shows "review" as selected in HTML
      html = render(view)
      assert html =~ ~s(value="review" selected)
    end

    test "risk dropdown persists after tab change", %{conn: conn, case_id: case_id} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=overview")

      # Change risk dropdown to "high"
      view
      |> element("select[name='risk']")
      |> render_change(%{"risk" => "high"})

      Process.sleep(100)

      # Switch tabs via URL
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=entities")
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=overview")

      # Assert risk shows as "high"
      html = render(view)
      assert html =~ ~s(value="high" selected)
    end

    test "both dropdowns persist simultaneously", %{conn: conn, case_id: case_id} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}")

      # Change both dropdowns
      view |> element("select[name='status']") |> render_change(%{"status" => "active"})
      view |> element("select[name='risk']") |> render_change(%{"risk" => "critical"})

      Process.sleep(100)

      # Switch through multiple tabs via URL
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=graph")
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=readme")
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=timeline")
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}?tab=overview")

      # Both should persist
      html = render(view)
      assert html =~ ~s(value="active" selected)
      assert html =~ ~s(value="critical" selected)
    end
  end
end
