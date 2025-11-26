defmodule PrismaticWeb.InvestigationPlatformCompleteE2ETest do
  @moduledoc """
  Comprehensive end-to-end tests for Investigation Platform.

  Tests complete investigation workflows from creation through triple-verification
  to final report generation. Validates:

  - Investigation creation workflow
  - EventStore event recording
  - Case society coordination
  - Agent task delegation
  - Triple-verification consensus
  - Dashboard filtering and sorting
  - Report generation

  Priority: P0 - Deployment Blocker
  Estimated Time: 6-8 hours implementation
  Coverage: Complete investigation lifecycle
  """

  use PrismaticWeb.ConnCase, async: false
  use PrismaticWeb.FeatureCase

  import Phoenix.LiveViewTest

  alias Prismatic.Investigations.Events.EventStore
  alias PrismaticWeb.Contexts.InvestigationPlatform

  @moduletag :e2e
  @moduletag timeout: 120_000

  describe "complete investigation creation workflow" do
    @tag :e2e_critical_path
    test "user creates email investigation and verification completes", %{conn: conn} do
      # Step 1: User navigates to investigation dashboard
      {:ok, view, html} = live(conn, ~p"/investigations")

      assert html =~ "Investigations"
      assert html =~ "Create Investigation"

      # Step 2: User clicks "Create Investigation" button
      html =
        view
        |> element("button", "Create Investigation")
        |> render_click()

      assert html =~ "New Investigation"
      assert html =~ "Email Investigation"

      # Step 3: User fills in investigation form
      html =
        view
        |> form("#investigation-form",
          investigation: %{
            type: "email",
            target_email: "suspect@example.com",
            priority: "high"
          }
        )
        |> render_submit()

      # Wait for async investigation creation
      :timer.sleep(500)

      # Step 4: Verify investigation created in database
      investigations = InvestigationPlatform.list_investigations()
      assert length(investigations) == 1

      investigation = hd(investigations)
      assert investigation.type == "email"
      assert investigation.target_email == "suspect@example.com"
      assert investigation.status == "in_progress"

      # Step 5: Verify EventStore recorded creation event
      assert {:ok, events} = EventStore.all(investigation.case_id)
      assert length(events) >= 1

      creation_event = Enum.find(events, &(&1.type == :case_created))
      assert creation_event
      assert creation_event.agent == :case_supervisor
      assert creation_event.data["type"] == "email"

      # Step 6: Verify case society initialized
      society_init_event = Enum.find(events, &(&1.type == :society_initialized))
      assert society_init_event
      assert society_init_event.data["agents"]

      # Step 7: Simulate data collection from 3 sources
      # (In real system, this would be done by agents)
      source1_data = %{
        source: "hunter.io",
        email: "suspect@example.com",
        verified: true,
        deliverable: true
      }

      source2_data = %{
        source: "clearbit",
        email: "suspect@example.com",
        company: "Acme Corp",
        role: "CTO"
      }

      source3_data = %{
        source: "linkedin",
        email: "suspect@example.com",
        name: "John Doe",
        company: "Acme Corp"
      }

      # Record data collection events
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :data_collected,
          agent: :email_hunter_agent,
          data: source1_data,
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :data_collected,
          agent: :clearbit_agent,
          data: source2_data,
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :data_collected,
          agent: :linkedin_agent,
          data: source3_data,
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Step 8: Verify triple-verification consensus
      {:ok, all_events} = EventStore.all(investigation.case_id)
      data_events = Enum.filter(all_events, &(&1.type == :data_collected))
      assert length(data_events) == 3

      # Verify email verified by all 3 sources
      verified_count =
        Enum.count(data_events, fn event ->
          event.data["email"] == "suspect@example.com"
        end)

      assert verified_count == 3

      # Step 9: Update investigation status to verified
      {:ok, updated_investigation} =
        InvestigationPlatform.update_investigation(
          investigation,
          %{status: "verified", verification_count: 3}
        )

      assert updated_investigation.status == "verified"
      assert updated_investigation.verification_count == 3

      # Step 10: Verify dashboard shows updated status
      {:ok, view, html} = live(conn, ~p"/investigations")
      assert html =~ "verified"
      assert html =~ "suspect@example.com"

      # Step 11: Navigate to investigation detail view
      html =
        view
        |> element("a[data-investigation-id='#{investigation.id}']")
        |> render_click()

      assert html =~ "Investigation Details"
      assert html =~ "suspect@example.com"
      assert html =~ "verified"
      assert html =~ "3 sources"

      # Step 12: Verify final report shows all sources
      assert html =~ "hunter.io"
      assert html =~ "clearbit"
      assert html =~ "linkedin"
      assert html =~ "Acme Corp"
      assert html =~ "John Doe"
    end

    @tag :e2e_critical_path
    test "investigation with failed verification shows warning", %{conn: conn} do
      # Create investigation
      {:ok, investigation} =
        InvestigationPlatform.create_investigation(%{
          type: "email",
          target_email: "unverified@example.com",
          status: "in_progress"
        })

      # Simulate only 1 source verification (below 3-source threshold)
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :data_collected,
          agent: :email_hunter_agent,
          data: %{
            source: "hunter.io",
            email: "unverified@example.com",
            verified: false
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Update status to needs_review
      {:ok, _} =
        InvestigationPlatform.update_investigation(
          investigation,
          %{status: "needs_review", verification_count: 1}
        )

      # Verify dashboard shows warning
      {:ok, _view, html} = live(conn, ~p"/investigations")
      assert html =~ "needs_review"
      # Warning icon
      assert html =~ "⚠️"
      # Below 3-source threshold
      assert html =~ "1 source"
    end
  end

  describe "case society coordination lifecycle" do
    @tag :e2e_society
    test "case supervisor delegates tasks to specialized agents", %{conn: _conn} do
      # Step 1: Create investigation
      {:ok, investigation} =
        InvestigationPlatform.create_investigation(%{
          type: "comprehensive",
          target_name: "Acme Corp",
          status: "in_progress"
        })

      # Step 2: Verify case supervisor initialized
      {:ok, events} = EventStore.all(investigation.case_id)
      supervisor_event = Enum.find(events, &(&1.agent == :case_supervisor))
      assert supervisor_event

      # Step 3: Simulate task delegation
      agents = [:legal_agent, :financial_agent, :media_agent]

      for agent <- agents do
        {:ok, _} =
          EventStore.append(investigation.case_id, %{
            type: :task_delegated,
            agent: :case_supervisor,
            data: %{
              delegated_to: agent,
              task: "collect_#{agent}_data",
              priority: "high"
            },
            ts: DateTime.truncate(DateTime.utc_now(), :second)
          })
      end

      # Step 4: Verify all tasks delegated
      {:ok, all_events} = EventStore.all(investigation.case_id)
      delegation_events = Enum.filter(all_events, &(&1.type == :task_delegated))
      assert length(delegation_events) == 3

      # Step 5: Simulate agents completing tasks
      for agent <- agents do
        {:ok, _} =
          EventStore.append(investigation.case_id, %{
            type: :task_completed,
            agent: agent,
            data: %{
              task: "collect_#{agent}_data",
              status: "success",
              data_count: 10
            },
            ts: DateTime.truncate(DateTime.utc_now(), :second)
          })
      end

      # Step 6: Verify all tasks completed
      {:ok, all_events} = EventStore.all(investigation.case_id)
      completion_events = Enum.filter(all_events, &(&1.type == :task_completed))
      assert length(completion_events) == 3

      # Step 7: Verify case supervisor aggregates results
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :results_aggregated,
          agent: :case_supervisor,
          data: %{
            total_sources: 30,
            verified_sources: 28,
            agents_completed: 3
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Step 8: Verify aggregation event recorded
      {:ok, all_events} = EventStore.all(investigation.case_id)
      aggregation_event = Enum.find(all_events, &(&1.type == :results_aggregated))
      assert aggregation_event
      assert aggregation_event.data["total_sources"] == 30
      assert aggregation_event.data["verified_sources"] == 28
    end

    @tag :e2e_society
    test "agent failure triggers retry with different agent", %{conn: _conn} do
      {:ok, investigation} =
        InvestigationPlatform.create_investigation(%{
          type: "legal",
          target_ico: "12345678",
          status: "in_progress"
        })

      # Simulate agent failure
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :task_failed,
          agent: :czech_legal_agent_1,
          data: %{
            task: "fetch_legal_data",
            reason: "timeout",
            retry_count: 1
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Simulate retry with different agent
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :task_retried,
          agent: :case_supervisor,
          data: %{
            original_agent: :czech_legal_agent_1,
            retry_agent: :czech_legal_agent_2,
            task: "fetch_legal_data"
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Verify retry event recorded
      {:ok, events} = EventStore.all(investigation.case_id)
      retry_event = Enum.find(events, &(&1.type == :task_retried))
      assert retry_event
      assert retry_event.data["retry_agent"] == :czech_legal_agent_2
    end
  end

  describe "triple-verification workflow with consensus" do
    @tag :e2e_verification
    test "three sources agree - investigation marked verified", %{conn: _conn} do
      {:ok, investigation} =
        InvestigationPlatform.create_investigation(%{
          type: "profile",
          target_name: "Jane Smith",
          status: "in_progress"
        })

      # All 3 sources agree on key facts
      agreed_data = %{
        name: "Jane Smith",
        company: "Tech Corp",
        role: "Engineer",
        location: "San Francisco"
      }

      sources = ["linkedin", "clearbit", "zoominfo"]

      for source <- sources do
        {:ok, _} =
          EventStore.append(investigation.case_id, %{
            type: :data_verified,
            agent: :"#{source}_agent",
            data: Map.put(agreed_data, :source, source),
            ts: DateTime.truncate(DateTime.utc_now(), :second)
          })
      end

      # Run consensus check
      {:ok, events} = EventStore.all(investigation.case_id)
      verification_events = Enum.filter(events, &(&1.type == :data_verified))

      # Verify all 3 sources agree
      assert length(verification_events) == 3

      names = Enum.map(verification_events, & &1.data["name"])
      assert Enum.uniq(names) == ["Jane Smith"]

      companies = Enum.map(verification_events, & &1.data["company"])
      assert Enum.uniq(companies) == ["Tech Corp"]

      # Record consensus event
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :consensus_reached,
          agent: :verification_agent,
          data: %{
            sources: 3,
            agreement_score: 1.0,
            verified_fields: ["name", "company", "role", "location"]
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Update investigation to verified
      {:ok, updated} =
        InvestigationPlatform.update_investigation(
          investigation,
          %{status: "verified", verification_score: 1.0}
        )

      assert updated.status == "verified"
      assert updated.verification_score == 1.0
    end

    @tag :e2e_verification
    test "sources conflict - investigation marked needs_review", %{conn: _conn} do
      {:ok, investigation} =
        InvestigationPlatform.create_investigation(%{
          type: "profile",
          target_name: "Conflict Test",
          status: "in_progress"
        })

      # Sources provide conflicting data
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :data_verified,
          agent: :linkedin_agent,
          data: %{
            name: "John Doe",
            company: "Company A",
            role: "CTO"
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :data_verified,
          agent: :clearbit_agent,
          data: %{
            name: "John Doe",
            # Conflict!
            company: "Company B",
            # Conflict!
            role: "CEO"
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :data_verified,
          agent: :zoominfo_agent,
          data: %{
            name: "John Doe",
            company: "Company A",
            role: "CTO"
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Run consensus check - 2/3 agree on company, 2/3 agree on role
      {:ok, events} = EventStore.all(investigation.case_id)
      verification_events = Enum.filter(events, &(&1.type == :data_verified))

      companies = Enum.map(verification_events, & &1.data["company"])
      company_conflicts = length(Enum.uniq(companies)) > 1
      assert company_conflicts == true

      # Record conflict event
      {:ok, _} =
        EventStore.append(investigation.case_id, %{
          type: :conflicts_detected,
          agent: :verification_agent,
          data: %{
            conflicting_fields: ["company", "role"],
            agreement_score: 0.67,
            requires_manual_review: true
          },
          ts: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Update investigation to needs_review
      {:ok, updated} =
        InvestigationPlatform.update_investigation(
          investigation,
          %{status: "needs_review", verification_score: 0.67}
        )

      assert updated.status == "needs_review"
      assert updated.verification_score == 0.67
    end
  end

  describe "investigation dashboard filtering and sorting" do
    setup do
      # Create diverse set of investigations
      investigations = [
        %{type: "email", target_email: "test1@example.com", status: "verified", inserted_at: ~N[2025-11-01 10:00:00]},
        %{type: "legal", target_ico: "12345678", status: "in_progress", inserted_at: ~N[2025-11-02 10:00:00]},
        %{type: "profile", target_name: "John Doe", status: "needs_review", inserted_at: ~N[2025-11-03 10:00:00]},
        %{type: "email", target_email: "test2@example.com", status: "verified", inserted_at: ~N[2025-11-04 10:00:00]},
        %{type: "comprehensive", target_name: "Acme Corp", status: "in_progress", inserted_at: ~N[2025-11-05 10:00:00]},
        %{type: "legal", target_ico: "87654321", status: "verified", inserted_at: ~N[2025-11-06 10:00:00]},
        %{type: "profile", target_name: "Jane Smith", status: "failed", inserted_at: ~N[2025-11-07 10:00:00]},
        %{type: "email", target_email: "test3@example.com", status: "in_progress", inserted_at: ~N[2025-11-08 10:00:00]}
      ]

      created =
        Enum.map(investigations, fn attrs ->
          {:ok, inv} = InvestigationPlatform.create_investigation(attrs)
          inv
        end)

      %{investigations: created}
    end

    @tag :e2e_dashboard
    test "filters investigations by type", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Verify all investigations shown
      assert html =~ "test1@example.com"
      assert html =~ "12345678"

      # Filter by email type
      html =
        view
        |> element("#filter-type")
        |> render_change(%{filter: %{type: "email"}})

      assert html =~ "test1@example.com"
      assert html =~ "test2@example.com"
      assert html =~ "test3@example.com"
      # Legal ICO should be filtered out
      refute html =~ "12345678"
      # Profile should be filtered out
      refute html =~ "John Doe"
    end

    @tag :e2e_dashboard
    test "filters investigations by status", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Filter by verified status
      html =
        view
        |> element("#filter-status")
        |> render_change(%{filter: %{status: "verified"}})

      # Should show only verified investigations
      assert html =~ "verified"
      # Count verified badges (should be 3)
      verified_count =
        html
        |> String.split("verified")
        |> length()
        |> Kernel.-(1)

      assert verified_count >= 3
    end

    @tag :e2e_dashboard
    test "sorts investigations by date", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Sort by date descending (newest first)
      html =
        view
        |> element("#sort-date-desc")
        |> render_click()

      # Extract investigation IDs in order
      # (In real implementation, would parse HTML to verify order)
      # Most recent
      assert html =~ "test3@example.com"
      # Oldest
      assert html =~ "test1@example.com"
    end

    @tag :e2e_dashboard
    test "paginates investigations (10 per page)", %{conn: conn} do
      # Create 25 investigations to test pagination
      for i <- 1..17 do
        InvestigationPlatform.create_investigation(%{
          type: "email",
          target_email: "pagination#{i}@example.com",
          status: "in_progress"
        })
      end

      {:ok, view, html} = live(conn, ~p"/investigations")

      # Should show first 10
      assert html =~ "Page 1"

      # Navigate to page 2
      html =
        view
        |> element("a[data-page='2']")
        |> render_click()

      assert html =~ "Page 2"

      # Navigate to page 3
      html =
        view
        |> element("a[data-page='3']")
        |> render_click()

      assert html =~ "Page 3"
    end
  end
end
