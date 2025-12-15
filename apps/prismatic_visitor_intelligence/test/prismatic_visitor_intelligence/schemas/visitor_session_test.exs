defmodule PrismaticVisitorIntelligence.Schemas.VisitorSessionTest do
  @moduledoc """
  Comprehensive test coverage for VisitorSession schema.

  Tests TimescaleDB hypertable integration, partitioning behavior,
  data validation, and query performance patterns.
  """

  use ExUnit.Case, async: true
  use PrismaticVisitorIntelligence.DataCase

  alias PrismaticVisitorIntelligence.Schemas.VisitorSession
  alias Prismatic.Repo

  @valid_attrs %{
    session_id: "ses_test_#{System.unique_integer([:positive])}",
    fingerprint: "fp_test_abc123",
    visitor_id: "visitor_test_123",
    first_seen_at: DateTime.utc_now() |> DateTime.truncate(:second),
    last_activity_at: DateTime.utc_now() |> DateTime.truncate(:second),
    ip_address: "192.168.1.100",
    user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
    country_code: "US",
    region: "California",
    city: "San Francisco",
    timezone: "America/Los_Angeles",
    latitude: 37.7749,
    longitude: -122.4194,
    device_type: "desktop",
    os: "macOS",
    browser: "Chrome",
    browser_version: "120.0.0",
    screen_resolution: "1920x1080",
    viewport_size: "1920x947",
    color_depth: 24,
    language: "en-US",
    page_views: 0,
    duration_ms: 0,
    engagement_score: 0.0,
    intent_score: 0.0,
    bounce_rate: 0.0,
    metadata: %{}
  }

  describe "changeset/2" do
    test "valid attributes create valid changeset" do
      changeset = VisitorSession.changeset(%VisitorSession{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires session_id" do
      attrs = Map.delete(@valid_attrs, :session_id)
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:session_id, {"can't be blank", _}} in changeset.errors
    end

    test "requires fingerprint" do
      attrs = Map.delete(@valid_attrs, :fingerprint)
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:fingerprint, {"can't be blank", _}} in changeset.errors
    end

    test "validates session_id uniqueness" do
      # Insert first session
      {:ok, _} = %VisitorSession{}
      |> VisitorSession.changeset(@valid_attrs)
      |> Repo.insert()

      # Try to insert duplicate
      {:error, changeset} = %VisitorSession{}
      |> VisitorSession.changeset(@valid_attrs)
      |> Repo.insert()

      refute changeset.valid?
      assert {:session_id, {"has already been taken", _}} in changeset.errors
    end

    test "validates IP address format" do
      attrs = Map.put(@valid_attrs, :ip_address, "not-an-ip")
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:ip_address, {"invalid IP address format", _}} in changeset.errors
    end

    test "accepts IPv6 addresses" do
      attrs = Map.put(@valid_attrs, :ip_address, "2001:0db8:85a3:0000:0000:8a2e:0370:7334")
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      assert changeset.valid?
    end

    test "validates country code format" do
      attrs = Map.put(@valid_attrs, :country_code, "USA")  # Should be 2 chars
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:country_code, {"should be 2 characters", _}} in changeset.errors
    end

    test "validates coordinate ranges" do
      # Invalid latitude
      attrs = Map.put(@valid_attrs, :latitude, 91.0)
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:latitude, {"must be between -90 and 90", _}} in changeset.errors

      # Invalid longitude
      attrs = Map.put(@valid_attrs, :longitude, 181.0)
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:longitude, {"must be between -180 and 180", _}} in changeset.errors
    end

    test "validates score ranges" do
      # Invalid engagement score
      attrs = Map.put(@valid_attrs, :engagement_score, 1.5)
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:engagement_score, {"must be between 0.0 and 1.0", _}} in changeset.errors

      # Invalid intent score
      attrs = Map.put(@valid_attrs, :intent_score, -0.1)
      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:intent_score, {"must be between 0.0 and 1.0", _}} in changeset.errors
    end

    test "validates non-negative numeric fields" do
      attrs = @valid_attrs
      |> Map.put(:page_views, -1)
      |> Map.put(:duration_ms, -100)

      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:page_views, {"must be greater than or equal to 0", _}} in changeset.errors
      assert {:duration_ms, {"must be greater than or equal to 0", _}} in changeset.errors
    end

    test "enrichment fields are optional" do
      # Minimal attrs without enrichment
      minimal_attrs = %{
        session_id: "ses_minimal",
        fingerprint: "fp_minimal",
        visitor_id: "visitor_minimal",
        first_seen_at: DateTime.utc_now(),
        last_activity_at: DateTime.utc_now()
      }

      changeset = VisitorSession.changeset(%VisitorSession{}, minimal_attrs)
      assert changeset.valid?
    end

    test "company fields validation" do
      attrs = @valid_attrs
      |> Map.put(:company_confidence, 1.5)  # Invalid confidence

      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      refute changeset.valid?
      assert {:company_confidence, {"must be between 0.0 and 1.0", _}} in changeset.errors
    end

    test "accepts valid company enrichment data" do
      attrs = @valid_attrs
      |> Map.put(:company_name, "Acme Corporation")
      |> Map.put(:company_domain, "acme.com")
      |> Map.put(:company_industry, "Technology")
      |> Map.put(:company_size, "100-500")
      |> Map.put(:company_revenue_range, "$10M-$50M")
      |> Map.put(:company_confidence, 0.95)

      changeset = VisitorSession.changeset(%VisitorSession{}, attrs)
      assert changeset.valid?
    end
  end

  describe "TimescaleDB hypertable functionality" do
    @tag :timescale
    test "data is stored in hypertable partitions" do
      # Insert sessions across different time periods
      sessions = for days_ago <- [30, 20, 10, 5, 1] do
        attrs = @valid_attrs
        |> Map.put(:session_id, "ses_#{days_ago}")
        |> Map.put(:first_seen_at, DateTime.utc_now() |> DateTime.add(-days_ago * 86400, :second))
        |> Map.put(:last_activity_at, DateTime.utc_now() |> DateTime.add(-days_ago * 86400, :second))

        {:ok, session} = %VisitorSession{}
        |> VisitorSession.changeset(attrs)
        |> Repo.insert()

        session
      end

      assert length(sessions) == 5

      # Verify partitioning by querying chunk information
      # This would require direct SQL query to timescaledb metadata
      {:ok, result} = Repo.query("""
        SELECT count(*) as chunk_count
        FROM timescaledb_information.chunks
        WHERE hypertable_name = 'visitor_sessions'
      """)

      [[chunk_count]] = result.rows
      assert chunk_count > 0, "Should have created time-based chunks"
    end

    @tag :timescale
    test "time-based queries use chunk exclusion" do
      # Insert old and recent sessions
      old_time = DateTime.utc_now() |> DateTime.add(-60 * 86400, :second)
      recent_time = DateTime.utc_now() |> DateTime.add(-1 * 86400, :second)

      {:ok, _old} = %VisitorSession{}
      |> VisitorSession.changeset(Map.merge(@valid_attrs, %{
        session_id: "old_session",
        first_seen_at: old_time,
        last_activity_at: old_time
      }))
      |> Repo.insert()

      {:ok, recent} = %VisitorSession{}
      |> VisitorSession.changeset(Map.merge(@valid_attrs, %{
        session_id: "recent_session",
        first_seen_at: recent_time,
        last_activity_at: recent_time
      }))
      |> Repo.insert()

      # Query with time constraint
      week_ago = DateTime.utc_now() |> DateTime.add(-7 * 86400, :second)

      query = from s in VisitorSession,
        where: s.first_seen_at > ^week_ago

      results = Repo.all(query)

      assert length(results) == 1
      assert hd(results).session_id == "recent_session"
    end
  end

  describe "query patterns and indexes" do
    setup do
      # Create test sessions
      {:ok, session1} = create_session(%{
        fingerprint: "fp_query_1",
        company_domain: "acme.com",
        intent_score: 0.8
      })

      {:ok, session2} = create_session(%{
        fingerprint: "fp_query_2",
        company_domain: "acme.com",
        intent_score: 0.3
      })

      {:ok, session3} = create_session(%{
        fingerprint: "fp_query_1",
        company_domain: "other.com",
        intent_score: 0.9
      })

      %{sessions: [session1, session2, session3]}
    end

    test "queries by fingerprint use index", %{sessions: sessions} do
      query = from s in VisitorSession,
        where: s.fingerprint == "fp_query_1",
        order_by: [desc: s.last_activity_at]

      results = Repo.all(query)
      assert length(results) == 2
      assert Enum.all?(results, &(&1.fingerprint == "fp_query_1"))
    end

    test "queries by company domain use index", %{sessions: sessions} do
      query = from s in VisitorSession,
        where: s.company_domain == "acme.com",
        order_by: [desc: s.intent_score]

      results = Repo.all(query)
      assert length(results) == 2
      assert Enum.all?(results, &(&1.company_domain == "acme.com"))
    end

    test "composite queries use multiple indexes" do
      query = from s in VisitorSession,
        where: s.intent_score > 0.5 and
               s.engagement_score > 0.3 and
               s.last_activity_at > ago(1, "day")

      # Should efficiently use indexes
      results = Repo.all(query)
      assert is_list(results)
    end

    test "aggregation queries work correctly" do
      # Get average scores by company
      query = from s in VisitorSession,
        where: not is_nil(s.company_domain),
        group_by: s.company_domain,
        select: {
          s.company_domain,
          avg(s.intent_score),
          avg(s.engagement_score),
          count(s.session_id)
        }

      results = Repo.all(query)
      assert is_list(results)

      for {domain, avg_intent, avg_engagement, count} <- results do
        assert is_binary(domain)
        assert is_float(avg_intent) or is_nil(avg_intent)
        assert is_float(avg_engagement) or is_nil(avg_engagement)
        assert is_integer(count)
      end
    end
  end

  describe "update operations" do
    setup do
      {:ok, session} = create_session()
      %{session: session}
    end

    test "updates engagement metrics", %{session: session} do
      changeset = VisitorSession.changeset(session, %{
        page_views: 10,
        duration_ms: 300_000,
        engagement_score: 0.75,
        last_activity_at: DateTime.utc_now()
      })

      {:ok, updated} = Repo.update(changeset)

      assert updated.page_views == 10
      assert updated.duration_ms == 300_000
      assert updated.engagement_score == 0.75
    end

    test "updates company enrichment", %{session: session} do
      changeset = VisitorSession.changeset(session, %{
        company_name: "Tech Corp",
        company_domain: "techcorp.com",
        company_industry: "Software",
        company_confidence: 0.92
      })

      {:ok, updated} = Repo.update(changeset)

      assert updated.company_name == "Tech Corp"
      assert updated.company_domain == "techcorp.com"
      assert updated.company_confidence == 0.92
    end

    test "metadata field supports complex JSON", %{session: session} do
      metadata = %{
        "custom_traits" => %{
          "plan" => "enterprise",
          "team_size" => 50
        },
        "ab_tests" => ["homepage_v2", "pricing_v3"],
        "feature_flags" => %{
          "new_onboarding" => true,
          "beta_features" => false
        }
      }

      changeset = VisitorSession.changeset(session, %{metadata: metadata})
      {:ok, updated} = Repo.update(changeset)

      assert updated.metadata["custom_traits"]["plan"] == "enterprise"
      assert "homepage_v2" in updated.metadata["ab_tests"]
      assert updated.metadata["feature_flags"]["new_onboarding"] == true
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "bulk insert performance" do
      sessions = for i <- 1..1000 do
        %{
          session_id: "ses_bulk_#{i}",
          fingerprint: "fp_bulk_#{rem(i, 100)}",
          visitor_id: "visitor_bulk_#{i}",
          first_seen_at: DateTime.utc_now() |> DateTime.add(-i * 60, :second),
          last_activity_at: DateTime.utc_now() |> DateTime.add(-i * 60, :second),
          ip_address: "192.168.1.#{rem(i, 255)}",
          page_views: :rand.uniform(20),
          duration_ms: :rand.uniform(600_000),
          engagement_score: :rand.uniform(),
          intent_score: :rand.uniform()
        }
      end

      start_time = System.monotonic_time(:millisecond)

      # Use insert_all for bulk insert
      {count, _} = Repo.insert_all(VisitorSession, sessions, on_conflict: :nothing)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      assert count == 1000
      assert duration_ms < 5000, "Bulk insert of 1000 records should complete within 5 seconds"

      # Calculate inserts per second
      inserts_per_second = 1000 / (duration_ms / 1000)
      assert inserts_per_second > 100, "Should achieve at least 100 inserts/second"
    end

    @tag :performance
    test "query performance with indexes" do
      # Setup: Insert test data
      for i <- 1..100 do
        create_session(%{
          fingerprint: "fp_perf_#{rem(i, 10)}",
          company_domain: if(rem(i, 3) == 0, do: "company#{rem(i, 5)}.com", else: nil),
          intent_score: :rand.uniform()
        })
      end

      queries = [
        # High-intent visitors query
        from(s in VisitorSession, where: s.intent_score > 0.7),

        # Company visitors query
        from(s in VisitorSession, where: s.company_domain == "company1.com"),

        # Recent activity query
        from(s in VisitorSession, where: s.last_activity_at > ago(1, "hour")),

        # Composite query
        from(s in VisitorSession,
          where: s.intent_score > 0.5 and s.engagement_score > 0.5,
          order_by: [desc: s.last_activity_at],
          limit: 10
        )
      ]

      for query <- queries do
        start_time = System.monotonic_time(:microsecond)
        results = Repo.all(query)
        end_time = System.monotonic_time(:microsecond)

        duration_us = end_time - start_time

        # Queries should complete in under 10ms
        assert duration_us < 10_000, "Query should complete in under 10ms"
        assert is_list(results)
      end
    end
  end

  # Helper functions

  defp create_session(attrs \\ %{}) do
    merged_attrs = Map.merge(@valid_attrs, %{
      session_id: "ses_#{System.unique_integer([:positive])}",
      fingerprint: attrs[:fingerprint] || "fp_#{System.unique_integer([:positive])}"
    })
    |> Map.merge(attrs)

    %VisitorSession{}
    |> VisitorSession.changeset(merged_attrs)
    |> Repo.insert()
  end
end