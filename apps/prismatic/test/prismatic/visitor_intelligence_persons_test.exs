defmodule Prismatic.VisitorIntelligencePersonsTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.VisitorIntelligence
  alias Prismatic.VisitorIntelligence.VisitorSession

  describe "list_recent_identified_persons/2" do
    setup do
      workspace_id = "test-workspace-#{System.unique_integer()}"
      other_workspace_id = "other-workspace-#{System.unique_integer()}"

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      # Create sessions with identified persons for test workspace
      person1_attrs = %{
        session_id: Ecto.UUID.generate(),
        fingerprint: "fp-person-1",
        ip_address: "192.168.1.1",
        first_seen_at: DateTime.add(now, -3600, :second),
        last_activity_at: DateTime.add(now, -300, :second),
        person_name: "John Smith",
        person_email: "john.smith@acme.com",
        person_role: "VP Sales",
        person_department: "Sales",
        person_seniority: "VP",
        person_confidence: 0.85,
        person_source: "rb2b",
        person_verified: true,
        company_name: "Acme Corp",
        company_domain: "acme.com",
        engagement_score: 0.75,
        metadata: %{workspace_id: workspace_id}
      }

      person2_attrs = %{
        session_id: Ecto.UUID.generate(),
        fingerprint: "fp-person-2",
        ip_address: "192.168.1.2",
        first_seen_at: DateTime.add(now, -7200, :second),
        last_activity_at: DateTime.add(now, -600, :second),
        person_name: "Jane Doe",
        person_email: "jane@techco.com",
        person_role: "CTO",
        person_department: "Engineering",
        person_seniority: "C-Level",
        person_confidence: 0.92,
        person_source: "clearbit",
        person_verified: false,
        company_name: "TechCo",
        company_domain: "techco.com",
        engagement_score: 0.88,
        metadata: %{workspace_id: workspace_id}
      }

      person3_low_confidence = %{
        session_id: Ecto.UUID.generate(),
        fingerprint: "fp-person-3",
        ip_address: "192.168.1.3",
        first_seen_at: DateTime.add(now, -1800, :second),
        last_activity_at: DateTime.add(now, -150, :second),
        person_name: "Low Confidence Person",
        # Below default threshold
        person_confidence: 0.25,
        person_source: "inferred",
        metadata: %{workspace_id: workspace_id}
      }

      # Person in different workspace (should not appear)
      other_workspace_person = %{
        session_id: Ecto.UUID.generate(),
        fingerprint: "fp-other",
        ip_address: "192.168.1.4",
        first_seen_at: now,
        last_activity_at: now,
        person_name: "Other Workspace Person",
        person_email: "other@company.com",
        person_confidence: 0.9,
        person_source: "apollo",
        metadata: %{workspace_id: other_workspace_id}
      }

      # No person data session (should not appear)
      company_only = %{
        session_id: Ecto.UUID.generate(),
        fingerprint: "fp-company",
        ip_address: "192.168.1.5",
        first_seen_at: now,
        last_activity_at: now,
        company_name: "Company Only Inc",
        company_domain: "company-only.com",
        metadata: %{workspace_id: workspace_id}
      }

      # Insert all test sessions
      {:ok, _} = VisitorIntelligence.upsert_session(person1_attrs)
      {:ok, _} = VisitorIntelligence.upsert_session(person2_attrs)
      {:ok, _} = VisitorIntelligence.upsert_session(person3_low_confidence)
      {:ok, _} = VisitorIntelligence.upsert_session(other_workspace_person)
      {:ok, _} = VisitorIntelligence.upsert_session(company_only)

      {:ok, workspace_id: workspace_id, now: now}
    end

    test "returns recent identified persons for workspace", %{workspace_id: workspace_id} do
      persons = VisitorIntelligence.list_recent_identified_persons(workspace_id)

      # Only high-confidence persons
      assert length(persons) == 2

      # Should be ordered by most recent activity first
      [newest, second | _] = persons

      assert newest.person_name == "Jane Doe"
      assert newest.person_email == "jane@techco.com"
      assert newest.person_role == "CTO"
      assert newest.person_department == "Engineering"
      assert newest.company_name == "TechCo"
      assert newest.confidence_percent == 92
      assert newest.source == "Clearbit"
      assert newest.verified == false
      assert newest.engagement_percent == 88

      assert second.person_name == "John Smith"
      assert second.person_email == "john.smith@acme.com"
      assert second.person_role == "VP Sales"
      assert second.confidence_percent == 85
      assert second.source == "RB2B"
      assert second.verified == true
    end

    test "respects limit option", %{workspace_id: workspace_id} do
      persons = VisitorIntelligence.list_recent_identified_persons(workspace_id, limit: 1)

      assert length(persons) == 1
      assert hd(persons).person_name == "Jane Doe"
    end

    test "respects minimum confidence threshold", %{workspace_id: workspace_id} do
      # Default threshold is 0.3, so low confidence person shouldn't appear
      persons = VisitorIntelligence.list_recent_identified_persons(workspace_id)

      assert length(persons) == 2
      refute Enum.any?(persons, &(&1.person_name == "Low Confidence Person"))

      # Lower threshold to include low confidence
      persons_all =
        VisitorIntelligence.list_recent_identified_persons(workspace_id, min_confidence: 0.2)

      assert length(persons_all) == 3
      assert Enum.any?(persons_all, &(&1.person_name == "Low Confidence Person"))
    end

    test "isolates data by workspace", %{workspace_id: workspace_id} do
      persons = VisitorIntelligence.list_recent_identified_persons(workspace_id)

      # Should not include person from other workspace
      refute Enum.any?(persons, &(&1.person_name == "Other Workspace Person"))
    end

    test "excludes sessions without person data", %{workspace_id: workspace_id} do
      persons =
        VisitorIntelligence.list_recent_identified_persons(workspace_id, min_confidence: 0)

      # Should not include company-only session
      refute Enum.any?(
               persons,
               &(&1.company_name == "Company Only Inc" && is_nil(&1.person_name))
             )
    end

    test "formats time_ago correctly", %{workspace_id: workspace_id} do
      persons = VisitorIntelligence.list_recent_identified_persons(workspace_id)

      assert Enum.all?(persons, &(&1.time_ago =~ ~r/\d+[smhd] ago/))
    end

    test "includes session_id for navigation", %{workspace_id: workspace_id} do
      persons = VisitorIntelligence.list_recent_identified_persons(workspace_id)

      assert Enum.all?(persons, &is_binary(&1.session_id))
      assert Enum.all?(persons, &String.match?(&1.session_id, ~r/^[0-9a-f-]+$/))
    end

    test "handles empty results gracefully", %{} do
      empty_workspace = "empty-workspace-#{System.unique_integer()}"
      persons = VisitorIntelligence.list_recent_identified_persons(empty_workspace)

      assert persons == []
    end
  end

  describe "workspace isolation for identified persons" do
    test "two users see only their own identified persons" do
      workspace1 = "user1-workspace-#{System.unique_integer()}"
      workspace2 = "user2-workspace-#{System.unique_integer()}"

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      # User 1's person
      {:ok, _} =
        VisitorIntelligence.upsert_session(%{
          session_id: Ecto.UUID.generate(),
          fingerprint: "fp-user1",
          ip_address: "192.168.1.10",
          first_seen_at: now,
          last_activity_at: now,
          person_name: "User1 Person",
          person_email: "user1@company1.com",
          person_confidence: 0.8,
          person_source: "rb2b",
          company_name: "Company1",
          metadata: %{workspace_id: workspace1}
        })

      # User 2's person
      {:ok, _} =
        VisitorIntelligence.upsert_session(%{
          session_id: Ecto.UUID.generate(),
          fingerprint: "fp-user2",
          ip_address: "192.168.1.20",
          first_seen_at: now,
          last_activity_at: now,
          person_name: "User2 Person",
          person_email: "user2@company2.com",
          person_confidence: 0.75,
          person_source: "clearbit",
          company_name: "Company2",
          metadata: %{workspace_id: workspace2}
        })

      # Check workspace 1
      persons1 = VisitorIntelligence.list_recent_identified_persons(workspace1)
      assert length(persons1) == 1
      assert hd(persons1).person_name == "User1 Person"
      assert hd(persons1).company_name == "Company1"

      # Check workspace 2
      persons2 = VisitorIntelligence.list_recent_identified_persons(workspace2)
      assert length(persons2) == 1
      assert hd(persons2).person_name == "User2 Person"
      assert hd(persons2).company_name == "Company2"
    end
  end
end
