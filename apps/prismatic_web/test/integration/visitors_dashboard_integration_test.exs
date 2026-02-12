defmodule PrismaticWeb.Integration.VisitorsDashboardIntegrationTest do
  @moduledoc """
  Integration tests for the Visitors Dashboard LiveView functionality.

  Tests real-time updates, filtering, sorting, and user interactions
  in the dashboard with actual data flow.
  """

  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  import ExUnit.CaptureLog
  import Phoenix.LiveViewTest

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Clients.MultiProviderEnrichment
  alias PrismaticVisitorIntelligence.Schemas.Customer
  alias PrismaticVisitorIntelligence.Schemas.Event
  alias PrismaticVisitorIntelligence.Schemas.Session
  alias PrismaticVisitorIntelligence.Schemas.Visitor

  setup do
    # Clean database
    Repo.delete_all(Event)
    Repo.delete_all(Session)
    Repo.delete_all(Visitor)
    Repo.delete_all(Customer)

    # Create test customer and data
    {:ok, customer} = create_test_customer()
    {:ok, visitors} = create_test_visitors(customer, 30)
    {:ok, sessions} = create_test_sessions(visitors)
    {:ok, events} = create_test_events(sessions)

    # Create authenticated user session
    conn = build_conn()
    conn = init_test_session(conn, %{customer_id: customer.id, authenticated: true})

    on_exit(fn ->
      # Cleanup
      Repo.delete_all(Event)
      Repo.delete_all(Session)
      Repo.delete_all(Visitor)
      Repo.delete_all(Customer)
    end)

    %{
      conn: conn,
      customer: customer,
      visitors: visitors,
      sessions: sessions,
      events: events
    }
  end

  describe "Dashboard Initial Load" do
    test "renders dashboard with visitor data", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard/visitors")

      # Check dashboard components are rendered
      assert html =~ "Visitor Intelligence Dashboard"
      assert html =~ "Total Visitors"
      assert html =~ "Active Now"
      assert html =~ "Conversion Rate"

      # Check visitor table is rendered
      assert html =~ "Visitors"
      assert html =~ "Company"
      assert html =~ "Last Seen"
      assert html =~ "Page Views"

      # Should show visitors in table
      assert html =~ "visitor_1"
    end

    test "displays real-time metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Get current metrics
      assert has_element?(view, "[data-metric='total-visitors']")
      assert has_element?(view, "[data-metric='active-now']")
      assert has_element?(view, "[data-metric='avg-session-duration']")
      assert has_element?(view, "[data-metric='conversion-rate']")

      # Metrics should have values
      total_visitors = view |> element("[data-metric='total-visitors']") |> render()
      assert total_visitors =~ ~r/\d+/
    end

    test "loads visitors with pagination", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard/visitors")

      # Should show first page of visitors (default 20)
      visitor_rows = view |> element("table tbody") |> render() |> String.split("</tr>")
      assert length(visitor_rows) >= 20

      # Should show pagination controls
      assert has_element?(view, "[phx-click='next-page']")
      assert has_element?(view, ".pagination")

      # Click next page
      view |> element("[phx-click='next-page']") |> render_click()

      # Should show remaining visitors
      updated_html = render(view)
      assert updated_html =~ "visitor_21"
    end

    test "shows loading state for slow queries", %{conn: conn} do
      # Mock slow database query
      :meck.new(Repo, [:passthrough])

      :meck.expect(Repo, :all, fn query ->
        Process.sleep(100)
        :meck.passthrough([query])
      end)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Should show loading indicator
      assert has_element?(view, ".loading-indicator")

      # Wait for load to complete
      Process.sleep(150)
      refute has_element?(view, ".loading-indicator")

      :meck.unload(Repo)
    end
  end

  describe "Real-time Updates" do
    test "updates visitor list when new visitor arrives", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Verify initial state
      refute render(view) =~ "new_visitor_realtime"

      # Create new visitor event
      new_visitor =
        Repo.insert!(%Visitor{
          customer_id: customer.id,
          visitor_id: "new_visitor_realtime",
          first_seen: DateTime.truncate(DateTime.utc_now(), :second),
          last_seen: DateTime.truncate(DateTime.utc_now(), :second),
          page_views: 1
        })

      # Broadcast update
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{customer.id}",
        {:new_visitor, new_visitor}
      )

      # Wait for update to propagate
      Process.sleep(100)

      # Visitor should appear in list
      assert render(view) =~ "new_visitor_realtime"
    end

    test "updates metrics when visitor activity occurs", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Get initial active count
      initial_active =
        view
        |> element("[data-metric='active-now']")
        |> render()
        |> extract_number()

      # Broadcast active visitor event
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{customer.id}",
        {:visitor_active, %{visitor_id: "visitor_1", timestamp: DateTime.utc_now()}}
      )

      # Wait for update
      Process.sleep(100)

      # Active count should increase
      new_active =
        view
        |> element("[data-metric='active-now']")
        |> render()
        |> extract_number()

      assert new_active == initial_active + 1
    end

    test "shows notification for high-value visitor", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Create high-value visitor
      high_value_visitor = %{
        visitor_id: "high_value_visitor",
        company_name: "Fortune 500 Corp",
        company_size: "10000+",
        person_title: "CEO",
        engagement_score: 95
      }

      # Broadcast high-value visitor event
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{customer.id}",
        {:high_value_visitor, high_value_visitor}
      )

      # Wait for notification
      Process.sleep(100)

      # Should show notification
      assert has_element?(view, ".notification.high-value")
      assert render(view) =~ "High-value visitor detected"
      assert render(view) =~ "Fortune 500 Corp"
    end

    test "updates visitor status in real-time", %{conn: conn, customer: customer, visitors: visitors} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Verify visitor is shown as inactive initially
      visitor_row = element(view, "#visitor-#{visitor.visitor_id}")
      assert render(visitor_row) =~ "status-inactive"

      # Broadcast visitor becoming active
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{customer.id}",
        {:visitor_status_change, %{visitor_id: visitor.visitor_id, status: "active"}}
      )

      Process.sleep(100)

      # Status should update to active
      assert render(visitor_row) =~ "status-active"
    end
  end

  describe "Filtering and Search" do
    test "filters visitors by search query", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Search for specific visitor
      view
      |> element("input[name='search']")
      |> render_change(%{search: "visitor_5"})

      # Should only show matching visitor
      assert render(view) =~ "visitor_5"
      refute render(view) =~ "visitor_1"
      refute render(view) =~ "visitor_10"
    end

    test "filters by date range", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Set date range filter
      view
      |> element("form#date-filter")
      |> render_submit(%{
        from_date: Date.utc_today() |> Date.add(-7) |> Date.to_string(),
        to_date: Date.to_string(Date.utc_today())
      })

      # Should show filtered results
      assert has_element?(view, ".filter-badge", "Last 7 days")

      # Results should be within date range
      visitor_dates =
        view
        |> element("table tbody")
        |> render()
        |> extract_dates()

      assert Enum.all?(visitor_dates, &within_last_week?/1)
    end

    test "filters by company", %{conn: conn} do
      # Add company data to some visitors
      from(v in Visitor, limit: 3)
      |> Repo.all()
      |> Enum.each(fn v ->
        v |> Ecto.Changeset.change(company_name: "Acme Corp") |> Repo.update!()
      end)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Filter by company
      view
      |> element("select[name='company_filter']")
      |> render_change(%{company_filter: "Acme Corp"})

      # Should only show Acme Corp visitors
      table_html = view |> element("table tbody") |> render()
      assert table_html =~ "Acme Corp"

      # Count Acme Corp occurrences
      acme_count = table_html |> String.split("Acme Corp") |> length() |> Kernel.-(1)
      assert acme_count == 3
    end

    test "filters by identified status", %{conn: conn} do
      # Mark some visitors as identified
      from(v in Visitor, limit: 5)
      |> Repo.all()
      |> Enum.each(fn v ->
        v
        |> Ecto.Changeset.change(%{
          person_email: "#{v.visitor_id}@example.com",
          person_name: "Person #{v.visitor_id}"
        })
        |> Repo.update!()
      end)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Filter to show only identified visitors
      view
      |> element("input[name='show_identified']")
      |> render_click()

      # Should only show identified visitors
      table_html = view |> element("table tbody") |> render()
      assert table_html =~ "@example.com"

      # Toggle to show only anonymous
      view
      |> element("input[name='show_anonymous']")
      |> render_click()

      # Should not show identified visitors
      refute render(view) =~ "@example.com"
    end

    test "combines multiple filters", %{conn: conn} do
      # Setup test data with specific attributes
      target_visitor = from(v in Visitor, limit: 1) |> Repo.all() |> List.first()

      target_visitor
      |> Ecto.Changeset.change(%{
        company_name: "Target Corp",
        person_email: "target@example.com",
        last_seen: DateTime.truncate(DateTime.utc_now(), :second)
      })
      |> Repo.update!()

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Apply multiple filters
      view
      |> element("form#filters")
      |> render_submit(%{
        search: "Target",
        show_identified: true,
        date_range: "today"
      })

      # Should show only the target visitor
      table_html = view |> element("table tbody") |> render()
      assert table_html =~ "Target Corp"
      assert table_html =~ "target@example.com"

      # Should show active filters
      assert has_element?(view, ".filter-badge", "Search: Target")
      assert has_element?(view, ".filter-badge", "Identified")
      assert has_element?(view, ".filter-badge", "Today")
    end

    test "clears filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Apply filters
      view
      |> element("input[name='search']")
      |> render_change(%{search: "test"})

      # Verify filter is applied
      assert has_element?(view, ".filter-badge")

      # Clear filters
      view
      |> element("button[phx-click='clear-filters']")
      |> render_click()

      # Filters should be cleared
      refute has_element?(view, ".filter-badge")

      # Should show all visitors again
      assert render(view) =~ "visitor_1"
    end
  end

  describe "Sorting" do
    test "sorts by last seen (default)", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Get visitor order
      visitor_ids = extract_visitor_ids(view)

      # Should be sorted by last_seen descending (most recent first)
      visitors = Repo.all(from(v in Visitor, where: v.visitor_id in ^visitor_ids))
      sorted_visitors = Enum.sort_by(visitors, & &1.last_seen, {:desc, DateTime})

      expected_order = sorted_visitors |> Enum.map(& &1.visitor_id) |> Enum.take(20)
      actual_order = Enum.take(visitor_ids, 20)

      assert actual_order == expected_order
    end

    test "sorts by company name", %{conn: conn} do
      # Add company names
      Visitor
      |> Repo.all()
      |> Enum.with_index()
      |> Enum.each(fn {v, i} ->
        company = if rem(i, 3) == 0, do: "Acme Corp", else: "Zeta Inc"
        v |> Ecto.Changeset.change(company_name: company) |> Repo.update!()
      end)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Sort by company name ascending
      view
      |> element("th[phx-click='sort'][phx-value-field='company_name']")
      |> render_click()

      # Should show Acme Corp visitors first
      table_html = view |> element("table tbody") |> render()
      lines = String.split(table_html, "</tr>")

      # First entries should be Acme Corp
      assert Enum.at(lines, 0) =~ "Acme Corp"
      assert Enum.at(lines, 1) =~ "Acme Corp"
    end

    test "sorts by page views", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Sort by page views descending
      view
      |> element("th[phx-click='sort'][phx-value-field='page_views']")
      |> render_click()

      # Extract page view counts
      page_views =
        view
        |> element("table tbody")
        |> render()
        |> extract_page_views()

      # Should be in descending order
      assert page_views == Enum.sort(page_views, :desc)
    end

    test "toggles sort direction", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Sort by visitor_id ascending
      view
      |> element("th[phx-click='sort'][phx-value-field='visitor_id']")
      |> render_click()

      first_asc = view |> extract_visitor_ids() |> List.first()

      # Click again to sort descending
      view
      |> element("th[phx-click='sort'][phx-value-field='visitor_id']")
      |> render_click()

      first_desc = view |> extract_visitor_ids() |> List.first()

      # First items should be different
      assert first_asc != first_desc
    end
  end

  describe "Visitor Details" do
    test "shows visitor detail modal", %{conn: conn, visitors: visitors} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Click on visitor to open details
      view
      |> element("#visitor-#{visitor.visitor_id}")
      |> render_click()

      # Modal should open with visitor details
      assert has_element?(view, ".modal.visitor-details")
      assert render(view) =~ "Visitor Details"
      assert render(view) =~ visitor.visitor_id
      assert render(view) =~ "Timeline"
      assert render(view) =~ "Sessions"
    end

    test "displays visitor timeline in modal", %{conn: conn, visitors: visitors, events: events} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Open visitor details
      view
      |> element("#visitor-#{visitor.visitor_id}")
      |> render_click()

      # Should show timeline
      assert has_element?(view, ".timeline")
      assert render(view) =~ "pageview"
      assert render(view) =~ "Session started"
    end

    test "allows enrichment from detail view", %{conn: conn, visitors: visitors} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Open visitor details
      view
      |> element("#visitor-#{visitor.visitor_id}")
      |> render_click()

      # Should have enrich button
      assert has_element?(view, "button[phx-click='enrich-visitor']")

      # Mock enrichment service
      :meck.new(MultiProviderEnrichment, [:passthrough])

      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        {:ok, %{company: %{name: "Enriched Corp"}}}
      end)

      # Click enrich
      view
      |> element("button[phx-click='enrich-visitor']")
      |> render_click()

      # Should show enrichment in progress
      assert render(view) =~ "Enriching"

      Process.sleep(200)

      # Should show enrichment complete
      assert render(view) =~ "Enriched Corp"

      :meck.unload()
    end

    test "exports visitor data from detail view", %{conn: conn, visitors: visitors} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Open visitor details
      view
      |> element("#visitor-#{visitor.visitor_id}")
      |> render_click()

      # Click export button
      view
      |> element("button[phx-click='export-visitor']")
      |> render_click()

      # Should trigger download
      assert_push_event(view, "download", %{
        filename: filename,
        content: _content
      })

      assert filename =~ "visitor_#{visitor.visitor_id}"
      assert filename =~ ".json"
    end
  end

  describe "Bulk Actions" do
    test "selects multiple visitors", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Select first visitor
      view
      |> element("input[type='checkbox'][name='visitor_select[]'][value='visitor_1']")
      |> render_click()

      # Select second visitor
      view
      |> element("input[type='checkbox'][name='visitor_select[]'][value='visitor_2']")
      |> render_click()

      # Should show bulk action bar
      assert has_element?(view, ".bulk-actions")
      assert render(view) =~ "2 selected"
    end

    test "bulk enrichment of selected visitors", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Select multiple visitors
      view
      |> element("input[type='checkbox'][name='select_all']")
      |> render_click()

      # Mock enrichment
      :meck.new(MultiProviderEnrichment, [:passthrough])

      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        {:ok, %{company: %{name: "Bulk Enriched"}}}
      end)

      # Click bulk enrich
      view
      |> element("button[phx-click='bulk-enrich']")
      |> render_click()

      # Should show progress
      assert render(view) =~ "Enriching 20 visitors"

      Process.sleep(500)

      # Should show completion
      assert render(view) =~ "Enrichment complete"

      :meck.unload()
    end

    test "bulk export of selected visitors", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Select some visitors
      for i <- 1..5 do
        view
        |> element("input[type='checkbox'][name='visitor_select[]'][value='visitor_#{i}']")
        |> render_click()
      end

      # Click bulk export
      view
      |> element("button[phx-click='bulk-export']")
      |> render_click()

      # Should trigger download
      assert_push_event(view, "download", %{
        filename: filename,
        content: content
      })

      assert filename =~ "visitors_export"
      assert filename =~ ".csv"
      assert content =~ "visitor_1"
      assert content =~ "visitor_5"
    end

    test "bulk tagging of visitors", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Select visitors
      view
      |> element("input[type='checkbox'][name='visitor_select[]'][value='visitor_1']")
      |> render_click()

      view
      |> element("input[type='checkbox'][name='visitor_select[]'][value='visitor_2']")
      |> render_click()

      # Add tag
      view
      |> element("form#bulk-tag")
      |> render_submit(%{tag: "high-value"})

      # Should show success message
      assert render(view) =~ "Tagged 2 visitors"

      # Tags should be visible
      assert render(view) =~ "high-value"
    end
  end

  describe "Performance and Error Handling" do
    test "handles large datasets efficiently", %{conn: conn, customer: customer} do
      # Create additional visitors for performance test
      for i <- 31..200 do
        Repo.insert!(%Visitor{
          customer_id: customer.id,
          visitor_id: "visitor_#{i}",
          first_seen: DateTime.truncate(DateTime.utc_now(), :second),
          last_seen: DateTime.truncate(DateTime.utc_now(), :second),
          page_views: :rand.uniform(100)
        })
      end

      {time, {:ok, view, _html}} =
        :timer.tc(fn ->
          live(conn, "/dashboard/visitors")
        end)

      # Should load within reasonable time (< 2 seconds)
      # microseconds
      assert time < 2_000_000

      # Should handle pagination properly
      assert has_element?(view, ".pagination")
      assert render(view) =~ "200 total visitors"
    end

    test "recovers from connection errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Simulate connection drop
      send(view.pid, {:EXIT, self(), :killed})

      # Should show reconnecting message
      assert render(view) =~ "reconnecting"

      # Simulate reconnection
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Should be back to normal
      assert render(view) =~ "Visitor Intelligence Dashboard"
    end

    test "handles database errors gracefully", %{conn: conn} do
      # Mock database error
      :meck.new(Repo, [:passthrough])

      :meck.expect(Repo, :all, fn _query ->
        raise Ecto.QueryError
      end)

      log =
        capture_log(fn ->
          {:ok, view, _html} = live(conn, "/dashboard/visitors")

          # Should show error state
          assert render(view) =~ "Unable to load visitors"
          assert render(view) =~ "retry"
        end)

      assert log =~ "Ecto.QueryError"

      :meck.unload()
    end

    test "handles concurrent updates without conflicts", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send multiple concurrent updates
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            Phoenix.PubSub.broadcast(
              PrismaticWeb.PubSub,
              "visitors:#{customer.id}",
              {:new_visitor, %{visitor_id: "concurrent_#{i}"}}
            )
          end)
        end

      Task.await_many(tasks)
      Process.sleep(500)

      # All updates should be reflected
      html = render(view)

      for i <- 1..20 do
        assert html =~ "concurrent_#{i}"
      end
    end
  end

  # Helper Functions

  defp create_test_customer do
    %Customer{}
    |> Customer.changeset(%{
      name: "Test Customer",
      domain: "test.com",
      settings: %{},
      created_at: DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.insert()
  end

  defp create_test_visitors(customer, count) do
    visitors =
      for i <- 1..count do
        Repo.insert!(%Visitor{
          customer_id: customer.id,
          visitor_id: "visitor_#{i}",
          first_seen: DateTime.utc_now() |> DateTime.add(-i * 3600, :second) |> DateTime.truncate(:second),
          last_seen: DateTime.utc_now() |> DateTime.add(-i * 60, :second) |> DateTime.truncate(:second),
          page_views: :rand.uniform(50),
          sessions_count: :rand.uniform(10)
        })
      end

    {:ok, visitors}
  end

  defp create_test_sessions(visitors) do
    sessions =
      Enum.flat_map(visitors, fn visitor ->
        for i <- 1..2 do
          Repo.insert!(%Session{
            visitor_id: visitor.id,
            session_id: "session_#{visitor.visitor_id}_#{i}",
            start_time: DateTime.utc_now() |> DateTime.add(-i * 3600, :second) |> DateTime.truncate(:second),
            end_time: DateTime.utc_now() |> DateTime.add(-i * 3600 + 1800, :second) |> DateTime.truncate(:second),
            page_views: :rand.uniform(10),
            duration: 1800
          })
        end
      end)

    {:ok, sessions}
  end

  defp create_test_events(sessions) do
    events =
      Enum.flat_map(sessions, fn session ->
        for i <- 1..3 do
          Repo.insert!(%Event{
            session_id: session.id,
            visitor_id: session.visitor_id,
            event_id: "event_#{session.session_id}_#{i}",
            type: Enum.random(["pageview", "click", "form_submit"]),
            page_url: "https://example.com/page#{i}",
            timestamp: session.start_time |> DateTime.add(i * 300, :second) |> DateTime.truncate(:second)
          })
        end
      end)

    {:ok, events}
  end

  defp init_test_session(conn, session_data) do
    Phoenix.ConnTest.init_test_session(conn, session_data)
  end

  defp extract_visitor_ids(view) do
    view
    |> element("table tbody")
    |> render()
    |> String.split("visitor_")
    |> tl()
    |> Enum.map(&(&1 |> String.split("\"") |> List.first()))
    |> Enum.filter(&(&1 != ""))
    |> Enum.map(&("visitor_" <> &1))
  end

  defp extract_number(html) do
    case Regex.run(~r/\d+/, html) do
      [num_str] -> String.to_integer(num_str)
      _ -> 0
    end
  end

  defp extract_dates(html) do
    ~r/\d{4}-\d{2}-\d{2}/
    |> Regex.scan(html)
    |> Enum.map(&List.first/1)
    |> Enum.map(&Date.from_iso8601!/1)
  end

  defp within_last_week?(date) do
    week_ago = Date.add(Date.utc_today(), -7)
    Date.compare(date, week_ago) in [:gt, :eq]
  end

  defp extract_page_views(html) do
    ~r/<td[^>]*>(\d+) views<\/td>/
    |> Regex.scan(html)
    |> Enum.map(fn [_, count] -> String.to_integer(count) end)
  end
end
