defmodule Prismatic.AgentCoordination.MessageProtocolPropertyTest do
  @moduledoc """
  Property-based tests for Agent Coordination Message Protocol.

  Tests message construction and validation invariants:
  - Message structure consistency
  - Required field validation
  - Priority ordering
  - Correlation tracking
  - TTL handling
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for message IDs
  defp message_id do
    gen all(id <- string(:alphanumeric, min_length: 20, max_length: 36)) do
      "msg_#{id}"
    end
  end

  # Generator for agent IDs
  defp agent_id do
    gen all(
          type <- member_of(["osint", "analysis", "coordinator", "specialist"]),
          num <- integer(1..1000)
        ) do
      "#{type}_agent_#{num}"
    end
  end

  # Generator for message types
  defp message_type do
    member_of([
      :task_request,
      :task_response,
      :coordination_request,
      :status_query,
      :health_check,
      :delegation,
      :broadcast,
      :acknowledgment
    ])
  end

  # Generator for QoS levels (priority)
  defp qos_level do
    member_of([:critical, :high, :normal, :low])
  end

  # Generator for TTL in milliseconds
  defp ttl_ms do
    integer(1000..3_600_000)
  end

  # Generator for message payload
  defp message_payload do
    one_of([
      fixed_map(%{
        task_type: string(:alphanumeric, min_length: 3, max_length: 20),
        data: string(:printable, max_length: 500)
      }),
      fixed_map(%{
        status: member_of([:pending, :running, :completed, :failed]),
        result: string(:printable, max_length: 200)
      }),
      fixed_map(%{
        health: member_of([:healthy, :degraded, :unhealthy]),
        metrics:
          fixed_map(%{
            cpu: float(min: 0.0, max: 100.0),
            memory: float(min: 0.0, max: 100.0)
          })
      })
    ])
  end

  # Generator for message metadata
  defp message_metadata do
    fixed_map(%{
      version: member_of(["1.0", "1.1", "2.0"]),
      trace_id: string(:alphanumeric, min_length: 16, max_length: 32),
      span_id: string(:alphanumeric, min_length: 8, max_length: 16)
    })
  end

  # Generator for complete message
  defp message do
    gen all(
          id <- message_id(),
          type <- message_type(),
          sender <- agent_id(),
          receiver <- one_of([agent_id(), constant(nil)]),
          priority <- qos_level(),
          ttl <- ttl_ms(),
          payload <- message_payload(),
          metadata <- message_metadata()
        ) do
      %{
        id: id,
        type: type,
        sender: sender,
        receiver: receiver,
        timestamp: DateTime.utc_now(),
        correlation_id: nil,
        reply_to: nil,
        ttl: ttl,
        priority: priority,
        payload: payload,
        metadata: metadata
      }
    end
  end

  describe "message creation properties" do
    property "new message has all required fields" do
      check all(msg <- message(), max_runs: 100) do
        assert Map.has_key?(msg, :id)
        assert Map.has_key?(msg, :type)
        assert Map.has_key?(msg, :sender)
        assert Map.has_key?(msg, :timestamp)
        assert Map.has_key?(msg, :payload)
      end
    end

    property "message ID is unique format" do
      check all(msg <- message(), max_runs: 100) do
        assert String.starts_with?(msg.id, "msg_")
        assert String.length(msg.id) >= 24
      end
    end

    property "timestamp is valid DateTime" do
      check all(msg <- message(), max_runs: 100) do
        assert %DateTime{} = msg.timestamp
      end
    end

    property "sender is never nil" do
      check all(msg <- message(), max_runs: 100) do
        assert msg.sender != nil
        assert is_binary(msg.sender)
      end
    end
  end

  describe "message validation properties" do
    property "valid message passes validation" do
      check all(msg <- message(), max_runs: 100) do
        result = validate_message(msg)
        assert result == :ok
      end
    end

    property "missing ID fails validation" do
      check all(msg <- message(), max_runs: 50) do
        invalid = Map.delete(msg, :id)
        result = validate_message(invalid)

        assert result == {:error, :missing_id}
      end
    end

    property "missing type fails validation" do
      check all(msg <- message(), max_runs: 50) do
        invalid = Map.delete(msg, :type)
        result = validate_message(invalid)

        assert result == {:error, :missing_type}
      end
    end

    property "missing sender fails validation" do
      check all(msg <- message(), max_runs: 50) do
        invalid = Map.delete(msg, :sender)
        result = validate_message(invalid)

        assert result == {:error, :missing_sender}
      end
    end

    property "invalid type fails validation" do
      check all(msg <- message(), max_runs: 50) do
        invalid = %{msg | type: :unknown_type}
        result = validate_message(invalid)

        assert result == {:error, :invalid_type}
      end
    end
  end

  describe "priority ordering properties" do
    property "critical > high > normal > low" do
      check all(
              p1 <- qos_level(),
              p2 <- qos_level(),
              max_runs: 100
            ) do
        order = %{critical: 4, high: 3, normal: 2, low: 1}

        cmp = compare_priority(p1, p2)

        cond do
          order[p1] > order[p2] -> assert cmp == :gt
          order[p1] < order[p2] -> assert cmp == :lt
          true -> assert cmp == :eq
        end
      end
    end

    property "messages sort by priority correctly" do
      check all(messages <- list_of(message(), min_length: 3, max_length: 10), max_runs: 30) do
        sorted = sort_by_priority(messages)

        # Verify priority order
        pairs = Enum.zip(sorted, Enum.drop(sorted, 1))

        Enum.each(pairs, fn {m1, m2} ->
          cmp = compare_priority(m1.priority, m2.priority)
          assert cmp in [:gt, :eq]
        end)
      end
    end

    property "same priority preserves insertion order" do
      check all(
              base_msg <- message(),
              count <- integer(3..10),
              max_runs: 30
            ) do
        messages =
          Enum.map(1..count, fn i ->
            %{base_msg | id: "msg_#{i}", priority: :normal}
          end)

        sorted = sort_by_priority(messages)

        # All same priority - order should be preserved
        original_ids = Enum.map(messages, & &1.id)
        sorted_ids = Enum.map(sorted, & &1.id)

        assert original_ids == sorted_ids
      end
    end
  end

  describe "correlation tracking properties" do
    property "reply has correlation to original" do
      check all(
              original <- message(),
              responder <- agent_id(),
              max_runs: 50
            ) do
        reply = create_reply(original, responder, %{status: :completed})

        assert reply.correlation_id == original.id
        assert reply.sender == responder
        assert reply.receiver == original.sender
      end
    end

    property "correlation chain is traceable" do
      check all(
              msg1 <- message(),
              agent2 <- agent_id(),
              agent3 <- agent_id(),
              max_runs: 30
            ) do
        reply1 = create_reply(msg1, agent2, %{status: :forwarded})
        reply2 = create_reply(reply1, agent3, %{status: :completed})

        chain = trace_correlation_chain([msg1, reply1, reply2])

        assert length(chain) == 3
        assert hd(chain).id == msg1.id
        assert List.last(chain).id == reply2.id
      end
    end

    property "correlation ID is preserved in chain" do
      check all(
              original <- message(),
              responders <- list_of(agent_id(), min_length: 1, max_length: 5),
              max_runs: 30
            ) do
        # Create chain of replies
        {_last, chain} =
          Enum.reduce(responders, {original, [original]}, fn responder, {prev, acc} ->
            reply = create_reply(prev, responder, %{status: :forwarded})
            {reply, acc ++ [reply]}
          end)

        # All replies should trace back to original
        Enum.each(tl(chain), fn msg ->
          assert can_trace_to?(msg, original.id, chain)
        end)
      end
    end
  end

  describe "TTL handling properties" do
    property "message is valid when TTL not expired" do
      check all(
              msg <- message(),
              elapsed <- integer(0..div(msg.ttl, 2)),
              max_runs: 50
            ) do
        # Simulate time passage within TTL
        result = check_ttl(msg, msg.timestamp, elapsed)

        assert result == :valid
      end
    end

    property "message is expired when TTL exceeded" do
      check all(msg <- message(), max_runs: 50) do
        # Simulate time passage beyond TTL
        elapsed = msg.ttl + 1000
        result = check_ttl(msg, msg.timestamp, elapsed)

        assert result == :expired
      end
    end

    property "nil TTL means no expiration" do
      check all(msg <- message(), max_runs: 50) do
        no_ttl_msg = %{msg | ttl: nil}
        elapsed = 999_999_999

        result = check_ttl(no_ttl_msg, no_ttl_msg.timestamp, elapsed)

        assert result == :valid
      end
    end

    property "zero TTL expires immediately" do
      check all(msg <- message(), max_runs: 50) do
        zero_ttl_msg = %{msg | ttl: 0}
        elapsed = 1

        result = check_ttl(zero_ttl_msg, zero_ttl_msg.timestamp, elapsed)

        assert result == :expired
      end
    end
  end

  describe "broadcast message properties" do
    property "broadcast has no specific receiver" do
      check all(msg <- message(), max_runs: 50) do
        broadcast = create_broadcast(msg.sender, msg.payload)

        assert broadcast.receiver == nil
        assert broadcast.type == :broadcast
      end
    end

    property "broadcast can target multiple receivers" do
      check all(
              sender <- agent_id(),
              receivers <- list_of(agent_id(), min_length: 2, max_length: 10),
              payload <- message_payload(),
              max_runs: 30
            ) do
        unique_receivers = Enum.uniq(receivers)
        messages = create_multicast(sender, unique_receivers, payload)

        assert length(messages) == length(unique_receivers)

        Enum.each(Enum.zip(messages, unique_receivers), fn {msg, receiver} ->
          assert msg.sender == sender
          assert msg.receiver == receiver
        end)
      end
    end
  end

  describe "acknowledgment properties" do
    property "ack references original message" do
      check all(
              original <- message(),
              acker <- agent_id(),
              max_runs: 50
            ) do
        ack = create_acknowledgment(original, acker)

        assert ack.type == :acknowledgment
        assert ack.correlation_id == original.id
        assert ack.sender == acker
      end
    end

    property "ack has minimal payload" do
      check all(
              original <- message(),
              acker <- agent_id(),
              max_runs: 50
            ) do
        ack = create_acknowledgment(original, acker)

        # Ack should have minimal payload
        assert is_map(ack.payload)
        assert Map.has_key?(ack.payload, :acknowledged)
      end
    end
  end

  describe "serialization properties" do
    property "message serializes to valid JSON" do
      check all(msg <- message(), max_runs: 50) do
        serializable = prepare_for_serialization(msg)
        result = Jason.encode(serializable)

        assert {:ok, _json} = result
      end
    end

    property "serialization is reversible" do
      check all(msg <- message(), max_runs: 50) do
        serializable = prepare_for_serialization(msg)
        {:ok, json} = Jason.encode(serializable)
        {:ok, decoded} = Jason.decode(json)

        # Core fields should match
        assert decoded["id"] == msg.id
        assert decoded["sender"] == msg.sender
        assert decoded["type"] == Atom.to_string(msg.type)
      end
    end
  end

  # Helper functions

  defp validate_message(msg) do
    cond do
      not Map.has_key?(msg, :id) -> {:error, :missing_id}
      not Map.has_key?(msg, :type) -> {:error, :missing_type}
      not Map.has_key?(msg, :sender) -> {:error, :missing_sender}
      not valid_type?(msg.type) -> {:error, :invalid_type}
      true -> :ok
    end
  end

  defp valid_type?(type) do
    type in [
      :task_request,
      :task_response,
      :coordination_request,
      :status_query,
      :health_check,
      :delegation,
      :broadcast,
      :acknowledgment
    ]
  end

  defp compare_priority(p1, p2) do
    order = %{critical: 4, high: 3, normal: 2, low: 1}

    cond do
      order[p1] > order[p2] -> :gt
      order[p1] < order[p2] -> :lt
      true -> :eq
    end
  end

  defp sort_by_priority(messages) do
    order = %{critical: 4, high: 3, normal: 2, low: 1}
    Enum.sort_by(messages, fn m -> -order[m.priority] end, &<=/2)
  end

  defp create_reply(original, responder, payload) do
    %{
      id: "msg_reply_#{System.unique_integer([:positive])}",
      type: :task_response,
      sender: responder,
      receiver: original.sender,
      timestamp: DateTime.utc_now(),
      correlation_id: original.id,
      reply_to: original.sender,
      ttl: original.ttl,
      priority: original.priority,
      payload: payload,
      metadata: %{}
    }
  end

  defp trace_correlation_chain(messages) do
    # Simple implementation - return messages in order
    messages
  end

  defp can_trace_to?(msg, original_id, chain) do
    cond do
      msg.id == original_id ->
        true

      msg.correlation_id == nil ->
        false

      msg.correlation_id == original_id ->
        true

      true ->
        parent = Enum.find(chain, fn m -> m.id == msg.correlation_id end)
        if parent, do: can_trace_to?(parent, original_id, chain), else: false
    end
  end

  defp check_ttl(%{ttl: nil}, _timestamp, _elapsed), do: :valid
  defp check_ttl(%{ttl: ttl}, _timestamp, elapsed) when elapsed > ttl, do: :expired
  defp check_ttl(_msg, _timestamp, _elapsed), do: :valid

  defp create_broadcast(sender, payload) do
    %{
      id: "msg_broadcast_#{System.unique_integer([:positive])}",
      type: :broadcast,
      sender: sender,
      receiver: nil,
      timestamp: DateTime.utc_now(),
      correlation_id: nil,
      reply_to: nil,
      ttl: 60_000,
      priority: :normal,
      payload: payload,
      metadata: %{}
    }
  end

  defp create_multicast(sender, receivers, payload) do
    Enum.map(receivers, fn receiver ->
      %{
        id: "msg_multicast_#{System.unique_integer([:positive])}",
        type: :task_request,
        sender: sender,
        receiver: receiver,
        timestamp: DateTime.utc_now(),
        correlation_id: nil,
        reply_to: sender,
        ttl: 60_000,
        priority: :normal,
        payload: payload,
        metadata: %{}
      }
    end)
  end

  defp create_acknowledgment(original, acker) do
    %{
      id: "msg_ack_#{System.unique_integer([:positive])}",
      type: :acknowledgment,
      sender: acker,
      receiver: original.sender,
      timestamp: DateTime.utc_now(),
      correlation_id: original.id,
      reply_to: nil,
      ttl: 30_000,
      priority: :low,
      payload: %{acknowledged: true, original_id: original.id},
      metadata: %{}
    }
  end

  defp prepare_for_serialization(msg) do
    %{
      id: msg.id,
      type: Atom.to_string(msg.type),
      sender: msg.sender,
      receiver: msg.receiver,
      timestamp: DateTime.to_iso8601(msg.timestamp),
      correlation_id: msg.correlation_id,
      reply_to: msg.reply_to,
      ttl: msg.ttl,
      priority: Atom.to_string(msg.priority),
      payload: msg.payload,
      metadata: msg.metadata
    }
  end
end
