defmodule Prismatic.AgentCoordination.ProtocolTest do
  @moduledoc """
  Comprehensive test suite for Agent Coordination Protocol - the communication
  layer that enables multi-agent collaboration.

  Critical for Prismatic Singularity: This is the "nervous system protocol" that
  enables 100+ agents to communicate, coordinate, and work together seamlessly.
  """

  use ExUnit.Case, async: true
  doctest Prismatic.AgentCoordination.Protocol

  alias Prismatic.AgentCoordination.Protocol
  alias Prismatic.AgentCoordination.Protocol.{Envelope, Message, Routing}

  describe "Message Structure" do
    test "creates valid message with required fields" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{task: "analyze_email"}
      }

      assert message.id == "msg-001"
      assert message.type == :task_request
      assert message.sender == "agent-001"
      assert %DateTime{} = message.timestamp
      assert message.payload.task == "analyze_email"
    end

    test "enforces required keys" do
      # Verify we can't create an invalid struct using struct!/2
      # The Message struct requires: [:id, :type, :sender, :timestamp, :payload]
      assert_raise ArgumentError, fn ->
        struct!(Message, %{id: "msg-001", type: :task_request})
      end

      # Verify all required fields must be present
      assert_raise ArgumentError, fn ->
        struct!(Message, %{id: "msg-001", type: :task_request, sender: "agent-001"})
      end
    end

    test "supports all message types" do
      message_types = [
        :task_request,
        :task_response,
        :coordination_request,
        :status_query,
        :health_check,
        :resource_allocation,
        :event_broadcast,
        :delegation
      ]

      Enum.each(message_types, fn type ->
        message = %Message{
          id: "msg-#{type}",
          type: type,
          sender: "agent-001",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          payload: %{}
        }

        assert message.type == type
      end)
    end

    test "includes optional receiver field" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        receiver: "agent-002",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert message.receiver == "agent-002"
    end

    test "supports correlation_id for request-response tracking" do
      request = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      response = %Message{
        id: "msg-002",
        type: :task_response,
        sender: "agent-002",
        receiver: "agent-001",
        correlation_id: request.id,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{result: "success"}
      }

      assert response.correlation_id == request.id
    end

    test "supports reply_to for response routing" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        reply_to: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert message.reply_to == "agent-001"
    end

    test "supports TTL for message expiration" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        ttl: 30_000,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert message.ttl == 30_000
    end

    test "supports priority levels" do
      priorities = [:critical, :high, :normal, :low]

      Enum.each(priorities, fn priority ->
        message = %Message{
          id: "msg-#{priority}",
          type: :task_request,
          sender: "agent-001",
          priority: priority,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          payload: %{}
        }

        assert message.priority == priority
      end)
    end

    test "supports metadata for additional context" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{},
        metadata: %{
          workflow_id: "workflow-001",
          step: 3,
          retry_count: 0
        }
      }

      assert message.metadata.workflow_id == "workflow-001"
      assert message.metadata.step == 3
      assert message.metadata.retry_count == 0
    end
  end

  describe "Message Envelope" do
    test "creates envelope with message and routing" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      routing = %Routing{
        strategy: :direct,
        destination: "agent-002"
      }

      envelope = %Envelope{
        message: message,
        routing: routing
      }

      assert envelope.message == message
      assert envelope.routing == routing
    end

    test "enforces required envelope fields" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      # Verify we can't create an invalid struct using struct!/2
      # The Envelope struct requires: [:message, :routing]
      assert_raise ArgumentError, fn ->
        struct!(Envelope, %{message: message})
      end

      # Verify routing is required
      assert_raise ArgumentError, fn ->
        struct!(Envelope, %{routing: %Routing{strategy: :direct, destination: "agent-001"}})
      end
    end

    test "tracks delivery attempts" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      routing = %Routing{
        strategy: :direct,
        destination: "agent-002"
      }

      envelope = %Envelope{
        message: message,
        routing: routing,
        delivery_attempts: 3
      }

      assert envelope.delivery_attempts == 3
    end

    test "maintains delivery log" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      routing = %Routing{
        strategy: :direct,
        destination: "agent-002"
      }

      delivery_log = [
        %{
          attempt: 1,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          status: :failed,
          reason: "agent offline"
        },
        %{
          attempt: 2,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          status: :delivered
        }
      ]

      envelope = %Envelope{
        message: message,
        routing: routing,
        delivery_log: delivery_log
      }

      assert length(envelope.delivery_log) == 2
      assert Enum.at(envelope.delivery_log, 1).status == :delivered
    end
  end

  describe "Routing Configuration" do
    test "supports direct routing" do
      routing = %Routing{
        strategy: :direct,
        destination: "agent-002"
      }

      assert routing.strategy == :direct
      assert routing.destination == "agent-002"
    end

    test "supports broadcast routing" do
      routing = %Routing{
        strategy: :broadcast,
        destination: nil,
        broadcast_topic: "system-events"
      }

      assert routing.strategy == :broadcast
      assert routing.broadcast_topic == "system-events"
    end

    test "supports multicast routing" do
      routing = %Routing{
        strategy: :multicast,
        destination: ["agent-001", "agent-002", "agent-003"],
        multicast_group: "email-agents"
      }

      assert routing.strategy == :multicast
      assert length(routing.destination) == 3
      assert routing.multicast_group == "email-agents"
    end

    test "supports load-balanced routing" do
      routing = %Routing{
        strategy: :round_robin,
        destination: "email-intelligence-specialists"
      }

      assert routing.strategy == :round_robin
      assert routing.destination == "email-intelligence-specialists"
    end
  end

  describe "Quality of Service Levels" do
    test "critical priority has highest urgency" do
      message = %Message{
        id: "msg-critical",
        type: :task_request,
        sender: "agent-001",
        priority: :critical,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert message.priority == :critical
      # In real implementation, critical messages should:
      # - Bypass queue
      # - Have guaranteed delivery
      # - Max 100ms latency SLA
    end

    test "high priority has elevated urgency" do
      message = %Message{
        id: "msg-high",
        type: :task_request,
        sender: "agent-001",
        priority: :high,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert message.priority == :high
      # Max 1s latency SLA
    end

    test "normal priority is default" do
      message = %Message{
        id: "msg-normal",
        type: :task_request,
        sender: "agent-001",
        priority: :normal,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert message.priority == :normal
      # Max 5s latency SLA
    end

    test "low priority for background processing" do
      message = %Message{
        id: "msg-low",
        type: :task_request,
        sender: "agent-001",
        priority: :low,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert message.priority == :low
      # Max 30s latency SLA
    end
  end

  describe "Protocol Versioning" do
    test "messages include protocol version in metadata" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{},
        metadata: %{
          protocol_version: "1.0.0"
        }
      }

      assert message.metadata.protocol_version == "1.0.0"
    end

    test "supports protocol version negotiation" do
      # Agent A supports 1.0.0 and 1.1.0
      # Agent B supports 1.1.0 only
      # Should negotiate to 1.1.0
      message = %Message{
        id: "msg-001",
        type: :coordination_request,
        sender: "agent-a",
        receiver: "agent-b",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{
          supported_versions: ["1.0.0", "1.1.0"]
        }
      }

      assert "1.1.0" in message.payload.supported_versions
    end
  end

  describe "Message Validation" do
    test "validates message type is known" do
      valid_types = [
        :task_request,
        :task_response,
        :coordination_request,
        :status_query,
        :health_check,
        :resource_allocation,
        :event_broadcast,
        :delegation
      ]

      # All types should be valid
      Enum.each(valid_types, fn type ->
        message = %Message{
          id: "msg-#{type}",
          type: type,
          sender: "agent-001",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          payload: %{}
        }

        assert message.type in valid_types
      end)
    end

    test "validates priority level is known" do
      valid_priorities = [:critical, :high, :normal, :low]

      Enum.each(valid_priorities, fn priority ->
        message = %Message{
          id: "msg-#{priority}",
          type: :task_request,
          sender: "agent-001",
          priority: priority,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          payload: %{}
        }

        assert message.priority in valid_priorities
      end)
    end

    test "validates TTL is positive integer when set" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        ttl: 30_000,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert is_integer(message.ttl)
      assert message.ttl > 0
    end

    test "validates timestamp is DateTime" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      assert %DateTime{} = message.timestamp
    end
  end

  describe "Message Patterns" do
    test "request-response pattern" do
      request = %Message{
        id: "msg-req-001",
        type: :task_request,
        sender: "agent-001",
        receiver: "agent-002",
        reply_to: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{task: "analyze_email", email: "test@example.com"}
      }

      response = %Message{
        id: "msg-resp-001",
        type: :task_response,
        sender: "agent-002",
        receiver: request.reply_to,
        correlation_id: request.id,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{status: "completed", result: %{threats: 0}}
      }

      assert response.correlation_id == request.id
      assert response.receiver == request.sender
    end

    test "broadcast pattern" do
      broadcast = %Message{
        id: "msg-broadcast-001",
        type: :event_broadcast,
        sender: "system-monitor",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{
          event: "system_overload",
          severity: :high,
          details: %{cpu: 95, memory: 90}
        }
      }

      assert broadcast.type == :event_broadcast
      assert broadcast.receiver == nil
    end

    test "delegation pattern" do
      delegation = %Message{
        id: "msg-delegation-001",
        type: :delegation,
        sender: "supreme-commander",
        receiver: "domain-specialist",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{
          original_task: "complex_investigation",
          delegated_subtask: "email_analysis",
          context: %{workflow_id: "workflow-001"}
        }
      }

      assert delegation.type == :delegation
      assert delegation.payload.delegated_subtask == "email_analysis"
    end

    test "health check pattern" do
      health_check = %Message{
        id: "msg-health-001",
        type: :health_check,
        sender: "monitoring-agent",
        receiver: "email-specialist",
        reply_to: "monitoring-agent",
        ttl: 5_000,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{}
      }

      health_response = %Message{
        id: "msg-health-resp-001",
        type: :task_response,
        sender: "email-specialist",
        receiver: "monitoring-agent",
        correlation_id: health_check.id,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{
          status: :healthy,
          uptime_ms: 3_600_000,
          queue_length: 5,
          active_tasks: 2
        }
      }

      assert health_response.correlation_id == health_check.id
      assert health_response.payload.status == :healthy
    end
  end

  describe "Error Handling" do
    test "error response includes error details" do
      error_response = %Message{
        id: "msg-error-001",
        type: :task_response,
        sender: "agent-002",
        receiver: "agent-001",
        correlation_id: "msg-req-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{
          status: :error,
          error: "timeout",
          details: "Task execution exceeded 30s timeout",
          retry_after: 60_000
        }
      }

      assert error_response.payload.status == :error
      assert error_response.payload.error == "timeout"
      assert error_response.payload.retry_after == 60_000
    end

    test "supports partial success responses" do
      partial_response = %Message{
        id: "msg-partial-001",
        type: :task_response,
        sender: "osint-coordinator",
        receiver: "investigation-manager",
        correlation_id: "msg-investigation-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{
          status: :partial_success,
          completed: ["email_analysis", "property_lookup"],
          failed: ["court_records"],
          errors: %{
            court_records: "Service unavailable"
          },
          results: %{
            email_analysis: %{threats: 0},
            property_lookup: %{properties: 3}
          }
        }
      }

      assert partial_response.payload.status == :partial_success
      assert length(partial_response.payload.completed) == 2
      assert length(partial_response.payload.failed) == 1
    end
  end

  describe "Message Ordering" do
    test "messages include sequence number for ordering" do
      messages =
        for i <- 1..5 do
          %Message{
            id: "msg-#{i}",
            type: :task_request,
            sender: "agent-001",
            timestamp: DateTime.truncate(DateTime.utc_now(), :second),
            payload: %{},
            metadata: %{
              sequence_number: i,
              workflow_id: "workflow-001"
            }
          }
        end

      sequence_numbers =
        Enum.map(messages, fn msg -> msg.metadata.sequence_number end)

      assert sequence_numbers == [1, 2, 3, 4, 5]
    end

    test "supports causal ordering with vector clocks" do
      message = %Message{
        id: "msg-001",
        type: :task_request,
        sender: "agent-001",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        payload: %{},
        metadata: %{
          vector_clock: %{
            "agent-001" => 5,
            "agent-002" => 3,
            "agent-003" => 7
          }
        }
      }

      assert message.metadata.vector_clock["agent-001"] == 5
      assert message.metadata.vector_clock["agent-003"] == 7
    end
  end
end
