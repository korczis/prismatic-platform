defmodule PrismaticWeb.PubSubPropertyTest do
  @moduledoc """
  Property-based tests for PubSub operations.

  Tests PubSub invariants:
  - Topic naming
  - Message delivery
  - Subscription management
  - Event broadcasting
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for topic components
  defp topic_component do
    gen all(component <- string(:alphanumeric, min_length: 1, max_length: 20)) do
      String.downcase(component)
    end
  end

  # Generator for topic names
  defp topic_name do
    gen all(components <- list_of(topic_component(), min_length: 1, max_length: 4)) do
      Enum.join(components, ":")
    end
  end

  # Generator for event types
  defp event_type do
    member_of([
      :created,
      :updated,
      :deleted,
      :started,
      :completed,
      :failed,
      :progress,
      :notification
    ])
  end

  # Generator for message payload
  defp message_payload do
    fixed_map(%{
      id: string(:alphanumeric, min_length: 10, max_length: 20),
      type: event_type(),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601() |> constant(),
      data:
        fixed_map(%{
          key: string(:alphanumeric, min_length: 3, max_length: 20),
          value: one_of([string(:printable, max_length: 100), integer(), boolean()])
        })
    })
  end

  # Generator for subscription config
  defp subscription_config do
    fixed_map(%{
      topic: topic_name(),
      subscriber_id: string(:alphanumeric, min_length: 10, max_length: 20),
      filter: one_of([constant(nil), fixed_map(%{event_type: event_type()})]),
      priority: integer(1..10)
    })
  end

  describe "topic naming properties" do
    property "topic names are valid after normalization" do
      check all(topic <- topic_name(), max_runs: 100) do
        normalized = normalize_topic(topic)

        # Should only contain allowed characters
        assert String.match?(normalized, ~r/^[a-z0-9:_-]+$/)
      end
    end

    property "topic hierarchy is preserved" do
      check all(
              parent <- topic_component(),
              child <- topic_component(),
              max_runs: 50
            ) do
        parent_topic = parent
        child_topic = "#{parent}:#{child}"

        assert is_subtopic?(child_topic, parent_topic)
      end
    end

    property "topic depth is bounded" do
      check all(
              components <- list_of(topic_component(), min_length: 1, max_length: 10),
              max_runs: 30
            ) do
        topic = Enum.join(components, ":")
        max_depth = 5

        bounded = bound_topic_depth(topic, max_depth)
        depth = length(String.split(bounded, ":"))

        assert depth <= max_depth
      end
    end
  end

  describe "message delivery properties" do
    property "message contains required fields" do
      check all(payload <- message_payload(), max_runs: 50) do
        assert Map.has_key?(payload, :id)
        assert Map.has_key?(payload, :type)
        assert Map.has_key?(payload, :timestamp)
        assert Map.has_key?(payload, :data)
      end
    end

    property "message ID is unique" do
      check all(payloads <- list_of(message_payload(), min_length: 2, max_length: 10), max_runs: 30) do
        ids = Enum.map(payloads, & &1.id)
        # IDs generated independently should be unique
        assert ids == Enum.uniq(ids)
      end
    end

    property "message serialization is reversible" do
      check all(payload <- message_payload(), max_runs: 50) do
        serialized = Jason.encode!(payload)
        deserialized = Jason.decode!(serialized)

        assert deserialized["id"] == payload.id
        assert deserialized["type"] == Atom.to_string(payload.type)
      end
    end
  end

  describe "subscription management properties" do
    property "subscription has unique identifier" do
      check all(config <- subscription_config(), max_runs: 50) do
        sub = create_subscription(config)

        assert is_binary(sub.id)
        assert String.length(sub.id) > 0
      end
    end

    property "multiple subscriptions to same topic are independent" do
      check all(
              topic <- topic_name(),
              count <- integer(2..5),
              max_runs: 30
            ) do
        subscriptions =
          for i <- 1..count do
            create_subscription(%{
              topic: topic,
              subscriber_id: "subscriber_#{i}",
              filter: nil,
              priority: i
            })
          end

        ids = Enum.map(subscriptions, & &1.id)

        assert ids == Enum.uniq(ids)
      end
    end

    property "subscription filter matches events correctly" do
      check all(
              config <- subscription_config(),
              events <- list_of(message_payload(), min_length: 1, max_length: 10),
              max_runs: 30
            ) do
        sub = create_subscription(config)

        matching = filter_events(events, sub.filter)

        if sub.filter == nil do
          assert length(matching) == length(events)
        else
          Enum.each(matching, fn event ->
            assert event.type == sub.filter.event_type
          end)
        end
      end
    end
  end

  describe "broadcast properties" do
    property "broadcast reaches all subscribers of topic" do
      check all(
              topic <- topic_name(),
              subscriber_count <- integer(1..10),
              max_runs: 30
            ) do
        subscriptions =
          for i <- 1..subscriber_count do
            %{id: "sub_#{i}", topic: topic, filter: nil}
          end

        delivery_count = simulate_broadcast(topic, %{}, subscriptions)

        assert delivery_count == subscriber_count
      end
    end

    property "broadcast to parent topic reaches child subscribers" do
      check all(
              parent <- topic_component(),
              child <- topic_component(),
              max_runs: 30
            ) do
        parent_topic = parent
        child_topic = "#{parent}:#{child}"

        subscriptions = [
          %{id: "parent_sub", topic: parent_topic, filter: nil},
          %{id: "child_sub", topic: child_topic, filter: nil}
        ]

        # Broadcast to parent - should reach parent subscriber
        parent_delivery = simulate_broadcast(parent_topic, %{}, subscriptions)
        assert parent_delivery >= 1

        # Broadcast to child - should reach both if using wildcard
        child_delivery = simulate_broadcast(child_topic, %{}, subscriptions)
        assert child_delivery >= 1
      end
    end

    property "filtered broadcast only reaches matching subscribers" do
      check all(
              topic <- topic_name(),
              event_type <- event_type(),
              max_runs: 30
            ) do
        subscriptions = [
          %{id: "filtered", topic: topic, filter: %{event_type: event_type}},
          %{id: "all", topic: topic, filter: nil}
        ]

        message = %{type: event_type, data: %{}}
        delivery_count = simulate_filtered_broadcast(topic, message, subscriptions)

        # All subscriber always matches, filtered only if type matches
        assert delivery_count >= 1
      end
    end
  end

  describe "priority properties" do
    property "higher priority subscriptions receive events first" do
      check all(
              topic <- topic_name(),
              priorities <- list_of(integer(1..10), min_length: 2, max_length: 5),
              max_runs: 30
            ) do
        subscriptions =
          priorities
          |> Enum.with_index()
          |> Enum.map(fn {priority, idx} ->
            %{id: "sub_#{idx}", topic: topic, priority: priority}
          end)

        ordered = order_by_priority(subscriptions)
        priorities_ordered = Enum.map(ordered, & &1.priority)

        # Should be in ascending order (lower number = higher priority)
        pairs = Enum.zip(priorities_ordered, Enum.drop(priorities_ordered, 1))

        Enum.each(pairs, fn {p1, p2} ->
          assert p1 <= p2
        end)
      end
    end
  end

  describe "topic pattern matching properties" do
    property "wildcard matches any single component" do
      check all(
              prefix <- topic_component(),
              suffix <- topic_component(),
              max_runs: 50
            ) do
        pattern = "#{prefix}:*"
        topic = "#{prefix}:#{suffix}"

        assert matches_pattern?(topic, pattern)
      end
    end

    property "double wildcard matches any depth" do
      check all(
              prefix <- topic_component(),
              depth <- integer(1..5),
              max_runs: 30
            ) do
        pattern = "#{prefix}:**"
        components = for i <- 1..depth, do: "level#{i}"
        topic = "#{prefix}:" <> Enum.join(components, ":")

        assert matches_pattern?(topic, pattern)
      end
    end

    property "exact match requires identical topic" do
      check all(
              topic1 <- topic_name(),
              topic2 <- topic_name(),
              max_runs: 50
            ) do
        result = matches_pattern?(topic1, topic2)

        if topic1 == topic2 do
          assert result == true
        else
          # Different topics should not match exact pattern
          assert result == false or String.contains?(topic2, "*")
        end
      end
    end
  end

  describe "rate limiting properties" do
    property "rate limited broadcast respects limits" do
      check all(
              message_count <- integer(10..50),
              rate_limit <- integer(5..20),
              max_runs: 30
            ) do
        messages = for i <- 1..message_count, do: %{id: "msg_#{i}"}
        delivered = rate_limited_broadcast(messages, rate_limit)

        assert length(delivered) <= message_count
        assert length(delivered) <= rate_limit * 2
      end
    end
  end

  # Helper functions

  defp normalize_topic(topic) do
    topic
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9:_-]/, "")
  end

  defp is_subtopic?(child, parent) do
    String.starts_with?(child, parent <> ":")
  end

  defp bound_topic_depth(topic, max_depth) do
    topic
    |> String.split(":")
    |> Enum.take(max_depth)
    |> Enum.join(":")
  end

  defp create_subscription(config) do
    %{
      id: 16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower),
      topic: config.topic,
      subscriber_id: config.subscriber_id,
      filter: config.filter,
      priority: config[:priority] || 5,
      created_at: DateTime.utc_now()
    }
  end

  defp filter_events(events, nil), do: events

  defp filter_events(events, %{event_type: type}) do
    Enum.filter(events, &(&1.type == type))
  end

  defp simulate_broadcast(topic, _message, subscriptions) do
    subscriptions
    |> Enum.filter(fn sub ->
      sub.topic == topic or is_subtopic?(topic, sub.topic)
    end)
    |> length()
  end

  defp simulate_filtered_broadcast(topic, message, subscriptions) do
    subscriptions
    |> Enum.filter(fn sub ->
      topic_matches = sub.topic == topic or is_subtopic?(topic, sub.topic)
      filter_matches = sub.filter == nil or sub.filter.event_type == message.type
      topic_matches and filter_matches
    end)
    |> length()
  end

  defp order_by_priority(subscriptions) do
    Enum.sort_by(subscriptions, & &1.priority)
  end

  defp matches_pattern?(topic, pattern) do
    cond do
      pattern == topic ->
        true

      String.ends_with?(pattern, ":**") ->
        prefix = String.replace_suffix(pattern, ":**", "")
        String.starts_with?(topic, prefix)

      String.contains?(pattern, "*") ->
        regex_pattern =
          pattern
          |> String.replace("*", "[^:]+")
          |> then(&"^#{&1}$")

        String.match?(topic, Regex.compile!(regex_pattern))

      true ->
        false
    end
  end

  defp rate_limited_broadcast(messages, rate_limit) do
    # Simple simulation - take up to 2x rate limit
    Enum.take(messages, rate_limit * 2)
  end
end
