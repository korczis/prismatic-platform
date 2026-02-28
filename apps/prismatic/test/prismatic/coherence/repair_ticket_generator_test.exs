defmodule Prismatic.Coherence.RepairTicketGeneratorTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Coherence.RepairTicketGenerator

  alias Prismatic.Blackboard.Frame
  alias Prismatic.Coherence.RepairTicketGenerator
  alias Prismatic.IR.Packet

  @moduletag :redis_required

  setup do
    # Clean up test queue before each test
    queue_name = "test:coherence:repair_tickets"
    Prismatic.Cache.Redis.command(["DEL", queue_name])

    {:ok, queue_name: queue_name}
  end

  describe "generate/2" do
    test "generates valid repair ticket from violation" do
      frame = Frame.new(:analysis, :features, %{status: "active"})

      violation = %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        severity: :high,
        description: "Test violation",
        affected_frames: [frame],
        metadata: %{test: true},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert Packet.valid?(ticket)
      assert ticket.source == :coherence_detector
      assert ticket.operation == :repair
      assert ticket.metadata.priority == :high
    end

    test "maps severity to priority correctly" do
      base_violation = %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Critical → Critical
      assert {:ok, ticket} =
               RepairTicketGenerator.generate(%{base_violation | severity: :critical})

      assert ticket.metadata.priority == :critical

      # High → High
      assert {:ok, ticket} = RepairTicketGenerator.generate(%{base_violation | severity: :high})
      assert ticket.metadata.priority == :high

      # Medium → Normal
      assert {:ok, ticket} = RepairTicketGenerator.generate(%{base_violation | severity: :medium})
      assert ticket.metadata.priority == :normal

      # Low → Low
      assert {:ok, ticket} = RepairTicketGenerator.generate(%{base_violation | severity: :low})
      assert ticket.metadata.priority == :low
    end

    test "includes repair strategy in payload" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        severity: :high,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert Map.has_key?(ticket.payload, :repair_strategy)
      assert ticket.payload.repair_strategy.strategy == :conflict_resolution
    end

    test "sets TTL from options" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :data_integrity,
        severity: :medium,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      custom_ttl = 5000

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation, ttl_ms: custom_ttl)
      assert ticket.metadata.ttl == custom_ttl
    end

    test "emits telemetry event" do
      :telemetry.attach(
        "ticket-gen-test",
        [:prismatic, :coherence, :ticket, :generated],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      violation = %{
        id: "v-123",
        type: :logic_violation,
        severity: :medium,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)

      assert_receive {:telemetry, [:prismatic, :coherence, :ticket, :generated], %{count: 1},
                      metadata}

      assert metadata.violation_id == "v-123"
      assert metadata.violation_type == :logic_violation

      :telemetry.detach("ticket-gen-test")
    end
  end

  describe "generate_batch/2" do
    test "generates multiple tickets from violations" do
      violations = [
        %{
          id: Ecto.UUID.generate(),
          type: :contradiction,
          severity: :high,
          description: "Test 1",
          affected_frames: [],
          metadata: %{},
          detected_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          id: Ecto.UUID.generate(),
          type: :temporal_inconsistency,
          severity: :medium,
          description: "Test 2",
          affected_frames: [],
          metadata: %{},
          detected_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, tickets} = RepairTicketGenerator.generate_batch(violations)
      assert length(tickets) == 2
      assert Enum.all?(tickets, &Packet.valid?/1)
    end

    test "returns empty list for empty violations" do
      assert {:ok, tickets} = RepairTicketGenerator.generate_batch([])
      assert tickets == []
    end

    test "fails if any generation fails" do
      invalid_violation = %{
        # Missing required fields
        type: :contradiction
      }

      assert {:error, {:batch_generation_failed, _reason}} =
               RepairTicketGenerator.generate_batch([invalid_violation])
    end
  end

  describe "enqueue/2" do
    test "enqueues ticket to Redis", %{queue_name: queue_name} do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        severity: :high,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert :ok = RepairTicketGenerator.enqueue(ticket, queue_name: queue_name)

      # Verify ticket is in queue
      assert {:ok, count} = Prismatic.Cache.Redis.command(["LLEN", queue_name])
      assert count == 1
    end

    test "emits telemetry event", %{queue_name: queue_name} do
      :telemetry.attach(
        "ticket-enqueue-test",
        [:prismatic, :coherence, :ticket, :enqueued],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      violation = %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        severity: :high,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert :ok = RepairTicketGenerator.enqueue(ticket, queue_name: queue_name)

      assert_receive {:telemetry, [:prismatic, :coherence, :ticket, :enqueued], %{count: 1},
                      metadata}

      assert metadata.queue_name == queue_name

      :telemetry.detach("ticket-enqueue-test")
    end
  end

  describe "enqueue_batch/2" do
    test "enqueues multiple tickets in pipeline", %{queue_name: queue_name} do
      violations =
        Enum.map(1..5, fn i ->
          %{
            id: Ecto.UUID.generate(),
            type: :contradiction,
            severity: :high,
            description: "Test #{i}",
            affected_frames: [],
            metadata: %{},
            detected_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end)

      assert {:ok, tickets} = RepairTicketGenerator.generate_batch(violations)
      assert :ok = RepairTicketGenerator.enqueue_batch(tickets, queue_name: queue_name)

      # Verify all tickets are in queue
      assert {:ok, count} = Prismatic.Cache.Redis.command(["LLEN", queue_name])
      assert count == 5
    end

    test "handles empty batch", %{queue_name: queue_name} do
      assert :ok = RepairTicketGenerator.enqueue_batch([], queue_name: queue_name)

      assert {:ok, count} = Prismatic.Cache.Redis.command(["LLEN", queue_name])
      assert count == 0
    end
  end

  describe "process_violations/2" do
    test "generates and enqueues tickets in one operation", %{queue_name: queue_name} do
      violations = [
        %{
          id: Ecto.UUID.generate(),
          type: :contradiction,
          severity: :high,
          description: "Test 1",
          affected_frames: [],
          metadata: %{},
          detected_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          id: Ecto.UUID.generate(),
          type: :missing_dependency,
          severity: :medium,
          description: "Test 2",
          affected_frames: [],
          metadata: %{},
          detected_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, count} =
               RepairTicketGenerator.process_violations(violations, queue_name: queue_name)

      assert count == 2

      # Verify tickets in queue
      assert {:ok, queue_length} = Prismatic.Cache.Redis.command(["LLEN", queue_name])
      assert queue_length == 2
    end

    test "returns zero for empty violations", %{queue_name: queue_name} do
      assert {:ok, count} = RepairTicketGenerator.process_violations([], queue_name: queue_name)
      assert count == 0
    end
  end

  describe "destination routing" do
    test "routes contradictions to contradiction_resolver" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        severity: :high,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert ticket.destination == :contradiction_resolver
    end

    test "routes missing dependencies to dependency_resolver" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :missing_dependency,
        severity: :high,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert ticket.destination == :dependency_resolver
    end

    test "routes temporal inconsistencies to temporal_updater" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :temporal_inconsistency,
        severity: :medium,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert ticket.destination == :temporal_updater
    end

    test "routes logic violations to logic_validator" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :logic_violation,
        severity: :high,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert ticket.destination == :logic_validator
    end

    test "routes data integrity issues to integrity_repair" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :data_integrity,
        severity: :critical,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      assert ticket.destination == :integrity_repair
    end
  end

  describe "repair strategies" do
    test "uses conflict resolution for contradictions" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        severity: :high,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      strategy = ticket.payload.repair_strategy
      assert strategy.strategy == :conflict_resolution
      assert strategy.method == :confidence_weighted_merge
      assert strategy.requires_human_review == true
    end

    test "uses dependency injection for missing dependencies" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :missing_dependency,
        severity: :medium,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      strategy = ticket.payload.repair_strategy
      assert strategy.strategy == :dependency_injection
      assert strategy.method == :fetch_or_create
      assert strategy.requires_human_review == false
    end

    test "requires human review for critical severity" do
      violation = %{
        id: Ecto.UUID.generate(),
        type: :data_integrity,
        severity: :critical,
        description: "Test",
        affected_frames: [],
        metadata: %{},
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, ticket} = RepairTicketGenerator.generate(violation)
      strategy = ticket.payload.repair_strategy
      assert strategy.requires_human_review == true
    end
  end
end
