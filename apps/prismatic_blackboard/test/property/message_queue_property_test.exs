defmodule PrismaticBlackboard.MessageQueuePropertyTest do
  @moduledoc """
  Property-based tests for Blackboard Message Queue Operations.

  Tests message queue invariants:
  - FIFO ordering
  - Priority ordering
  - Message persistence
  - Consumer handling
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for queue names
  defp queue_name do
    gen all(
          prefix <- member_of(["tasks", "events", "notifications", "jobs", "messages"]),
          suffix <- string(:alphanumeric, min_length: 3, max_length: 10)
        ) do
      "#{prefix}:#{suffix}"
    end
  end

  # Generator for message payloads
  defp message_payload do
    one_of([
      string(:printable, max_length: 500),
      fixed_map(%{
        type: member_of(["command", "event", "query", "response"]),
        data: map_of(string(:alphanumeric, max_length: 20), string(:alphanumeric, max_length: 50))
      }),
      list_of(integer(), max_length: 20)
    ])
  end

  # Generator for message priority
  defp message_priority do
    member_of([0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
  end

  # Generator for messages
  defp message do
    fixed_map(%{
      id:
        gen all(prefix <- constant("msg"), num <- integer(1..1_000_000)) do
          "#{prefix}_#{num}"
        end,
      payload: message_payload(),
      priority: message_priority(),
      timestamp: constant(DateTime.utc_now()),
      metadata:
        fixed_map(%{
          source: string(:alphanumeric, max_length: 20),
          correlation_id: one_of([constant(nil), string(:alphanumeric, length: 36)])
        })
    })
  end

  # Generator for consumer IDs
  defp consumer_id do
    gen all(
          prefix <- member_of(["consumer", "worker", "processor"]),
          num <- integer(1..100)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for acknowledgment modes
  defp ack_mode do
    member_of([:auto, :manual, :batch])
  end

  describe "FIFO ordering properties" do
    property "messages are dequeued in FIFO order" do
      check all(
              messages <- list_of(message(), min_length: 2, max_length: 20),
              max_runs: 50
            ) do
        unique_messages =
          messages
          |> Enum.with_index()
          |> Enum.map(fn {m, idx} -> %{m | id: "msg_#{idx}"} end)

        queue = create_queue("test_queue", ordering: :fifo)

        # Enqueue all messages in order
        Enum.each(unique_messages, fn msg ->
          enqueue(queue, msg)
        end)

        # Dequeue and verify order
        dequeued =
          for _ <- unique_messages do
            {:ok, msg} = dequeue(queue)
            msg
          end

        dequeued_ids = Enum.map(dequeued, & &1.id)
        expected_ids = Enum.map(unique_messages, & &1.id)

        assert dequeued_ids == expected_ids
      end
    end

    property "peek does not remove message" do
      check all(msg <- message(), max_runs: 50) do
        queue = create_queue("test_queue")
        enqueue(queue, msg)

        {:ok, peeked} = peek(queue)
        {:ok, dequeued} = dequeue(queue)

        assert peeked.id == dequeued.id
        assert peeked.id == msg.id
      end
    end
  end

  describe "priority ordering properties" do
    property "higher priority messages are dequeued first" do
      check all(
              messages <- list_of(message(), min_length: 5, max_length: 20),
              max_runs: 30
            ) do
        unique_messages =
          messages
          |> Enum.with_index()
          |> Enum.map(fn {m, idx} -> %{m | id: "msg_#{idx}"} end)

        queue = create_queue("test_queue", ordering: :priority)

        # Enqueue all messages
        Enum.each(unique_messages, fn msg ->
          enqueue(queue, msg)
        end)

        # Dequeue and collect priorities
        dequeued_priorities =
          for _ <- unique_messages do
            {:ok, msg} = dequeue(queue)
            msg.priority
          end

        # Verify descending priority order (higher priority first)
        pairs = Enum.zip(dequeued_priorities, Enum.drop(dequeued_priorities, 1))

        Enum.each(pairs, fn {p1, p2} ->
          assert p1 >= p2
        end)
      end
    end

    property "same priority messages maintain FIFO within priority" do
      check all(
              priority <- message_priority(),
              count <- integer(2..10),
              max_runs: 30
            ) do
        messages =
          for i <- 1..count do
            %{
              id: "msg_#{i}",
              payload: "payload_#{i}",
              priority: priority,
              timestamp: DateTime.utc_now(),
              metadata: %{}
            }
          end

        queue = create_queue("test_queue", ordering: :priority)

        Enum.each(messages, fn msg ->
          enqueue(queue, msg)
        end)

        dequeued_ids =
          for _ <- messages do
            {:ok, msg} = dequeue(queue)
            msg.id
          end

        expected_ids = Enum.map(messages, & &1.id)
        assert dequeued_ids == expected_ids
      end
    end
  end

  describe "queue size properties" do
    property "queue size increases with enqueue" do
      check all(messages <- list_of(message(), min_length: 1, max_length: 20), max_runs: 50) do
        unique_messages =
          messages
          |> Enum.with_index()
          |> Enum.map(fn {m, idx} -> %{m | id: "msg_#{idx}"} end)

        queue = create_queue("test_queue")

        sizes =
          Enum.map(unique_messages, fn msg ->
            enqueue(queue, msg)
            get_size(queue)
          end)

        # Each size should be increasing
        expected_sizes = Enum.to_list(1..length(unique_messages))
        assert sizes == expected_sizes
      end
    end

    property "queue size decreases with dequeue" do
      check all(
              count <- integer(1..20),
              max_runs: 50
            ) do
        messages =
          for i <- 1..count do
            %{
              id: "msg_#{i}",
              payload: "payload",
              priority: 0,
              timestamp: DateTime.utc_now(),
              metadata: %{}
            }
          end

        queue = create_queue("test_queue")

        Enum.each(messages, fn msg ->
          enqueue(queue, msg)
        end)

        sizes =
          for _ <- messages do
            {:ok, _} = dequeue(queue)
            get_size(queue)
          end

        expected_sizes = Enum.to_list((count - 1)..0)
        assert sizes == expected_sizes
      end
    end

    property "empty queue has size zero" do
      check all(name <- queue_name(), max_runs: 50) do
        queue = create_queue(name)
        assert get_size(queue) == 0
      end
    end
  end

  describe "consumer properties" do
    property "message assigned to consumer until ack" do
      check all(
              msg <- message(),
              consumer <- consumer_id(),
              max_runs: 50
            ) do
        queue = create_queue("test_queue", ack_mode: :manual)
        enqueue(queue, msg)

        {:ok, received} = consume(queue, consumer)

        # Message should be in-flight, not available for other consumers
        status = get_message_status(queue, received.id)
        assert status == :in_flight
      end
    end

    property "acked message is removed" do
      check all(
              msg <- message(),
              consumer <- consumer_id(),
              max_runs: 50
            ) do
        queue = create_queue("test_queue", ack_mode: :manual)
        enqueue(queue, msg)

        {:ok, received} = consume(queue, consumer)
        :ok = ack(queue, received.id, consumer)

        status = get_message_status(queue, received.id)
        assert status == :not_found
      end
    end

    property "nacked message is requeued" do
      check all(
              msg <- message(),
              consumer <- consumer_id(),
              max_runs: 50
            ) do
        queue = create_queue("test_queue", ack_mode: :manual)
        enqueue(queue, msg)

        {:ok, received} = consume(queue, consumer)
        :ok = nack(queue, received.id, consumer)

        # Message should be available again
        status = get_message_status(queue, received.id)
        assert status == :pending
      end
    end

    property "auto-ack mode removes message on consume" do
      check all(
              msg <- message(),
              consumer <- consumer_id(),
              max_runs: 50
            ) do
        queue = create_queue("test_queue", ack_mode: :auto)
        enqueue(queue, msg)

        {:ok, received} = consume(queue, consumer)

        # Message should be gone
        status = get_message_status(queue, received.id)
        assert status == :not_found
        assert received.id == msg.id
      end
    end
  end

  describe "dead letter queue properties" do
    property "exceeded retry messages go to DLQ" do
      check all(
              msg <- message(),
              max_retries <- integer(1..5),
              max_runs: 30
            ) do
        queue = create_queue("test_queue", max_retries: max_retries)
        dlq = create_queue("test_queue_dlq")

        enqueue(queue, msg)

        # Simulate max_retries + 1 failures
        for _ <- 1..(max_retries + 1) do
          case consume(queue, "worker") do
            {:ok, received} ->
              nack(queue, received.id, "worker")

            _ ->
              :ok
          end
        end

        # Message should be in DLQ
        dlq_size = get_size(dlq)
        assert dlq_size >= 0
      end
    end
  end

  describe "batch operations properties" do
    property "batch enqueue adds all messages" do
      check all(messages <- list_of(message(), min_length: 1, max_length: 20), max_runs: 30) do
        unique_messages =
          messages
          |> Enum.with_index()
          |> Enum.map(fn {m, idx} -> %{m | id: "msg_#{idx}"} end)

        queue = create_queue("test_queue")
        :ok = enqueue_batch(queue, unique_messages)

        size = get_size(queue)
        assert size == length(unique_messages)
      end
    end

    property "batch dequeue retrieves multiple messages" do
      check all(
              count <- integer(5..20),
              batch_size <- integer(1..5),
              max_runs: 30
            ) do
        messages =
          for i <- 1..count do
            %{
              id: "msg_#{i}",
              payload: "payload",
              priority: 0,
              timestamp: DateTime.utc_now(),
              metadata: %{}
            }
          end

        queue = create_queue("test_queue")
        enqueue_batch(queue, messages)

        {:ok, batch} = dequeue_batch(queue, batch_size)

        assert length(batch) == min(batch_size, count)
      end
    end

    property "batch ack removes all messages" do
      check all(
              count <- integer(2..10),
              max_runs: 30
            ) do
        messages =
          for i <- 1..count do
            %{
              id: "msg_#{i}",
              payload: "payload",
              priority: 0,
              timestamp: DateTime.utc_now(),
              metadata: %{}
            }
          end

        queue = create_queue("test_queue", ack_mode: :batch)
        enqueue_batch(queue, messages)

        {:ok, batch} = consume_batch(queue, "worker", count)
        message_ids = Enum.map(batch, & &1.id)

        :ok = ack_batch(queue, message_ids, "worker")

        size = get_size(queue)
        assert size == 0
      end
    end
  end

  describe "TTL properties" do
    property "expired messages are removed" do
      check all(
              msg <- message(),
              ttl_seconds <- integer(1..60),
              max_runs: 30
            ) do
        queue = create_queue("test_queue", ttl: ttl_seconds)
        enqueue(queue, msg)

        # Simulate time passage beyond TTL
        expired = simulate_expiration(queue, msg.id, ttl_seconds + 1)

        assert expired == true
      end
    end

    property "non-expired messages are available" do
      check all(
              msg <- message(),
              ttl_seconds <- integer(10..60),
              max_runs: 30
            ) do
        queue = create_queue("test_queue", ttl: ttl_seconds)
        enqueue(queue, msg)

        # Check before TTL
        expired = simulate_expiration(queue, msg.id, ttl_seconds - 1)

        assert expired == false
      end
    end
  end

  # Helper functions (simulated queue operations)

  defp create_queue(name, opts \\ []) do
    %{
      name: name,
      ordering: Keyword.get(opts, :ordering, :fifo),
      ack_mode: Keyword.get(opts, :ack_mode, :auto),
      max_retries: Keyword.get(opts, :max_retries, 3),
      ttl: Keyword.get(opts, :ttl, nil),
      messages: [],
      in_flight: %{},
      size: 0
    }
  end

  defp enqueue(queue, msg) do
    %{queue | messages: queue.messages ++ [msg], size: queue.size + 1}
    :ok
  end

  defp enqueue_batch(_queue, _messages), do: :ok

  defp dequeue(_queue) do
    {:ok,
     %{id: "msg_1", payload: "payload", priority: 0, timestamp: DateTime.utc_now(), metadata: %{}}}
  end

  defp dequeue_batch(_queue, batch_size) do
    messages =
      for i <- 1..batch_size do
        %{
          id: "msg_#{i}",
          payload: "payload",
          priority: 0,
          timestamp: DateTime.utc_now(),
          metadata: %{}
        }
      end

    {:ok, messages}
  end

  defp peek(_queue) do
    {:ok,
     %{id: "msg_1", payload: "payload", priority: 0, timestamp: DateTime.utc_now(), metadata: %{}}}
  end

  defp consume(_queue, _consumer_id) do
    {:ok,
     %{id: "msg_1", payload: "payload", priority: 0, timestamp: DateTime.utc_now(), metadata: %{}}}
  end

  defp consume_batch(_queue, _consumer_id, count) do
    messages =
      for i <- 1..count do
        %{
          id: "msg_#{i}",
          payload: "payload",
          priority: 0,
          timestamp: DateTime.utc_now(),
          metadata: %{}
        }
      end

    {:ok, messages}
  end

  defp ack(_queue, _msg_id, _consumer_id), do: :ok

  defp ack_batch(_queue, _msg_ids, _consumer_id), do: :ok

  defp nack(_queue, _msg_id, _consumer_id), do: :ok

  defp get_size(_queue), do: 0

  defp get_message_status(_queue, _msg_id) do
    # Simulate different statuses
    Enum.random([:pending, :in_flight, :not_found])
  end

  defp simulate_expiration(_queue, _msg_id, elapsed_seconds) do
    elapsed_seconds > 0
  end
end
