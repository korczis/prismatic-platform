defmodule Prismatic.Coherence.OrchestratorTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Coherence.Orchestrator

  alias Prismatic.Blackboard.Frame
  alias Prismatic.Coherence.Orchestrator

  @moduletag :redis_required

  setup do
    # Clean up test queue before each test
    queue_name = "test:orchestrator:repair_tickets"
    Prismatic.Cache.Redis.command(["DEL", queue_name])

    {:ok, queue_name: queue_name}
  end

  describe "analyze_and_repair/2" do
    test "detects violations and generates tickets", %{queue_name: queue_name} do
      frame1 = Frame.new(:analysis, :features, %{status: "active"})
      frame2 = Frame.new(:analysis, :features, %{status: "inactive"})
      frames = [frame1, frame2]

      assert {:ok, result} = Orchestrator.analyze_and_repair(frames, queue_name: queue_name)
      assert result.success == true
      assert result.violations_detected > 0
      assert result.tickets_generated == result.violations_detected
      assert result.tickets_enqueued == result.tickets_generated
      assert is_integer(result.duration_ms)
    end

    test "returns empty result for coherent frames", %{queue_name: queue_name} do
      frames = [Frame.new(:user_input, :raw, %{query: "test"})]

      assert {:ok, result} = Orchestrator.analyze_and_repair(frames, queue_name: queue_name)
      assert result.success == true
      assert result.violations_detected == 0
      assert result.tickets_generated == 0
      assert result.tickets_enqueued == 0
    end

    test "emits telemetry events", %{queue_name: queue_name} do
      :telemetry.attach(
        "orchestrator-started",
        [:prismatic, :coherence, :orchestration, :started],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, :started, event_name, measurements, metadata})
        end,
        nil
      )

      :telemetry.attach(
        "orchestrator-completed",
        [:prismatic, :coherence, :orchestration, :completed],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, :completed, event_name, measurements, metadata})
        end,
        nil
      )

      frames = [Frame.new(:user_input, :raw, %{test: true})]
      assert {:ok, _result} = Orchestrator.analyze_and_repair(frames, queue_name: queue_name)

      assert_receive {:telemetry, :started, [:prismatic, :coherence, :orchestration, :started],
                      %{count: 1, frames_count: 1}, _}

      assert_receive {:telemetry, :completed,
                      [:prismatic, :coherence, :orchestration, :completed],
                      %{
                        count: 1,
                        violations_detected: _,
                        tickets_generated: _,
                        tickets_enqueued: _,
                        duration_ms: _
                      }, %{success: true}}

      :telemetry.detach("orchestrator-started")
      :telemetry.detach("orchestrator-completed")
    end

    test "passes options to detector", %{queue_name: queue_name} do
      frame1 = Frame.new(:analysis, :features, %{status: "active"})
      frame2 = Frame.new(:analysis, :features, %{status: "inactive"})
      frames = [frame1, frame2]

      assert {:ok, result} =
               Orchestrator.analyze_and_repair(frames,
                 queue_name: queue_name,
                 detector_opts: [algorithms: [:contradictions]]
               )

      assert result.violations_detected > 0
    end
  end

  describe "detect_violations/2" do
    test "returns violations without generating tickets" do
      frame1 = Frame.new(:analysis, :features, %{status: "active"})
      frame2 = Frame.new(:analysis, :features, %{status: "inactive"})
      frames = [frame1, frame2]

      assert {:ok, violations} = Orchestrator.detect_violations(frames)
      assert is_list(violations)
      assert length(violations) > 0
    end

    test "passes options to detector" do
      frame1 = Frame.new(:analysis, :features, %{status: "active"})
      frame2 = Frame.new(:analysis, :features, %{status: "inactive"})
      frames = [frame1, frame2]

      assert {:ok, violations} =
               Orchestrator.detect_violations(frames, algorithms: [:contradictions])

      assert Enum.all?(violations, &(&1.type == :contradiction))
    end
  end

  describe "generate_tickets/2" do
    test "generates and enqueues tickets from violations", %{queue_name: queue_name} do
      violations = [
        %{
          id: Ecto.UUID.generate(),
          type: :contradiction,
          severity: :high,
          description: "Test",
          affected_frames: [],
          metadata: %{},
          detected_at: DateTime.utc_now()
        }
      ]

      assert {:ok, count} = Orchestrator.generate_tickets(violations, queue_name: queue_name)
      assert count == 1

      # Verify ticket in queue
      assert {:ok, queue_length} = Prismatic.Cache.Redis.command(["LLEN", queue_name])
      assert queue_length == 1
    end
  end

  describe "queue operations" do
    setup %{queue_name: queue_name} do
      # Add test tickets to queue
      violations =
        Enum.map(1..3, fn i ->
          %{
            id: Ecto.UUID.generate(),
            type: :contradiction,
            severity: :high,
            description: "Test #{i}",
            affected_frames: [],
            metadata: %{},
            detected_at: DateTime.utc_now()
          }
        end)

      {:ok, _count} = Orchestrator.generate_tickets(violations, queue_name: queue_name)

      :ok
    end

    test "get_pending_tickets retrieves tickets", %{queue_name: queue_name} do
      assert {:ok, tickets} = Orchestrator.get_pending_tickets(queue_name: queue_name)
      assert is_list(tickets)
      assert length(tickets) == 3
    end

    test "get_pending_tickets respects limit", %{queue_name: queue_name} do
      assert {:ok, tickets} =
               Orchestrator.get_pending_tickets(queue_name: queue_name, limit: 2)

      assert length(tickets) == 2
    end

    test "pop_ticket removes and returns ticket", %{queue_name: queue_name} do
      # Get initial count
      assert {:ok, initial_count} = Orchestrator.queue_length(queue_name: queue_name)
      assert initial_count == 3

      # Pop one ticket
      assert {:ok, ticket} = Orchestrator.pop_ticket(queue_name: queue_name)
      assert is_map(ticket)

      # Verify count decreased
      assert {:ok, new_count} = Orchestrator.queue_length(queue_name: queue_name)
      assert new_count == 2
    end

    test "pop_ticket returns nil for empty queue" do
      empty_queue = "test:empty:queue"
      Prismatic.Cache.Redis.command(["DEL", empty_queue])

      assert {:ok, nil} = Orchestrator.pop_ticket(queue_name: empty_queue)
    end

    test "queue_length returns correct count", %{queue_name: queue_name} do
      assert {:ok, count} = Orchestrator.queue_length(queue_name: queue_name)
      assert count == 3
    end

    test "queue_length returns 0 for empty queue" do
      empty_queue = "test:empty:queue"
      Prismatic.Cache.Redis.command(["DEL", empty_queue])

      assert {:ok, count} = Orchestrator.queue_length(queue_name: empty_queue)
      assert count == 0
    end

    test "clear_queue removes all tickets", %{queue_name: queue_name} do
      assert :ok = Orchestrator.clear_queue(queue_name: queue_name)

      assert {:ok, count} = Orchestrator.queue_length(queue_name: queue_name)
      assert count == 0
    end

    test "queue_stats returns statistics", %{queue_name: queue_name} do
      assert {:ok, stats} = Orchestrator.queue_stats(queue_name: queue_name)

      assert stats.queue_name == queue_name
      assert stats.total_tickets == 3
      assert is_map(stats.priority_distribution)
      assert is_map(stats.severity_distribution)
      assert is_map(stats.type_distribution)
      assert %DateTime{} = stats.checked_at
    end

    test "queue_stats analyzes ticket distribution", %{queue_name: queue_name} do
      assert {:ok, stats} = Orchestrator.queue_stats(queue_name: queue_name)

      # All our test tickets are high severity contradictions
      assert Map.get(stats.severity_distribution, "high", 0) == 3
      assert Map.get(stats.type_distribution, "contradiction", 0) == 3
    end
  end

  describe "end-to-end workflow" do
    test "complete coherence detection pipeline", %{queue_name: queue_name} do
      # Step 1: Create frames with violations
      frame1 = Frame.new(:analysis, :features, %{temperature: 100, status: "hot"})
      frame2 = Frame.new(:analysis, :features, %{temperature: -50, status: "cold"})

      old_time = DateTime.add(DateTime.utc_now(), -7200, :second)

      frame3 =
        Frame.new(:analysis, :raw, %{data: "stale"})
        |> Map.put(:meta, %{
          created_at: old_time,
          version: 1,
          source: "test",
          provenance: %{}
        })

      frames = [frame1, frame2, frame3]

      # Step 2: Run orchestration
      assert {:ok, result} = Orchestrator.analyze_and_repair(frames, queue_name: queue_name)

      assert result.success == true
      assert result.violations_detected > 0
      assert result.tickets_generated == result.violations_detected
      assert result.tickets_enqueued == result.tickets_generated

      # Step 3: Verify queue state
      assert {:ok, queue_count} = Orchestrator.queue_length(queue_name: queue_name)
      assert queue_count == result.tickets_enqueued

      # Step 4: Retrieve and inspect tickets
      assert {:ok, tickets} = Orchestrator.get_pending_tickets(queue_name: queue_name)
      assert length(tickets) == result.tickets_enqueued

      # Step 5: Process tickets (pop)
      assert {:ok, first_ticket} = Orchestrator.pop_ticket(queue_name: queue_name)
      assert is_map(first_ticket)
      assert first_ticket["operation"] == "repair"

      # Step 6: Verify queue decreased
      assert {:ok, new_count} = Orchestrator.queue_length(queue_name: queue_name)
      assert new_count == queue_count - 1

      # Step 7: Get stats
      assert {:ok, stats} = Orchestrator.queue_stats(queue_name: queue_name)
      assert stats.total_tickets == new_count
    end
  end
end
