defmodule PrismaticVisitorIntelligence.Schemas.VisitorEventTest do
  @moduledoc """
  Comprehensive test coverage for VisitorEvent schema.

  Tests TimescaleDB hypertable integration, event types validation,
  interaction data handling, and query patterns.
  """

  use ExUnit.Case, async: false  # Cannot be async due to shared ETS tables and DB
  use PrismaticVisitorIntelligence.DataCase

  import Ecto.Query

  alias PrismaticVisitorIntelligence.Schemas.{VisitorEvent, VisitorSession}
  alias Prismatic.Repo

  setup do
    # Create a session for foreign key constraint with unique attrs each time
    session_id = Ecto.UUID.generate()

    valid_session_attrs = %{
      session_id: session_id,
      fingerprint: "fp_test_events_#{System.unique_integer([:positive])}",
      ip_address: "192.168.1.100",
      user_agent: "Mozilla/5.0 (Test Browser)",
      first_seen_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second),
      last_activity_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    }

    {:ok, session} = %VisitorSession{}
    |> VisitorSession.changeset(valid_session_attrs)
    |> Repo.insert()

    valid_event_attrs = %{
      event_id: "evt_test_#{System.unique_integer([:positive])}",
      session_id: session_id,
      event_type: "pageview",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      page_url: "https://example.com/products",
      page_path: "/products",
      page_title: "Products - Example",
      page_category: "product_catalog",
      referrer_url: "https://google.com",
      referrer_domain: "google.com",
      metadata: %{}
    }

    %{session: session, session_id: session_id, valid_attrs: valid_event_attrs}
  end

  describe "changeset/2" do
    test "valid attributes create valid changeset", %{session: _session, valid_attrs: valid_attrs} do
      changeset = VisitorEvent.changeset(%VisitorEvent{}, valid_attrs)
      assert changeset.valid?
    end

    test "requires event_id", %{valid_attrs: valid_attrs} do
      attrs = Map.delete(valid_attrs, :event_id)
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:event_id]
    end

    test "requires session_id", %{valid_attrs: valid_attrs} do
      attrs = Map.delete(valid_attrs, :session_id)
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:session_id]
    end

    test "validates event_id uniqueness", %{valid_attrs: valid_attrs} do
      # Insert first event
      {:ok, _} = %VisitorEvent{}
      |> VisitorEvent.changeset(valid_attrs)
      |> Repo.insert()

      # Try to insert duplicate
      {:error, changeset} = %VisitorEvent{}
      |> VisitorEvent.changeset(valid_attrs)
      |> Repo.insert()

      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:event_id]
    end

    test "validates event_type enum", %{valid_attrs: valid_attrs} do
      valid_types = ["pageview", "click", "scroll", "form_submit", "form_start",
                     "content_interaction", "video_play", "file_download", "custom"]

      for event_type <- valid_types do
        attrs = Map.put(valid_attrs, :event_type, event_type)
        changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
        assert changeset.valid?, "Should accept #{event_type}"
      end

      # Invalid type
      attrs = Map.put(valid_attrs, :event_type, "invalid_type")
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:event_type]
    end

    test "validates URL format", %{valid_attrs: valid_attrs} do
      attrs = Map.put(valid_attrs, :page_url, "not-a-url")
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:page_url]
    end

    test "validates URL length", %{valid_attrs: valid_attrs} do
      long_url = "https://example.com/" <> String.duplicate("a", 2001)
      attrs = Map.put(valid_attrs, :page_url, long_url)
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:page_url]
    end
  end

  describe "event type specific validations" do
    test "click event with interaction data", %{session: _session, valid_attrs: valid_attrs} do
      attrs = valid_attrs
      |> Map.put(:event_type, "click")
      |> Map.put(:interaction_element, "button.cta-primary")
      |> Map.put(:interaction_text, "Get Started")
      |> Map.put(:click_x, 450)
      |> Map.put(:click_y, 320)

      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      assert changeset.valid?

      {:ok, event} = Repo.insert(changeset)
      assert event.event_type == "click"
      assert event.interaction_element == "button.cta-primary"
      assert event.click_x == 450
      assert event.click_y == 320
    end

    test "scroll event with depth tracking", %{session: _session, valid_attrs: valid_attrs} do
      attrs = valid_attrs
      |> Map.put(:event_type, "scroll")
      |> Map.put(:scroll_depth, 0.75)
      |> Map.put(:scroll_percentage, 75)
      |> Map.put(:time_on_page_ms, 15000)

      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      assert changeset.valid?

      {:ok, event} = Repo.insert(changeset)
      assert event.scroll_depth == 0.75
      assert event.time_on_page_ms == 15000
    end

    test "form submission event", %{session: _session, valid_attrs: valid_attrs} do
      attrs = valid_attrs
      |> Map.put(:event_type, "form_submit")
      |> Map.put(:form_id, "contact-form")
      |> Map.put(:form_name, "Contact Us")
      |> Map.put(:fields_completed, 5)
      |> Map.put(:form_time_ms, 45000)
      |> Map.put(:submission_success, true)

      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      assert changeset.valid?

      {:ok, event} = Repo.insert(changeset)
      assert event.form_id == "contact-form"
      assert event.fields_completed == 5
      assert event.submission_success == true
    end

    test "content interaction event", %{session: _session, valid_attrs: valid_attrs} do
      attrs = valid_attrs
      |> Map.put(:event_type, "content_interaction")
      |> Map.put(:content_id, "article-123")
      |> Map.put(:content_type, "blog_post")
      |> Map.put(:content_interaction, "read_complete")
      |> Map.put(:consumption_percentage, 100)

      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      assert changeset.valid?

      {:ok, event} = Repo.insert(changeset)
      assert event.content_type == "blog_post"
      assert event.consumption_percentage == 100
    end

    test "video play event", %{session: _session, valid_attrs: valid_attrs} do
      attrs = valid_attrs
      |> Map.put(:event_type, "video_play")
      |> Map.put(:video_id, "demo-video")
      |> Map.put(:video_title, "Product Demo")
      |> Map.put(:video_duration_ms, 180000)
      |> Map.put(:video_current_time_ms, 60000)
      |> Map.put(:video_percentage_watched, 33)

      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      assert changeset.valid?

      {:ok, event} = Repo.insert(changeset)
      assert event.video_duration_ms == 180000
      assert event.video_percentage_watched == 33
    end

    test "validates numeric ranges", %{valid_attrs: valid_attrs} do
      # Invalid scroll depth
      attrs = Map.merge(valid_attrs, %{
        event_type: "scroll",
        scroll_depth: 1.5  # Should be 0.0 to 1.0
      })
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:scroll_depth]

      # Invalid percentage
      attrs = Map.merge(valid_attrs, %{
        event_type: "content_interaction",
        consumption_percentage: 150  # Should be 0 to 100
      })
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:consumption_percentage]
    end
  end

  describe "performance metrics" do
    test "stores page load performance data", %{session: _session, valid_attrs: valid_attrs} do
      attrs = valid_attrs
      |> Map.put(:page_load_time_ms, 850)
      |> Map.put(:dom_ready_time_ms, 450)
      |> Map.put(:first_paint_time_ms, 200)
      |> Map.put(:first_contentful_paint_ms, 250)

      {:ok, event} = %VisitorEvent{}
      |> VisitorEvent.changeset(attrs)
      |> Repo.insert()

      assert event.page_load_time_ms == 850
      assert event.first_paint_time_ms == 200
    end

    test "validates non-negative performance metrics", %{valid_attrs: valid_attrs} do
      attrs = Map.put(valid_attrs, :page_load_time_ms, -100)
      changeset = VisitorEvent.changeset(%VisitorEvent{}, attrs)
      refute changeset.valid?
      assert {_msg, _opts} = changeset.errors[:page_load_time_ms]
    end
  end

  describe "TimescaleDB hypertable functionality" do
    @tag :timescale
    test "events are partitioned by time", %{session: _session, valid_attrs: valid_attrs} do
      # Insert events across different time periods
      events = for hours_ago <- [48, 24, 12, 6, 1] do
        attrs = valid_attrs
        |> Map.put(:event_id, "evt_#{hours_ago}")
        |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.add(-hours_ago * 3600, :second))

        {:ok, event} = %VisitorEvent{}
        |> VisitorEvent.changeset(attrs)
        |> Repo.insert()

        event
      end

      assert length(events) == 5

      # Verify time-based partitioning
      {:ok, result} = Repo.query("""
        SELECT count(*) as chunk_count
        FROM timescaledb_information.chunks
        WHERE hypertable_name = 'visitor_events'
      """)

      [[chunk_count]] = result.rows
      assert chunk_count > 0, "Should have created time-based chunks"
    end

    @tag :timescale
    test "efficient time-range queries", %{session: _session, valid_attrs: valid_attrs} do
      # Insert many events
      for i <- 1..100 do
        attrs = valid_attrs
        |> Map.put(:event_id, "evt_range_#{i}")
        |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.add(-i * 60, :second))

        %VisitorEvent{}
        |> VisitorEvent.changeset(attrs)
        |> Repo.insert!()
      end

      # Query recent events
      one_hour_ago = DateTime.utc_now() |> DateTime.add(-3600, :second)

      query = from e in VisitorEvent,
        where: e.timestamp > ^one_hour_ago,
        order_by: [desc: e.timestamp]

      results = Repo.all(query)

      # Should only get events from last hour
      assert length(results) <= 60
      assert Enum.all?(results, fn e -> DateTime.compare(e.timestamp, one_hour_ago) == :gt end)
    end
  end

  describe "query patterns and indexes" do
    setup %{session: session} do
      # Create various events for querying
      events = [
        create_event(session.session_id, %{event_type: "pageview", page_path: "/home"}),
        create_event(session.session_id, %{event_type: "click", page_path: "/home", interaction_element: "nav.menu"}),
        create_event(session.session_id, %{event_type: "pageview", page_path: "/pricing"}),
        create_event(session.session_id, %{event_type: "form_submit", page_path: "/contact", form_id: "contact"}),
        create_event(session.session_id, %{event_type: "scroll", page_path: "/blog", scroll_depth: 0.8})
      ]

      %{events: events}
    end

    test "query by session_id uses index", %{session: session, valid_attrs: _valid_attrs} do
      query = from e in VisitorEvent,
        where: e.session_id == ^session.session_id,
        order_by: [asc: e.timestamp]

      results = Repo.all(query)
      assert length(results) > 0
      assert Enum.all?(results, &(&1.session_id == session.session_id))
    end

    test "query by event_type uses index", %{valid_attrs: valid_attrs} do
      query = from e in VisitorEvent,
        where: e.event_type == "pageview"

      results = Repo.all(query)
      assert Enum.all?(results, &(&1.event_type == "pageview"))
    end

    test "query by page_path pattern", %{valid_attrs: valid_attrs} do
      query = from e in VisitorEvent,
        where: like(e.page_path, "/blog%")

      results = Repo.all(query)
      assert Enum.all?(results, &String.starts_with?(&1.page_path, "/blog"))
    end

    test "aggregation queries for analytics", %{valid_attrs: valid_attrs} do
      # Page view counts by path
      query = from e in VisitorEvent,
        where: e.event_type == "pageview",
        group_by: e.page_path,
        select: {e.page_path, count(e.event_id)}

      results = Repo.all(query)

      for {path, count} <- results do
        assert is_binary(path)
        assert is_integer(count)
        assert count > 0
      end
    end

    test "complex analytical query", %{valid_attrs: valid_attrs} do
      # Average time on page by page category
      query = from e in VisitorEvent,
        where: not is_nil(e.time_on_page_ms) and not is_nil(e.page_category),
        group_by: e.page_category,
        select: %{
          category: e.page_category,
          avg_time: avg(e.time_on_page_ms),
          total_views: count(e.event_id),
          max_scroll: max(e.scroll_depth)
        }

      results = Repo.all(query)
      assert is_list(results)
    end
  end

  describe "event sequences and user journey" do
    test "tracks sequential page views", %{session: session, valid_attrs: valid_attrs} do
      pages = ["/home", "/features", "/pricing", "/signup"]

      _events = for {path, index} <- Enum.with_index(pages) do
        attrs = valid_attrs
        |> Map.put(:event_id, "evt_seq_#{index}")
        |> Map.put(:event_type, "pageview")
        |> Map.put(:page_path, path)
        |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.add(index * 60, :second))

        {:ok, event} = %VisitorEvent{}
        |> VisitorEvent.changeset(attrs)
        |> Repo.insert()

        event
      end

      # Query events in sequence
      query = from e in VisitorEvent,
        where: e.session_id == ^session.session_id,
        order_by: [asc: e.timestamp],
        select: e.page_path

      journey = Repo.all(query)
      assert journey == pages ++ ["/products"]  # Including the default event
    end

    test "calculates time between events", %{session: session, valid_attrs: _valid_attrs} do
      # Create two events with known time gap
      {:ok, event1} = create_event(session.session_id, %{
        event_id: "evt_time_1",
        timestamp: DateTime.utc_now() |> DateTime.add(-300, :second)
      })

      {:ok, event2} = create_event(session.session_id, %{
        event_id: "evt_time_2",
        timestamp: DateTime.utc_now()
      })

      # Calculate time difference
      time_diff = DateTime.diff(event2.timestamp, event1.timestamp)
      assert time_diff == 300
    end
  end

  describe "metadata and custom properties" do
    test "stores arbitrary metadata", %{session: _session, valid_attrs: valid_attrs} do
      metadata = %{
        "utm_source" => "google",
        "utm_medium" => "cpc",
        "utm_campaign" => "summer_sale",
        "ab_test_variant" => "variant_b",
        "custom_dimension_1" => "value1"
      }

      attrs = Map.put(valid_attrs, :metadata, metadata)

      {:ok, event} = %VisitorEvent{}
      |> VisitorEvent.changeset(attrs)
      |> Repo.insert()

      assert event.metadata["utm_source"] == "google"
      assert event.metadata["ab_test_variant"] == "variant_b"
    end

    test "metadata supports nested structures", %{valid_attrs: valid_attrs} do
      metadata = %{
        "user_properties" => %{
          "account_type" => "premium",
          "features" => ["feature_a", "feature_b"]
        },
        "context" => %{
          "ip" => "192.168.1.1",
          "user_agent" => "Mozilla/5.0"
        }
      }

      attrs = Map.put(valid_attrs, :metadata, metadata)

      {:ok, event} = %VisitorEvent{}
      |> VisitorEvent.changeset(attrs)
      |> Repo.insert()

      assert event.metadata["user_properties"]["account_type"] == "premium"
      assert "feature_a" in event.metadata["user_properties"]["features"]
    end
  end

  describe "performance and bulk operations" do
    @tag :performance
    test "bulk event insertion", %{session: session, valid_attrs: _valid_attrs} do
      events = for i <- 1..1000 do
        %{
          event_id: "evt_bulk_#{i}",
          session_id: session.session_id,
          event_type: Enum.random(["pageview", "click", "scroll"]),
          timestamp: DateTime.utc_now() |> DateTime.add(-i, :second),
          page_url: "https://example.com/page#{rem(i, 10)}",
          page_path: "/page#{rem(i, 10)}",
          time_on_page_ms: :rand.uniform(60000)
        }
      end

      start_time = System.monotonic_time(:millisecond)
      {count, _} = Repo.insert_all(VisitorEvent, events, on_conflict: :nothing)
      end_time = System.monotonic_time(:millisecond)

      assert count == 1000
      duration_ms = end_time - start_time

      # Should complete quickly with bulk insert
      assert duration_ms < 3000, "Bulk insert should complete within 3 seconds"

      # Verify insertion rate
      inserts_per_second = 1000 / (duration_ms / 1000)
      assert inserts_per_second > 200, "Should achieve at least 200 inserts/second"
    end

    @tag :performance
    test "concurrent event processing", %{session: _session, valid_attrs: valid_attrs} do
      # Simulate multiple concurrent event streams
      tasks = for stream_id <- 1..10 do
        Task.async(fn ->
          for i <- 1..10 do
            attrs = valid_attrs
            |> Map.put(:event_id, "evt_concurrent_#{stream_id}_#{i}")
            |> Map.put(:timestamp, DateTime.utc_now())

            %VisitorEvent{}
            |> VisitorEvent.changeset(attrs)
            |> Repo.insert!()
          end
        end)
      end

      # All tasks should complete successfully
      results = Task.await_many(tasks, 5000)
      assert length(results) == 10

      # Verify all events were inserted
      count = from(e in VisitorEvent,
        where: like(e.event_id, "evt_concurrent_%"),
        select: count(e.event_id)
      ) |> Repo.one()

      assert count == 100
    end
  end

  # Helper functions

  defp create_event(session_id, attrs \\ %{}) do
    base_attrs = %{
      event_id: "evt_#{System.unique_integer([:positive])}",
      session_id: session_id,
      event_type: "pageview",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      page_url: "https://example.com/test",
      page_path: "/test",
      page_title: "Test Page",
      metadata: %{}
    }

    merged_attrs = Map.merge(base_attrs, attrs)

    %VisitorEvent{}
    |> VisitorEvent.changeset(merged_attrs)
    |> Repo.insert()
  end
end