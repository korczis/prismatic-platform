defmodule Prismatic.VisitorIntelligenceTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.VisitorIntelligence
  alias Prismatic.VisitorIntelligence.{VisitorSession, SessionEvent}

  describe "list_recent_company_visits/2" do
    setup do
      # Create test data for multiple workspaces
      workspace_1 = "workspace-001"
      workspace_2 = "workspace-002"

      # Insert sessions for workspace 1 (with companies)
      session_1 =
        insert_visitor_session(%{
          metadata: %{workspace_id: workspace_1},
          company_name: "Acme Corporation",
          company_domain: "acme.com",
          intent_score: 0.85,
          intent_classification: "hot",
          engagement_score: 0.78,
          last_activity_at: DateTime.add(DateTime.utc_now(), -300, :second)
        })

      session_2 =
        insert_visitor_session(%{
          metadata: %{workspace_id: workspace_1},
          company_name: "TechCorp Inc.",
          company_domain: "techcorp.io",
          intent_score: 0.65,
          intent_classification: "warm",
          engagement_score: 0.55,
          last_activity_at: DateTime.add(DateTime.utc_now(), -600, :second)
        })

      # Insert session without company (should be filtered out)
      _session_3 =
        insert_visitor_session(%{
          metadata: %{workspace_id: workspace_1},
          company_name: nil,
          company_domain: nil,
          intent_score: 0.3,
          engagement_score: 0.2,
          last_activity_at: DateTime.add(DateTime.utc_now(), -900, :second)
        })

      # Insert session for workspace 2 (should be isolated)
      session_4 =
        insert_visitor_session(%{
          metadata: %{workspace_id: workspace_2},
          company_name: "Other Corp",
          company_domain: "other.com",
          intent_score: 0.9,
          engagement_score: 0.85,
          last_activity_at: DateTime.add(DateTime.utc_now(), -100, :second)
        })

      {:ok,
       %{
         workspace_1: workspace_1,
         workspace_2: workspace_2,
         session_1: session_1,
         session_2: session_2,
         session_4: session_4
       }}
    end

    test "returns recent company visits for a specific workspace", %{workspace_1: workspace_1} do
      results = VisitorIntelligence.list_recent_company_visits(workspace_1)

      assert length(results) == 2

      # Check first result (most recent)
      first = List.first(results)
      assert first.company_name == "Acme Corporation"
      assert first.company_domain == "acme.com"
      assert first.intent_label == "High"
      assert first.engagement_percent == 78
      assert first.time_ago =~ ~r/\d+m ago/

      # Check second result
      second = Enum.at(results, 1)
      assert second.company_name == "TechCorp Inc."
      assert second.company_domain == "techcorp.io"
      assert second.intent_label == "Medium"
      assert second.engagement_percent == 55
    end

    test "ensures workspace isolation - no data leakage", %{workspace_1: w1, workspace_2: w2} do
      # Check workspace 1 doesn't see workspace 2 data
      results_w1 = VisitorIntelligence.list_recent_company_visits(w1)
      assert Enum.all?(results_w1, fn r -> r.company_name != "Other Corp" end)

      # Check workspace 2 doesn't see workspace 1 data
      results_w2 = VisitorIntelligence.list_recent_company_visits(w2)
      assert length(results_w2) == 1
      assert List.first(results_w2).company_name == "Other Corp"

      assert Enum.all?(results_w2, fn r ->
               r.company_name not in ["Acme Corporation", "TechCorp Inc."]
             end)
    end

    test "filters out sessions without company identification", %{workspace_1: workspace_1} do
      results = VisitorIntelligence.list_recent_company_visits(workspace_1)

      # Should only get 2 results (sessions with companies), not 3
      assert length(results) == 2
      assert Enum.all?(results, fn r -> r.company_name != nil end)
    end

    test "returns results ordered by most recent activity first", %{workspace_1: workspace_1} do
      results = VisitorIntelligence.list_recent_company_visits(workspace_1)

      assert length(results) >= 2
      # First should be Acme (300 seconds ago)
      assert List.first(results).company_name == "Acme Corporation"
      # Second should be TechCorp (600 seconds ago)
      assert Enum.at(results, 1).company_name == "TechCorp Inc."
    end

    test "respects limit option", %{workspace_1: workspace_1} do
      results = VisitorIntelligence.list_recent_company_visits(workspace_1, limit: 1)

      assert length(results) == 1
      assert List.first(results).company_name == "Acme Corporation"
    end

    test "formats intent labels correctly" do
      workspace = "test-workspace"

      # Test different intent classifications
      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        company_name: "Hot Lead Inc.",
        intent_classification: "hot"
      })

      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        company_name: "Warm Lead Corp.",
        intent_classification: "warm"
      })

      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        company_name: "Cool Lead LLC",
        intent_classification: "cool"
      })

      results = VisitorIntelligence.list_recent_company_visits(workspace)

      result_map = Map.new(results, fn r -> {r.company_name, r.intent_label} end)
      assert result_map["Hot Lead Inc."] == "High"
      assert result_map["Warm Lead Corp."] == "Medium"
      assert result_map["Cool Lead LLC"] == "Low"
    end

    test "handles missing company name by extracting from domain", %{} do
      workspace = "test-workspace"

      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        company_name: nil,
        company_domain: "example.com",
        intent_score: 0.5
      })

      results = VisitorIntelligence.list_recent_company_visits(workspace)

      assert length(results) == 1
      assert List.first(results).company_name == "Example Company"
      assert List.first(results).company_domain == "example.com"
    end
  end

  describe "get_visitors_over_time/4" do
    setup do
      workspace = "workspace-timeline"
      now = DateTime.utc_now()

      # Insert sessions at different times
      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        company_name: "Company A",
        engagement_score: 0.8,
        intent_score: 0.7,
        # 1 hour ago
        last_activity_at: DateTime.add(now, -3600, :second)
      })

      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        company_name: "Company B",
        engagement_score: 0.6,
        intent_score: 0.5,
        # 2 hours ago
        last_activity_at: DateTime.add(now, -7200, :second)
      })

      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        # Unidentified visitor
        company_name: nil,
        engagement_score: 0.3,
        intent_score: 0.2,
        # 30 min ago
        last_activity_at: DateTime.add(now, -1800, :second)
      })

      {:ok, %{workspace: workspace, now: now}}
    end

    test "returns visitor activity timeline for workspace", %{workspace: workspace, now: now} do
      # 24 hours ago
      from = DateTime.add(now, -86400, :second)
      to = now

      {:ok, results} = VisitorIntelligence.get_visitors_over_time(workspace, from, to, "hour")

      assert is_list(results)
      # Should have data for at least the recent hours with activity
      assert length(results) > 0

      # Check structure of results
      first = List.first(results)
      assert Map.has_key?(first, "bucket_time")
      assert Map.has_key?(first, "visitor_count")
      assert Map.has_key?(first, "identified_count")
      assert Map.has_key?(first, "avg_engagement")
      assert Map.has_key?(first, "avg_intent")
    end

    test "filters by workspace correctly", %{workspace: workspace, now: now} do
      other_workspace = "other-workspace"

      # Add session for different workspace
      insert_visitor_session(%{
        metadata: %{workspace_id: other_workspace},
        company_name: "Other Company",
        last_activity_at: DateTime.add(now, -600, :second)
      })

      from = DateTime.add(now, -86400, :second)
      to = now

      {:ok, results_1} = VisitorIntelligence.get_visitors_over_time(workspace, from, to, "hour")

      {:ok, results_2} =
        VisitorIntelligence.get_visitors_over_time(other_workspace, from, to, "hour")

      # Results should be different for different workspaces
      refute results_1 == results_2
    end
  end

  describe "get_script_status/1" do
    test "returns 'active' when recent sessions exist" do
      workspace = "active-workspace"

      # Insert a recent session (within last hour)
      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        # 30 min ago
        last_activity_at: DateTime.add(DateTime.utc_now(), -1800, :second)
      })

      {:ok, status} = VisitorIntelligence.get_script_status(workspace)

      assert status.status == "active"
      assert status.recent_sessions > 0
      assert status.total_sessions > 0
    end

    test "returns 'inactive' when only old sessions exist" do
      workspace = "inactive-workspace"

      # Insert an old session (more than 1 hour ago)
      insert_visitor_session(%{
        metadata: %{workspace_id: workspace},
        # 2 hours ago
        last_activity_at: DateTime.add(DateTime.utc_now(), -7200, :second)
      })

      {:ok, status} = VisitorIntelligence.get_script_status(workspace)

      assert status.status == "inactive"
      assert status.recent_sessions == 0
      assert status.total_sessions > 0
    end

    test "returns 'not_installed' when no sessions exist" do
      workspace = "empty-workspace"

      {:ok, status} = VisitorIntelligence.get_script_status(workspace)

      assert status.status == "not_installed"
      assert status.recent_sessions == 0
      assert status.total_sessions == 0
    end
  end

  # Helper function to insert test visitor sessions
  defp insert_visitor_session(attrs) do
    defaults = %{
      session_id: Ecto.UUID.generate(),
      fingerprint: "test-fingerprint-#{:rand.uniform(10000)}",
      ip_address: %Postgrex.INET{address: {192, 168, 1, :rand.uniform(255)}},
      first_seen_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_activity_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{},
      page_views: :rand.uniform(10),
      total_duration_ms: :rand.uniform(60000),
      engagement_score: :rand.uniform() * 1.0,
      intent_score: :rand.uniform() * 1.0
    }

    attrs = Map.merge(defaults, attrs)

    {:ok, session} =
      %VisitorSession{}
      |> VisitorSession.changeset(attrs)
      |> Repo.insert()

    session
  end
end
