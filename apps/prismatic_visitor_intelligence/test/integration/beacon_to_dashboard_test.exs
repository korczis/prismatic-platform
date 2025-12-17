defmodule PrismaticVisitorIntelligence.Integration.BeaconToDashboardTest do
  @moduledoc """
  Cross-component integration test for beacon event → dashboard update flow.

  Tests the complete data flow from beacon ingestion through processing
  pipeline to real-time dashboard updates.
  """

  use ExUnit.Case, async: false
  use Phoenix.ConnTest
  use Phoenix.LiveViewTest

  import Phoenix.LiveViewTest
  import ExUnit.CaptureLog

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.{
    Schemas.Customer,
    Schemas.Visitor,
    Pipeline.BroadwayPipeline,
    Cache
  }
  alias Phoenix.PubSub

  @endpoint PrismaticWeb.Endpoint
  @pubsub PrismaticWeb.PubSub
  @test_site_id "test_beacon_dashboard"
  @test_secret "test_secret_key"

  setup do
    # Clean database
    Repo.delete_all(Visitor)
    Repo.delete_all(Customer)

    # Create test customer
    {:ok, customer} = create_test_customer()

    # Configure test site
    Application.put_env(:prismatic_visitor_intelligence, :site_secrets, %{
      @test_site_id => @test_secret
    })

    Application.put_env(:prismatic_visitor_intelligence, :site_customer_mapping, %{
      @test_site_id => customer.id
    })

    # Ensure pipeline is running
    ensure_pipeline_started()

    # Clear caches
    Cache.clear(:visitor_rate_limits)

    # Create authenticated connection for dashboard
    conn = build_conn()
    conn = Phoenix.ConnTest.init_test_session(conn, %{
      customer_id: customer.id,
      authenticated: true
    })

    on_exit(fn ->
      Repo.delete_all(Visitor)
      Repo.delete_all(Customer)
    end)

    %{
      conn: conn,
      customer: customer
    }
  end

  describe "Beacon to Dashboard Real-time Flow" do
    test "beacon event appears in dashboard in real-time", %{conn: conn, customer: customer} do
      # Open dashboard LiveView
      {:ok, view, initial_html} = live(conn, "/dashboard/visitors")

      # Verify visitor not present initially
      refute initial_html =~ "beacon_visitor_1"

      # Get initial visitor count
      initial_count = extract_metric(view, "total-visitors")

      # Send beacon event
      beacon_event = generate_beacon_event("beacon_visitor_1")
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(beacon_event, timestamp, @test_secret)

      beacon_conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", beacon_event)

      assert json_response(beacon_conn, 202)["status"] == "accepted"

      # Wait for pipeline processing and PubSub broadcast
      Process.sleep(500)

      # Dashboard should update with new visitor
      updated_html = render(view)
      assert updated_html =~ "beacon_visitor_1"

      # Visitor count should increase
      new_count = extract_metric(view, "total-visitors")
      assert new_count == initial_count + 1
    end

    test "multiple beacon events update dashboard metrics", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      initial_active = extract_metric(view, "active-now")
      initial_total = extract_metric(view, "total-visitors")

      # Send batch of beacon events
      for i <- 1..5 do
        event = generate_beacon_event("batch_visitor_#{i}")
        timestamp = System.system_time(:millisecond) |> to_string()
        signature = generate_hmac_signature(event, timestamp, @test_secret)

        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", event)

        Process.sleep(50)  # Small delay between events
      end

      # Wait for all events to process
      Process.sleep(1000)

      # Metrics should update
      new_active = extract_metric(view, "active-now")
      new_total = extract_metric(view, "total-visitors")

      assert new_active >= initial_active
      assert new_total == initial_total + 5

      # All visitors should be visible
      html = render(view)
      for i <- 1..5 do
        assert html =~ "batch_visitor_#{i}"
      end
    end

    test "beacon enrichment appears in dashboard", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Mock enrichment service
      :meck.new(PrismaticVisitorIntelligence.Clients.MultiProviderEnrichment, [:passthrough])
      :meck.expect(PrismaticVisitorIntelligence.Clients.MultiProviderEnrichment, :enrich, fn _event ->
        {:ok, %{
          company: %{
            name: "Beacon Enriched Corp",
            domain: "beacon-enriched.com",
            size: "100-500"
          },
          person: %{
            name: "John Beacon",
            email: "john@beacon-enriched.com"
          }
        }}
      end)

      # Send beacon event
      event = generate_beacon_event("enriched_visitor")
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(event, timestamp, @test_secret)

      build_conn()
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-signature-256", signature)
      |> put_req_header("x-timestamp", timestamp)
      |> post("/api/v1/visitor-intelligence/events", event)

      # Wait for processing and enrichment
      Process.sleep(1500)

      # Dashboard should show enriched data
      html = render(view)
      assert html =~ "enriched_visitor"
      assert html =~ "Beacon Enriched Corp"
      assert html =~ "john@beacon-enriched.com"

      :meck.unload()
    end

    test "high-frequency beacons don't overwhelm dashboard", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send rapid beacon events
      tasks = for i <- 1..50 do
        Task.async(fn ->
          event = generate_beacon_event("rapid_visitor_#{i}")
          timestamp = System.system_time(:millisecond) |> to_string()
          signature = generate_hmac_signature(event, timestamp, @test_secret)

          build_conn()
          |> put_req_header("content-type", "application/json")
          |> put_req_header("x-signature-256", signature)
          |> put_req_header("x-timestamp", timestamp)
          |> post("/api/v1/visitor-intelligence/events", event)
        end)
      end

      Task.await_many(tasks, 10000)

      # Wait for processing
      Process.sleep(2000)

      # Dashboard should still be responsive
      assert Process.alive?(view.pid)

      # Try interaction
      view
      |> element("input[name='search']")
      |> render_change(%{search: "rapid"})

      # Should handle search
      assert has_element?(view, "input[name='search'][value='rapid']")

      # Should show visitors (may be paginated)
      html = render(view)
      assert html =~ "rapid_visitor"
    end
  end

  describe "Session Tracking Flow" do
    test "beacon events create and update sessions in dashboard", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor_id = "session_visitor"
      session_id = "session_123"

      # Send first event (session start)
      event1 = generate_beacon_event(visitor_id)
        |> Map.put("session_id", session_id)
        |> Map.put("type", "session_start")

      send_beacon(event1)
      Process.sleep(500)

      # Send pageview events
      for i <- 1..3 do
        event = generate_beacon_event(visitor_id)
          |> Map.put("session_id", session_id)
          |> Map.put("type", "pageview")
          |> Map.put("url", "https://example.com/page-#{i}")

        send_beacon(event)
        Process.sleep(100)
      end

      # Dashboard should show session info
      html = render(view)
      assert html =~ visitor_id

      # Click to view visitor details
      view
      |> element("#visitor-#{visitor_id}")
      |> render_click()

      # Should show session with multiple events
      detail_html = render(view)
      assert detail_html =~ "Session: #{session_id}"
      assert detail_html =~ "4 events"  # session_start + 3 pageviews
      assert detail_html =~ "page-1"
      assert detail_html =~ "page-3"
    end

    test "beacon events track session duration", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor_id = "duration_visitor"
      session_id = "duration_session"

      # Session start
      start_event = generate_beacon_event(visitor_id)
        |> Map.put("session_id", session_id)
        |> Map.put("timestamp", DateTime.utc_now() |> DateTime.to_iso8601())

      send_beacon(start_event)
      Process.sleep(500)

      # Simulate activity over time
      for i <- 1..5 do
        Process.sleep(200)

        event = generate_beacon_event(visitor_id)
          |> Map.put("session_id", session_id)
          |> Map.put("timestamp",
            DateTime.utc_now()
            |> DateTime.add(i * 30, :second)
            |> DateTime.to_iso8601()
          )

        send_beacon(event)
      end

      Process.sleep(1000)

      # Dashboard should show session duration
      html = render(view)
      assert html =~ visitor_id

      # Check if duration is displayed
      assert html =~ "duration" or html =~ "min"
    end
  end

  describe "Error Scenarios" do
    test "invalid beacon doesn't crash dashboard", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send invalid beacon (missing required fields)
      invalid_event = %{
        "site_id" => @test_site_id,
        "visitor_id" => "invalid_visitor"
        # Missing: type, url, timestamp
      }

      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(invalid_event, timestamp, @test_secret)

      log = capture_log(fn ->
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", invalid_event)
      end)

      Process.sleep(500)

      # Dashboard should still be functional
      assert Process.alive?(view.pid)
      html = render(view)
      assert html =~ "Visitor Intelligence Dashboard"

      # Invalid visitor should not appear
      refute html =~ "invalid_visitor"
    end

    test "beacon processing failure doesn't affect dashboard", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Mock pipeline failure for first event
      :meck.new(BroadwayPipeline, [:passthrough])
      call_count = :counters.new(1, [])

      :meck.expect(BroadwayPipeline, :push_event, fn event ->
        count = :counters.add(call_count, 1, 1)
        if count == 1 do
          raise "Pipeline error"
        else
          :meck.passthrough([event])
        end
      end)

      # Send first event (will fail)
      log = capture_log(fn ->
        event1 = generate_beacon_event("failing_visitor")
        send_beacon(event1)
        Process.sleep(500)
      end)

      assert log =~ "Pipeline error"

      # Dashboard should still work
      assert Process.alive?(view.pid)

      # Send second event (should succeed)
      event2 = generate_beacon_event("success_visitor")
      send_beacon(event2)
      Process.sleep(500)

      # Second visitor should appear
      html = render(view)
      assert html =~ "success_visitor"
      refute html =~ "failing_visitor"

      :meck.unload()
    end
  end

  describe "Performance Metrics" do
    test "measures end-to-end latency from beacon to dashboard", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Attach telemetry handlers
      :telemetry.attach(
        "test-e2e-latency",
        [:visitor_intelligence, :e2e, :latency],
        fn _name, measurements, metadata, _config ->
          send(self(), {:e2e_latency, measurements[:duration], metadata})
        end,
        nil
      )

      # Send timestamped beacon
      start_time = System.monotonic_time(:millisecond)
      event = generate_beacon_event("latency_test")
        |> Map.put("_start_time", start_time)

      send_beacon(event)

      # Wait for dashboard update
      wait_for_visitor(view, "latency_test", 2000)

      # Calculate total latency
      end_time = System.monotonic_time(:millisecond)
      total_latency = end_time - start_time

      # Should be under 2 seconds for end-to-end
      assert total_latency < 2000

      :telemetry.detach("test-e2e-latency")
    end

    test "handles load spikes gracefully", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Measure initial response time
      {initial_time, _} = :timer.tc(fn ->
        view
        |> element("input[name='search']")
        |> render_change(%{search: "test"})
      end)

      # Create load spike
      tasks = for i <- 1..100 do
        Task.async(fn ->
          event = generate_beacon_event("spike_visitor_#{i}")
          send_beacon(event)
        end)
      end

      # While load is happening, measure response time
      Process.sleep(100)  # Let some events start processing

      {loaded_time, _} = :timer.tc(fn ->
        view
        |> element("input[name='search']")
        |> render_change(%{search: "spike"})
      end)

      Task.await_many(tasks, 10000)

      # Response time shouldn't degrade too much (< 5x slower)
      assert loaded_time < initial_time * 5

      # Dashboard should remain functional
      assert Process.alive?(view.pid)
      assert render(view) =~ "spike_visitor"
    end
  end

  describe "Data Consistency" do
    test "beacon and dashboard show consistent visitor counts", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      initial_count = extract_metric(view, "total-visitors")

      # Send exactly 10 unique visitors
      for i <- 1..10 do
        event = generate_beacon_event("count_visitor_#{i}")
        send_beacon(event)
        Process.sleep(100)
      end

      # Wait for all processing
      Process.sleep(1500)

      # Dashboard count should match
      final_count = extract_metric(view, "total-visitors")
      assert final_count == initial_count + 10

      # Database should also match
      db_count = Repo.aggregate(Visitor, :count)
      assert db_count == final_count
    end

    test "duplicate beacons don't create duplicate visitors", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      initial_count = extract_metric(view, "total-visitors")

      # Send same event multiple times
      event = generate_beacon_event("duplicate_visitor")

      for _ <- 1..5 do
        send_beacon(event)
        Process.sleep(100)
      end

      # Wait for processing
      Process.sleep(1000)

      # Should only create one visitor
      final_count = extract_metric(view, "total-visitors")
      assert final_count == initial_count + 1

      # Verify in database
      visitors = Repo.all(from v in Visitor, where: v.visitor_id == "duplicate_visitor")
      assert length(visitors) == 1
    end
  end

  # Helper Functions

  defp create_test_customer do
    %Customer{}
    |> Customer.changeset(%{
      name: "Test Dashboard Customer",
      domain: "test-dashboard.com",
      settings: %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp ensure_pipeline_started do
    unless Process.whereis(BroadwayPipeline) do
      {:ok, _} = BroadwayPipeline.start_link([])
      Process.sleep(100)
    end
  end

  defp generate_beacon_event(visitor_id) do
    %{
      "site_id" => @test_site_id,
      "type" => "pageview",
      "url" => "https://example.com/test-page",
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "visitor_id" => visitor_id,
      "session_id" => "session_#{visitor_id}",
      "user_agent" => "Mozilla/5.0 Test",
      "referrer" => "https://google.com",
      "ip_address" => "192.168.1.100"
    }
  end

  defp generate_hmac_signature(data, timestamp, secret) do
    payload = "#{timestamp}.#{Jason.encode!(data)}"
    mac = :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)
    "sha256=#{mac}"
  end

  defp send_beacon(event) do
    timestamp = System.system_time(:millisecond) |> to_string()
    signature = generate_hmac_signature(event, timestamp, @test_secret)

    build_conn()
    |> put_req_header("content-type", "application/json")
    |> put_req_header("x-signature-256", signature)
    |> put_req_header("x-timestamp", timestamp)
    |> post("/api/v1/visitor-intelligence/events", event)
  end

  defp extract_metric(view, metric_name) do
    view
    |> element("[data-metric='#{metric_name}']")
    |> render()
    |> extract_number()
  end

  defp extract_number(html) do
    case Regex.run(~r/\d+/, html) do
      [num_str] -> String.to_integer(num_str)
      _ -> 0
    end
  end

  defp wait_for_visitor(view, visitor_id, timeout) do
    wait_until(timeout, fn ->
      html = render(view)
      String.contains?(html, visitor_id)
    end)
  end

  defp wait_until(timeout, fun) do
    start = System.monotonic_time(:millisecond)
    do_wait_until(start, timeout, fun)
  end

  defp do_wait_until(start, timeout, fun) do
    if fun.() do
      :ok
    else
      now = System.monotonic_time(:millisecond)
      if now - start > timeout do
        raise "Timeout waiting for condition"
      else
        Process.sleep(50)
        do_wait_until(start, timeout, fun)
      end
    end
  end
end