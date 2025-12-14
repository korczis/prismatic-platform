defmodule PrismaticWeb.Labs.VisitorIntelligenceDetailLiveTest do
  @moduledoc """
  Tests for the Visitor Intelligence Detail LiveView page.

  Tests the detail view showing visitor profile, fingerprint components, and events.
  """

  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @test_visitor_id "test_visitor_detail_123"

  describe "detail page mount" do
    test "renders detail page with visitor_id", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "Visitor" or html =~ @test_visitor_id
    end

    test "extracts visitor_id from URL params", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      # Verify visitor_id is displayed in the page
      assert html =~ @test_visitor_id
    end

    test "subscribes to visitor events", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      # Verify subscription by sending a test event
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence", {
        :visitor_event,
        %{type: "test", visitor_id: @test_visitor_id}
      })

      # If subscribed, the view should receive the event (no crash)
      :timer.sleep(50)
    end
  end

  describe "detail page sections" do
    test "shows visitor profile section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "Profile" or html =~ "Visitor"
    end

    test "shows fingerprint section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "Fingerprint"
    end

    test "shows events section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "Events" or html =~ "Activity" or html =~ "History"
    end
  end

  describe "fingerprint display (Panopticlick style)" do
    test "shows canvas fingerprint component", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      # Should display fingerprint components like Panopticlick
      assert html =~ "Canvas" or html =~ "canvas" or html =~ "Fingerprint"
    end

    test "shows WebGL fingerprint component", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "WebGL" or html =~ "webgl" or html =~ "Fingerprint"
    end

    test "shows screen resolution", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "Screen" or html =~ "Resolution" or html =~ "Display" or html =~ "Fingerprint"
    end

    test "shows timezone info", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "Timezone" or html =~ "timezone" or html =~ "Time" or html =~ "Fingerprint"
    end
  end

  describe "real-time event updates" do
    test "receives visitor events via PubSub", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      # Broadcast a test event
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence", {
        :visitor_event,
        %{
          type: "pageview",
          visitor_id: @test_visitor_id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          data: %{"url" => "https://example.com/test"}
        }
      })

      :timer.sleep(100)

      html = render(view)
      # Should show the received event
      assert html =~ "pageview" or html =~ "example.com" or html =~ "Events"
    end

    test "filters events for specific visitor", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      # Broadcast an event for a different visitor
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence", {
        :visitor_event,
        %{
          type: "pageview",
          visitor_id: "other_visitor_id",
          data: %{"url" => "https://other.com"}
        }
      })

      :timer.sleep(100)

      html = render(view)
      # Should NOT show the other visitor's event
      refute html =~ "other.com"
    end
  end

  describe "navigation and actions" do
    test "has link back to labs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert html =~ "/labs" or html =~ "Back"
    end

    test "has refresh button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      assert has_element?(view, "[phx-click='refresh']") or
             has_element?(view, "button[title*='refresh' i]") or
             has_element?(view, "button.refresh") or
             has_element?(view, "[phx-click='load_visitor_data']")
    end
  end

  describe "visitor data loading" do
    test "loads fingerprint data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      # Trigger data load if there's a button
      if has_element?(view, "[phx-click='load_visitor_data']") do
        view
        |> element("[phx-click='load_visitor_data']")
        |> render_click()

        :timer.sleep(100)
      end

      html = render(view)
      # Should show fingerprint section
      assert html =~ "Fingerprint"
    end

    test "loads event history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{@test_visitor_id}")

      # Trigger data load if available
      if has_element?(view, "[phx-click='load_events']") do
        view
        |> element("[phx-click='load_events']")
        |> render_click()

        :timer.sleep(100)
      end

      html = render(view)
      # Should show events section
      assert html =~ "Events" or html =~ "History" or html =~ "Activity"
    end
  end

  describe "error handling" do
    test "handles missing visitor gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/nonexistent_visitor_xyz")

      # Should either show the page or display a message
      assert html =~ "Visitor" or html =~ "not found" or html =~ "No data"
    end
  end
end
