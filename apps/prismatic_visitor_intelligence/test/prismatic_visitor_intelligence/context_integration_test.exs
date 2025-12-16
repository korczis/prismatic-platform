defmodule PrismaticVisitorIntelligence.ContextIntegrationTest do
  @moduledoc """
  Integration tests for Context module.

  Tests real interactions with ETS cache, session management,
  and dashboard statistics without mocks.
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Context
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, CompanyProfile}
  alias PrismaticVisitorIntelligence.TestHelpers

  setup do
    # Setup ETS tables for testing
    TestHelpers.setup_test_tables()

    on_exit(fn ->
      TestHelpers.cleanup_test_tables()
    end)

    :ok
  end

  describe "get_dashboard_stats/0 integration" do
    test "returns empty stats when no data" do
      {:ok, stats} = Context.get_dashboard_stats()

      assert stats.active_sessions == 0
      assert stats.companies_identified == 0
      assert stats.high_intent_visitors == 0
      assert stats.total_page_views == 0
    end

    test "returns accurate stats after adding sessions" do
      # Create test sessions
      session1 = TestHelpers.build_session(%{
        status: :active,
        intent_score: 0.7,
        page_views: 10,
        engagement_score: 0.5
      })

      session2 = TestHelpers.build_session(%{
        status: :active,
        intent_score: 0.3,
        page_views: 5,
        engagement_score: 0.3
      })

      # Store in ETS
      :ets.insert(:visitor_sessions, {"session:#{session1.session_id}", session1})
      :ets.insert(:visitor_sessions, {"session:#{session2.session_id}", session2})

      {:ok, stats} = Context.get_dashboard_stats()

      assert stats.active_sessions == 2
      assert stats.high_intent_visitors == 1  # Only session1 has intent >= 0.6
      assert stats.total_page_views == 15
    end

    test "counts companies correctly" do
      company = TestHelpers.build_company(%{domain: "test.com"})
      :ets.insert(:visitor_company_profiles, {"company:#{company.company_id}", company})

      {:ok, stats} = Context.get_dashboard_stats()

      assert stats.companies_identified == 1
    end

    test "calculates bot percentage correctly" do
      # One bot, one human
      bot_session = TestHelpers.build_session(%{is_bot: true})
      human_session = TestHelpers.build_session(%{is_bot: false})

      :ets.insert(:visitor_sessions, {"session:#{bot_session.session_id}", bot_session})
      :ets.insert(:visitor_sessions, {"session:#{human_session.session_id}", human_session})

      {:ok, stats} = Context.get_dashboard_stats()

      assert stats.bot_percentage == 50.0
    end

    test "handles mixed session statuses" do
      active = TestHelpers.build_session(%{status: :active})
      inactive = TestHelpers.build_session(%{status: :inactive})
      completed = TestHelpers.build_session(%{status: :completed})

      :ets.insert(:visitor_sessions, {"session:#{active.session_id}", active})
      :ets.insert(:visitor_sessions, {"session:#{inactive.session_id}", inactive})
      :ets.insert(:visitor_sessions, {"session:#{completed.session_id}", completed})

      {:ok, stats} = Context.get_dashboard_stats()

      assert stats.active_sessions == 1
      assert stats.total_sessions == 3
    end
  end

  describe "get_sessions_by_ip/1 integration" do
    test "returns empty list when no sessions match" do
      {:ok, sessions} = Context.get_sessions_by_ip("192.168.1.1")

      assert sessions == []
    end

    test "returns sessions matching IP address" do
      session1 = TestHelpers.build_session(%{ip_address: "192.168.1.1"})
      session2 = TestHelpers.build_session(%{ip_address: "192.168.1.1"})
      session3 = TestHelpers.build_session(%{ip_address: "10.0.0.1"})

      :ets.insert(:visitor_sessions, {"session:#{session1.session_id}", session1})
      :ets.insert(:visitor_sessions, {"session:#{session2.session_id}", session2})
      :ets.insert(:visitor_sessions, {"session:#{session3.session_id}", session3})

      {:ok, sessions} = Context.get_sessions_by_ip("192.168.1.1")

      assert length(sessions) == 2
      assert Enum.all?(sessions, & &1.ip_address == "192.168.1.1")
    end

    test "orders sessions by last_seen_at descending" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      hour_ago = DateTime.add(now, -3600, :second)
      two_hours_ago = DateTime.add(now, -7200, :second)

      session1 = TestHelpers.build_session(%{ip_address: "192.168.1.1", last_seen_at: two_hours_ago})
      session2 = TestHelpers.build_session(%{ip_address: "192.168.1.1", last_seen_at: now})
      session3 = TestHelpers.build_session(%{ip_address: "192.168.1.1", last_seen_at: hour_ago})

      :ets.insert(:visitor_sessions, {"session:#{session1.session_id}", session1})
      :ets.insert(:visitor_sessions, {"session:#{session2.session_id}", session2})
      :ets.insert(:visitor_sessions, {"session:#{session3.session_id}", session3})

      {:ok, sessions} = Context.get_sessions_by_ip("192.168.1.1")

      assert length(sessions) == 3
      # Most recent first
      assert hd(sessions).last_seen_at == now
    end
  end

  describe "get_or_create_session/1 integration" do
    test "creates new session when not exists" do
      attrs = %{
        session_id: "test_session_001",
        ip_address: "192.168.1.100",
        user_agent: "Mozilla/5.0 Test",
        visitor_fingerprint: "fp_test_123"
      }

      {:ok, session} = Context.get_or_create_session(attrs)

      assert session.session_id == "test_session_001"
      assert session.ip_address == "192.168.1.100"
      assert session.status == :active
    end

    test "returns existing session when already exists" do
      attrs = %{
        session_id: "existing_session",
        ip_address: "192.168.1.50"
      }

      {:ok, session1} = Context.get_or_create_session(attrs)
      {:ok, session2} = Context.get_or_create_session(attrs)

      assert session1.id == session2.id
      assert session1.session_id == session2.session_id
    end

    test "generates session_id when not provided" do
      {:ok, session} = Context.get_or_create_session(%{ip_address: "10.0.0.1"})

      assert is_binary(session.session_id)
      assert String.length(session.session_id) > 0
    end

    test "detects bot from user agent" do
      bot_attrs = %{
        session_id: "bot_session",
        user_agent: "Googlebot/2.1 (+http://www.google.com/bot.html)"
      }

      {:ok, session} = Context.get_or_create_session(bot_attrs)

      metadata = session.metadata || %{}
      assert Map.get(metadata, :is_bot) == true
    end
  end

  describe "concurrent access patterns" do
    test "handles concurrent session creation" do
      tasks = for i <- 1..10 do
        Task.async(fn ->
          Context.get_or_create_session(%{
            session_id: "concurrent_session_#{i}",
            ip_address: "192.168.#{i}.1"
          })
        end)
      end

      results = Task.await_many(tasks, 5000)

      assert Enum.all?(results, &match?({:ok, _}, &1))
      assert length(Enum.uniq_by(results, fn {:ok, s} -> s.session_id end)) == 10
    end

    test "handles concurrent stats queries" do
      # Pre-populate some data
      for i <- 1..5 do
        session = TestHelpers.build_session(%{session_id: "preload_#{i}"})
        :ets.insert(:visitor_sessions, {"session:#{session.session_id}", session})
      end

      tasks = for _ <- 1..20 do
        Task.async(fn ->
          Context.get_dashboard_stats()
        end)
      end

      results = Task.await_many(tasks, 5000)

      assert Enum.all?(results, &match?({:ok, _}, &1))
    end
  end

  describe "edge cases" do
    test "handles sessions with nil metadata" do
      session = %VisitorSession{
        session_id: "nil_metadata_session",
        fingerprint: "fp_nil_metadata",
        ip_address: "192.168.1.1",
        user_agent: "Mozilla/5.0 Test",
        is_active: true,
        first_seen_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second),
        last_activity_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second),
        page_views: 0,
        engagement_score: 0.0,
        intent_score: 0.0,
        metadata: nil
      }

      :ets.insert(:visitor_sessions, {"session:#{session.session_id}", session})

      {:ok, stats} = Context.get_dashboard_stats()

      assert stats.active_sessions == 1
      assert stats.bot_percentage == 0.0
    end

    test "handles large number of sessions efficiently" do
      # Create 1000 sessions
      for i <- 1..1000 do
        session = TestHelpers.build_session(%{session_id: "bulk_#{i}"})
        :ets.insert(:visitor_sessions, {"session:bulk_#{i}", session})
      end

      {time_us, {:ok, stats}} = :timer.tc(fn -> Context.get_dashboard_stats() end)

      # Should complete in under 1 second
      assert time_us < 1_000_000
      assert stats.total_sessions == 1000
    end
  end
end
