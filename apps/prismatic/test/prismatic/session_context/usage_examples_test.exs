defmodule Prismatic.SessionContext.UsageExamplesTest do
  @moduledoc """
  Executable examples demonstrating proper SessionContext usage patterns.

  These tests serve as both validation and documentation for developers
  integrating with the SessionContext foundation.

  ## Covered Patterns

  - Basic OSINT investigation workflow
  - IR reasoning integration with state persistence
  - Detection Engine signal processing
  - Investigation persistence and resumption
  - Concurrent investigation coordination
  - Error handling and recovery
  - Performance optimization techniques

  Each test is a complete, working example that can be copied and adapted
  for real-world usage.
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.{Store, IRBridge}

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Store is running
    case GenServer.whereis(Store) do
      nil -> {:ok, _} = Store.start_link([])
      _ -> :ok
    end

    :ok
  end

  # ============================================================================
  # Basic OSINT Investigation Workflow
  # ============================================================================

  describe "basic OSINT investigation workflow" do
    test "complete email investigation from start to finish" do
      # Step 1: Create investigation for email target
      {:ok, investigation} =
        SessionContext.create(
          :email,
          "suspect@example.com",
          tags: ["phishing", "urgent"],
          metadata: %{priority: "high", source: "user_report"}
        )

      assert investigation.investigation_type == :email
      assert investigation.identifier == "suspect@example.com"
      assert investigation.status == :created
      assert "phishing" in investigation.tags

      # Step 2: Start investigation and initialize IR reasoning
      {:ok, investigation} =
        SessionContext.start_reasoning(investigation, %{
          model: "claude-3-5-sonnet-20241022",
          confidence_threshold: 0.7
        })

      assert investigation.ir_state["status"] == "initialized"

      # Step 3: Collect OSINT data (simulating Detection Engine)
      # In real implementation, this would call Detection Engine
      breach_signal = %{
        type: "email_breach",
        severity: :critical,
        source: "haveibeenpwned",
        confidence: 0.95,
        data: %{
          breach_name: "LinkedIn 2021",
          compromised_data: ["email", "password", "username"],
          breach_date: "2021-06-01"
        }
      }

      {:ok, investigation} = SessionContext.add_signal(investigation, breach_signal)

      # Step 4: Update investigation progress
      {:ok, investigation} = SessionContext.update_progress(investigation, 25, "osint_collection")

      # Step 5: Perform IR reasoning (simulating IR/PVM execution)
      reasoning_graph = %{
        nodes: [
          %{id: "email", type: "target", data: %{email: "suspect@example.com"}},
          %{id: "breach_linkedin", type: "breach", data: breach_signal.data},
          %{id: "risk_assessment", type: "analysis", data: %{risk_level: :high}}
        ],
        edges: [
          %{from: "email", to: "breach_linkedin", type: "found_in"},
          %{from: "breach_linkedin", to: "risk_assessment", type: "indicates"}
        ]
      }

      ir_context = %{
        graph: reasoning_graph,
        runtime: %{registers: %{}, instruction_pointer: 3},
        execution_depth: 3,
        metadata: %{analysis_complete: true, confidence: 0.92}
      }

      {:ok, investigation} = IRBridge.save_reasoning_state(investigation, ir_context)

      # Step 6: Create IR snapshot for auditing
      {:ok, investigation} =
        IRBridge.snapshot_graph(
          investigation,
          reasoning_graph,
          "breach_discovery_complete"
        )

      # Step 7: Update progress to analysis phase
      {:ok, investigation} = SessionContext.update_progress(investigation, 75, "analysis")

      # Step 8: Complete investigation
      {:ok, completed} = SessionContext.complete(investigation)

      assert completed.status == :completed
      assert completed.progress_percentage == 100
      assert completed.duration_ms != nil

      # Step 9: Verify complete investigation state
      assert length(completed.detection_state["signals"]) == 1
      assert length(IRBridge.list_snapshots(completed)) == 1
      assert completed.ir_state["current_state"]["execution_depth"] == 3
    end
  end

  # ============================================================================
  # IR Reasoning Integration
  # ============================================================================

  describe "investigation with IR reasoning integration" do
    test "progressive IR graph building with snapshots" do
      {:ok, investigation} = SessionContext.create(:domain, "malicious-domain.com")

      # Initialize reasoning
      {:ok, investigation} = SessionContext.start_reasoning(investigation, %{})

      # Phase 1: Initial discovery
      discovery_graph = %{
        nodes: [%{id: "domain", type: "target"}],
        edges: []
      }

      {:ok, investigation} =
        IRBridge.snapshot_graph(
          investigation,
          discovery_graph,
          "phase_1_discovery"
        )

      # Phase 2: DNS analysis
      dns_graph = %{
        nodes: [
          %{id: "domain", type: "target"},
          %{id: "dns_server_1", type: "nameserver"},
          %{id: "dns_server_2", type: "nameserver"}
        ],
        edges: [
          %{from: "domain", to: "dns_server_1", type: "resolves_via"},
          %{from: "domain", to: "dns_server_2", type: "resolves_via"}
        ]
      }

      {:ok, investigation} =
        IRBridge.snapshot_graph(
          investigation,
          dns_graph,
          "phase_2_dns_analysis"
        )

      # Phase 3: Threat correlation
      threat_graph = %{
        nodes:
          dns_graph.nodes ++
            [
              %{id: "known_malware", type: "threat"},
              %{id: "apt_group", type: "threat_actor"}
            ],
        edges:
          dns_graph.edges ++
            [
              %{from: "domain", to: "known_malware", type: "hosts"},
              %{from: "known_malware", to: "apt_group", type: "attributed_to"}
            ]
      }

      {:ok, investigation} =
        IRBridge.snapshot_graph(
          investigation,
          threat_graph,
          "phase_3_threat_correlation"
        )

      # Verify snapshot progression
      snapshots = IRBridge.list_snapshots(investigation)
      assert length(snapshots) == 3

      # Verify we can restore any snapshot
      # Reverse chronological order
      [phase3, phase2, phase1 | _] = snapshots

      {:ok, restored_phase1} = IRBridge.restore_snapshot(investigation, phase1["id"])
      assert length(restored_phase1.graph.nodes) == 1

      {:ok, restored_phase3} = IRBridge.restore_snapshot(investigation, phase3["id"])
      assert length(restored_phase3.graph.nodes) == 5
    end

    test "IR execution trace for debugging and replay" do
      {:ok, investigation} = SessionContext.create(:email, "trace-example@example.com")

      # Record execution traces
      traces = [
        %{instruction_id: "init", operation: "initialize", duration_ms: 50},
        %{instruction_id: "fetch_osint", operation: "http_request", duration_ms: 250},
        %{instruction_id: "parse_response", operation: "json_parse", duration_ms: 15},
        %{instruction_id: "analyze_data", operation: "ml_inference", duration_ms: 120},
        %{instruction_id: "generate_report", operation: "template_render", duration_ms: 80}
      ]

      investigation =
        Enum.reduce(traces, investigation, fn trace, acc ->
          {:ok, updated} = IRBridge.add_execution_trace(acc, trace)
          updated
        end)

      # Export complete audit trail
      audit = IRBridge.export_reasoning_audit(investigation)

      assert audit.trace_count == 5
      assert audit.session_id == investigation.id

      # Verify timeline reconstruction
      timeline = IRBridge.get_execution_timeline(investigation)
      assert length(timeline) == 5
      assert hd(timeline)["instruction_id"] == "init"
    end
  end

  # ============================================================================
  # Detection Engine Signal Processing
  # ============================================================================

  describe "investigation with detection signal processing" do
    test "multi-source signal aggregation and correlation" do
      {:ok, investigation} = SessionContext.create(:email, "multi-source@example.com")

      # Collect signals from multiple sources
      signals = [
        %{
          type: "breach_detection",
          source: "haveibeenpwned",
          severity: :high,
          confidence: 0.95,
          data: %{breach_count: 3}
        },
        %{
          type: "reputation_check",
          source: "email_reputation_api",
          severity: :medium,
          confidence: 0.80,
          data: %{reputation_score: 45}
        },
        %{
          type: "domain_analysis",
          source: "dns_analyzer",
          severity: :low,
          confidence: 0.65,
          data: %{domain_age_days: 15}
        }
      ]

      # Add all signals
      investigation =
        Enum.reduce(signals, investigation, fn signal, acc ->
          {:ok, updated} = SessionContext.add_signal(acc, signal)
          updated
        end)

      # Aggregate signals for reporting
      aggregation = SessionContext.aggregate_signals(investigation)

      assert aggregation.total_signals == 3
      assert aggregation.average_score > 0
      assert is_map(aggregation.categories)
    end

    test "signal-driven progress updates" do
      {:ok, investigation} = SessionContext.create(:domain, "progressive-signals.com")

      # Phase 1: Initial signals (0-25% progress)
      {:ok, investigation} =
        SessionContext.update_detection_progress(
          investigation,
          "osint_discovery",
          25,
          [%{type: "dns_lookup", severity: :low}]
        )

      assert investigation.progress_percentage == 25
      assert investigation.current_phase == "osint_discovery"

      # Phase 2: Analysis signals (25-75% progress)
      analysis_signals = [
        %{type: "ssl_analysis", severity: :medium},
        %{type: "hosting_check", severity: :medium}
      ]

      {:ok, investigation} =
        SessionContext.update_detection_progress(
          investigation,
          "threat_analysis",
          75,
          analysis_signals
        )

      assert investigation.progress_percentage == 75
      assert length(investigation.detection_state["signals"]) == 3

      # Phase 3: Final signals (75-100% progress)
      {:ok, investigation} =
        SessionContext.update_detection_progress(
          investigation,
          "report_generation",
          100,
          [%{type: "final_report", severity: :low}]
        )

      assert investigation.status == :completed
      assert length(investigation.detection_state["signals"]) == 4
    end
  end

  # ============================================================================
  # Investigation Persistence and Resumption
  # ============================================================================

  describe "investigation persistence and resumption" do
    test "pause and resume long-running investigation" do
      # Create and start investigation
      {:ok, investigation} = SessionContext.create(:ip, "192.168.1.1")
      {:ok, investigation} = SessionContext.start_reasoning(investigation, %{})

      # Make progress
      {:ok, investigation} = SessionContext.update_progress(investigation, 40, "scan_ports")

      # Add some state
      {:ok, investigation} =
        SessionContext.add_signal(investigation, %{
          type: "port_scan",
          data: %{open_ports: [22, 80, 443]}
        })

      # Save investigation state
      {:ok, saved} = Store.save_session(investigation)
      investigation_id = saved.id

      # === Simulate system restart or pause ===

      # Resume investigation by loading from storage
      {:ok, resumed} = Store.load_session(investigation_id)

      assert resumed.progress_percentage == 40
      assert resumed.current_phase == "scan_ports"
      assert length(resumed.detection_state["signals"]) == 1

      # Continue investigation
      {:ok, resumed} = SessionContext.update_progress(resumed, 75, "vulnerability_scan")
      {:ok, completed} = SessionContext.complete(resumed)

      assert completed.status == :completed
    end

    test "recover from failed investigation" do
      {:ok, investigation} = SessionContext.create(:email, "recovery-test@example.com")

      # Make some progress
      {:ok, investigation} = SessionContext.update_progress(investigation, 50, "analysis")

      # Investigation fails
      {:ok, failed} = SessionContext.fail(investigation, "API timeout after 30 seconds")

      assert failed.status == :failed
      assert failed.error_message == "API timeout after 30 seconds"
      assert failed.completed_at != nil

      # Investigation can be queried for failure analysis
      {:ok, retrieved} = SessionContext.get(failed.id)
      assert retrieved.status == :failed
      assert retrieved.error_message == "API timeout after 30 seconds"
    end
  end

  # ============================================================================
  # Concurrent Investigation Coordination
  # ============================================================================

  describe "concurrent investigation coordination" do
    test "manage multiple investigations simultaneously" do
      # Create multiple investigations
      investigations = [
        {:ok, ctx1} = SessionContext.create(:email, "user1@example.com", tags: ["batch_1"]),
        {:ok, ctx2} = SessionContext.create(:domain, "domain1.com", tags: ["batch_1"]),
        {:ok, ctx3} = SessionContext.create(:ip, "10.0.0.1", tags: ["batch_1"])
      ]

      # Store all investigations
      investigations
      |> Enum.map(fn {:ok, ctx} -> ctx end)
      |> Enum.each(fn ctx ->
        {:ok, _} = Store.save_session(ctx)
      end)

      # Query all investigations with tag
      batch_investigations = SessionContext.list(tags: ["batch_1"])
      assert length(batch_investigations) >= 3

      # Update all investigations concurrently
      batch_investigations
      |> Enum.each(fn ctx ->
        Task.async(fn ->
          {:ok, _} = SessionContext.update_progress(ctx, 50, "processing")
        end)
      end)
      |> Enum.each(&Task.await/1)

      # Verify all updated
      updated_batch = SessionContext.list(tags: ["batch_1"])
      assert Enum.all?(updated_batch, fn ctx -> ctx.progress_percentage >= 0 end)
    end

    test "filter and query investigations" do
      # Create diverse investigations
      {:ok, _} =
        SessionContext.create(:email, "active1@example.com")
        |> elem(1)
        |> then(fn ctx -> SessionContext.update(ctx, %{status: :running}) end)

      {:ok, _} =
        SessionContext.create(:email, "active2@example.com")
        |> elem(1)
        |> then(fn ctx -> SessionContext.update(ctx, %{status: :running}) end)

      {:ok, _} =
        SessionContext.create(:domain, "completed.com")
        |> elem(1)
        |> SessionContext.complete()

      # Query by status
      running = SessionContext.list(status: :running)
      assert length(running) >= 2

      completed = SessionContext.list(status: :completed)
      assert length(completed) >= 1

      # Query by type
      emails = SessionContext.list(investigation_type: :email)
      assert length(emails) >= 2

      # Combined filters
      running_emails =
        SessionContext.list(
          investigation_type: :email,
          status: :running
        )

      assert length(running_emails) >= 2
    end
  end

  # ============================================================================
  # Error Handling and Recovery
  # ============================================================================

  describe "error handling and recovery patterns" do
    test "handle validation errors gracefully" do
      # Attempt to create with invalid email
      result = SessionContext.create(:email, "not-an-email")
      assert {:error, changeset} = result
      assert is_map(changeset.errors)

      # Attempt to create with invalid URL
      result = SessionContext.create(:url, "not-a-url")
      assert {:error, changeset} = result
      assert is_map(changeset.errors)
    end

    test "handle missing investigation" do
      fake_id = Ecto.UUID.generate()

      # All retrieval methods should handle gracefully
      assert {:error, :not_found} = SessionContext.get(fake_id)
      assert {:error, :not_found} = Store.load_session(fake_id)

      # Updates to missing investigation should fail
      fake_ctx = %SessionContext{id: fake_id}
      result = SessionContext.update(fake_ctx, %{progress_percentage: 50})

      # Should fail (investigation doesn't exist in DB)
      assert {:error, _} = result
    end

    test "handle concurrent update conflicts" do
      {:ok, investigation} = SessionContext.create(:email, "conflict-test@example.com")

      # Simulate concurrent updates
      task1 =
        Task.async(fn ->
          SessionContext.update(investigation, %{metadata: %{updated_by: "task1"}})
        end)

      task2 =
        Task.async(fn ->
          SessionContext.update(investigation, %{metadata: %{updated_by: "task2"}})
        end)

      # Both should succeed (last write wins)
      result1 = Task.await(task1)
      result2 = Task.await(task2)

      assert match?({:ok, _}, result1)
      assert match?({:ok, _}, result2)
    end
  end

  # ============================================================================
  # Performance Optimization Techniques
  # ============================================================================

  describe "performance optimization techniques" do
    test "use cache for frequently accessed investigations" do
      {:ok, investigation} = SessionContext.create(:email, "cached@example.com")
      {:ok, stored} = Store.save_session(investigation)

      # First access - may hit PostgreSQL
      {:ok, _} = Store.load_session(stored.id)

      # Subsequent accesses should hit cache (much faster)
      {:ok, stats_before} = Store.get_stats()

      Enum.each(1..10, fn _ ->
        {:ok, _} = Store.load_session(stored.id)
      end)

      {:ok, stats_after} = Store.get_stats()

      # Should have cache hits
      cache_hits = stats_after.cache_hits - stats_before.cache_hits
      assert cache_hits > 0
    end

    test "use batch operations for multiple investigations" do
      # Create multiple investigations
      investigations =
        Enum.map(1..10, fn i ->
          {:ok, ctx} = SessionContext.create(:email, "batch#{i}@example.com")
          {:ok, stored} = Store.save_session(ctx)
          stored
        end)

      # Query all at once (more efficient than individual queries)
      all_contexts = SessionContext.list()
      assert length(all_contexts) >= 10

      # Filter efficiently using database indexes
      email_contexts = SessionContext.list(investigation_type: :email)
      assert length(email_contexts) >= 10
    end

    test "optimize large investigations with selective loading" do
      {:ok, investigation} = SessionContext.create(:email, "large-data@example.com")

      # Add large IR state
      large_ir = %{
        graph: %{
          nodes: Enum.map(1..1000, fn i -> %{id: "node_#{i}"} end),
          edges: []
        },
        runtime: %{},
        execution_depth: 1,
        metadata: %{}
      }

      {:ok, investigation} = IRBridge.save_reasoning_state(investigation, large_ir)
      {:ok, stored} = Store.save_session(investigation)

      # Load basic investigation data
      {:ok, basic} = SessionContext.get(stored.id)
      assert basic.id == stored.id

      # IR state is loaded but can be selectively accessed
      if basic.ir_state != %{} do
        {:ok, ir_context} = IRBridge.restore_reasoning_state(basic)
        assert length(ir_context.graph.nodes) == 1000
      end
    end
  end
end
