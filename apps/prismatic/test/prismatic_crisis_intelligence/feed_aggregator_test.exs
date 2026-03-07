defmodule PrismaticCrisisIntelligence.FeedAggregatorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.FeedAggregator

  defp unique_name do
    :"feed_aggregator_test_#{System.unique_integer([:positive])}"
  end

  defp start_aggregator(name \\ nil) do
    name = name || unique_name()
    {:ok, pid} = FeedAggregator.start_link(name: name)
    {pid, name}
  end

  describe "start_link/1" do
    test "starts with default options" do
      name = unique_name()
      assert {:ok, pid} = FeedAggregator.start_link(name: name)
      assert Process.alive?(pid)
    end

    test "starts with custom name" do
      name = :"custom_feed_agg_#{System.unique_integer([:positive])}"
      assert {:ok, pid} = FeedAggregator.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "returns error when name already registered" do
      name = unique_name()
      {:ok, _pid} = FeedAggregator.start_link(name: name)
      assert {:error, {:already_started, _}} = FeedAggregator.start_link(name: name)
    end
  end

  describe "register_feed/3" do
    test "registers a feed with social_media source" do
      {_pid, name} = start_aggregator()

      assert {:ok, feed} = FeedAggregator.register_feed(name, "twitter-osint", :social_media)
      assert feed.id == "twitter-osint"
      assert feed.source == :social_media
      assert feed.status == :active
      assert feed.message_count == 0
      assert feed.last_message_at == nil
    end

    test "registers a feed with news_aggregator source" do
      {_pid, name} = start_aggregator()

      assert {:ok, feed} = FeedAggregator.register_feed(name, "news-eu", :news_aggregator)
      assert feed.id == "news-eu"
      assert feed.source == :news_aggregator
    end

    test "registers multiple feeds with different IDs" do
      {_pid, name} = start_aggregator()

      assert {:ok, _} = FeedAggregator.register_feed(name, "feed-1", :social_media)
      assert {:ok, _} = FeedAggregator.register_feed(name, "feed-2", :news_aggregator)
      assert {:ok, _} = FeedAggregator.register_feed(name, "feed-3", :threat_intel)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.feed_count == 3
      assert status.active_feeds == 3
    end

    test "overwrites feed when registering with same ID" do
      {_pid, name} = start_aggregator()

      {:ok, _} = FeedAggregator.register_feed(name, "same-id", :social_media)
      {:ok, feed} = FeedAggregator.register_feed(name, "same-id", :threat_intel)

      assert feed.source == :threat_intel
      {:ok, status} = FeedAggregator.get_status(name)
      assert status.feed_count == 1
    end
  end

  describe "ingest_message/3" do
    test "ingests message to registered feed" do
      {_pid, name} = start_aggregator()
      {:ok, _} = FeedAggregator.register_feed(name, "test-feed", :social_media)

      message = %{content: "Test intelligence", confidence: 0.85}
      assert :ok = FeedAggregator.ingest_message(name, "test-feed", message)

      # Allow async cast to process
      Process.sleep(10)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.buffer_size == 1
      assert status.feeds["test-feed"].message_count == 1
      assert status.feeds["test-feed"].last_message_at != nil
    end

    test "enriches message with feed_id and ingested_at" do
      {_pid, name} = start_aggregator()
      {:ok, _} = FeedAggregator.register_feed(name, "enrichment-feed", :social_media)

      message = %{content: "Raw data"}
      FeedAggregator.ingest_message(name, "enrichment-feed", message)
      Process.sleep(10)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      assert length(messages) == 1

      [enriched] = messages
      assert enriched.feed_id == "enrichment-feed"
      assert enriched.content == "Raw data"
      assert %DateTime{} = enriched.ingested_at
    end

    test "discards message for unregistered feed" do
      {_pid, name} = start_aggregator()

      FeedAggregator.ingest_message(name, "nonexistent-feed", %{content: "Lost"})
      Process.sleep(10)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.buffer_size == 0
    end

    test "ingests empty message map" do
      {_pid, name} = start_aggregator()
      {:ok, _} = FeedAggregator.register_feed(name, "feed", :social_media)

      assert :ok = FeedAggregator.ingest_message(name, "feed", %{})
      Process.sleep(10)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      assert length(messages) == 1
      assert messages |> hd() |> Map.has_key?(:feed_id)
    end

    test "ingests multiple messages to same feed" do
      {_pid, name} = start_aggregator()
      {:ok, _} = FeedAggregator.register_feed(name, "multi-feed", :social_media)

      for i <- 1..5 do
        FeedAggregator.ingest_message(name, "multi-feed", %{index: i})
      end

      Process.sleep(50)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.buffer_size == 5
      assert status.feeds["multi-feed"].message_count == 5
    end

    test "ingests messages to multiple feeds simultaneously" do
      {_pid, name} = start_aggregator()
      {:ok, _} = FeedAggregator.register_feed(name, "feed-a", :social_media)
      {:ok, _} = FeedAggregator.register_feed(name, "feed-b", :news_aggregator)

      FeedAggregator.ingest_message(name, "feed-a", %{source: "a"})
      FeedAggregator.ingest_message(name, "feed-b", %{source: "b"})
      FeedAggregator.ingest_message(name, "feed-a", %{source: "a2"})
      Process.sleep(30)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.buffer_size == 3
      assert status.feeds["feed-a"].message_count == 2
      assert status.feeds["feed-b"].message_count == 1
    end
  end

  describe "buffer overflow protection" do
    test "drops oldest messages when buffer exceeds max size" do
      {_pid, name} = start_aggregator()
      {:ok, _} = FeedAggregator.register_feed(name, "overflow-feed", :social_media)

      # Ingest more than max_buffer_size (10,000) messages
      # We use a smaller count and verify the mechanism works
      # by checking the buffer_size stays capped
      for i <- 1..10_005 do
        FeedAggregator.ingest_message(name, "overflow-feed", %{index: i})
      end

      Process.sleep(500)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.buffer_size == 10_000
      assert status.max_buffer_size == 10_000

      # Message count tracks all ingested, not just buffered
      assert status.feeds["overflow-feed"].message_count == 10_005
    end

    test "newest messages are preserved during overflow" do
      {_pid, name} = start_aggregator()
      {:ok, _} = FeedAggregator.register_feed(name, "overflow-feed", :social_media)

      for i <- 1..10_005 do
        FeedAggregator.ingest_message(name, "overflow-feed", %{index: i})
      end

      Process.sleep(500)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      assert length(messages) == 10_000

      # The newest message (index 10_005) should be first (prepended)
      assert hd(messages).index == 10_005
    end
  end

  describe "get_status/1" do
    test "returns status with correct structure for empty aggregator" do
      {_pid, name} = start_aggregator()

      assert {:ok, status} = FeedAggregator.get_status(name)
      assert status.feed_count == 0
      assert status.active_feeds == 0
      assert status.buffer_size == 0
      assert status.max_buffer_size == 10_000
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
      assert status.feeds == %{}
    end

    test "returns accurate feed counts" do
      {_pid, name} = start_aggregator()

      FeedAggregator.register_feed(name, "f1", :social_media)
      FeedAggregator.register_feed(name, "f2", :news_aggregator)
      FeedAggregator.register_feed(name, "f3", :threat_intel)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.feed_count == 3
      assert status.active_feeds == 3
    end

    test "returns accurate buffer size after ingestion" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "feed", :social_media)

      for _ <- 1..10, do: FeedAggregator.ingest_message(name, "feed", %{data: "x"})
      Process.sleep(50)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.buffer_size == 10
    end

    test "includes per-feed details in feeds map" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "detailed-feed", :social_media)
      FeedAggregator.ingest_message(name, "detailed-feed", %{data: "test"})
      Process.sleep(10)

      {:ok, status} = FeedAggregator.get_status(name)
      feed = status.feeds["detailed-feed"]

      assert feed.id == "detailed-feed"
      assert feed.source == :social_media
      assert feed.status == :active
      assert feed.message_count == 1
      assert %DateTime{} = feed.last_message_at
    end
  end

  describe "flush_buffer/1" do
    test "returns empty list when no messages buffered" do
      {_pid, name} = start_aggregator()

      assert {:ok, []} = FeedAggregator.flush_buffer(name)
    end

    test "returns all buffered messages and clears buffer" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "flush-feed", :social_media)

      for i <- 1..3 do
        FeedAggregator.ingest_message(name, "flush-feed", %{index: i})
      end

      Process.sleep(30)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      assert length(messages) == 3

      # Buffer should be empty after flush
      {:ok, status} = FeedAggregator.get_status(name)
      assert status.buffer_size == 0

      # Second flush returns empty
      {:ok, []} = FeedAggregator.flush_buffer(name)
    end

    test "messages are returned in reverse chronological order (newest first)" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "order-feed", :social_media)

      FeedAggregator.ingest_message(name, "order-feed", %{order: 1})
      Process.sleep(5)
      FeedAggregator.ingest_message(name, "order-feed", %{order: 2})
      Process.sleep(5)
      FeedAggregator.ingest_message(name, "order-feed", %{order: 3})
      Process.sleep(10)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      orders = Enum.map(messages, & &1.order)
      # Messages are prepended, so newest is first
      assert orders == [3, 2, 1]
    end

    test "does not affect feed registration or counters" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "persistent-feed", :social_media)

      FeedAggregator.ingest_message(name, "persistent-feed", %{data: "test"})
      Process.sleep(10)

      FeedAggregator.flush_buffer(name)

      {:ok, status} = FeedAggregator.get_status(name)
      assert status.feed_count == 1
      assert status.feeds["persistent-feed"].message_count == 1
    end

    test "allows new messages after flush" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "refill-feed", :social_media)

      FeedAggregator.ingest_message(name, "refill-feed", %{batch: 1})
      Process.sleep(10)
      {:ok, batch1} = FeedAggregator.flush_buffer(name)
      assert length(batch1) == 1

      FeedAggregator.ingest_message(name, "refill-feed", %{batch: 2})
      FeedAggregator.ingest_message(name, "refill-feed", %{batch: 2})
      Process.sleep(10)
      {:ok, batch2} = FeedAggregator.flush_buffer(name)
      assert length(batch2) == 2
    end
  end

  describe "edge cases" do
    test "handles message with nil values" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "nil-feed", :social_media)

      FeedAggregator.ingest_message(name, "nil-feed", %{content: nil, data: nil})
      Process.sleep(10)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      assert length(messages) == 1
    end

    test "handles feed ID with special characters" do
      {_pid, name} = start_aggregator()

      {:ok, feed} = FeedAggregator.register_feed(name, "feed/with:special-chars!", :social_media)
      assert feed.id == "feed/with:special-chars!"
    end

    test "handles empty string feed ID" do
      {_pid, name} = start_aggregator()

      {:ok, feed} = FeedAggregator.register_feed(name, "", :social_media)
      assert feed.id == ""

      FeedAggregator.ingest_message(name, "", %{data: "test"})
      Process.sleep(10)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      assert length(messages) == 1
    end

    test "handles unexpected info messages gracefully" do
      {pid, _name} = start_aggregator()

      send(pid, :unexpected_message)
      send(pid, {:random, :data})

      # Process should still be alive
      assert Process.alive?(pid)
    end

    test "handles large message payloads" do
      {_pid, name} = start_aggregator()
      FeedAggregator.register_feed(name, "large-feed", :social_media)

      large_data = String.duplicate("x", 100_000)
      FeedAggregator.ingest_message(name, "large-feed", %{content: large_data})
      Process.sleep(10)

      {:ok, messages} = FeedAggregator.flush_buffer(name)
      assert length(messages) == 1
      assert String.length(hd(messages).content) == 100_000
    end
  end
end
