defmodule PrismaticCrawlerCore.RevolutionaryPatternsTest do
  use ExUnit.Case, async: false

  alias PrismaticCrawlerCore.RevolutionaryPatterns

  setup do
    # Initialize checkpoint table
    RevolutionaryPatterns.init_checkpoint_table()
    :ok
  end

  describe "notify_orchestrator/2" do
    test "sends artifact notification to orchestrator" do
      orchestrator_pid = self()

      artifact = %{
        type: :html_content,
        data: %{body: "test"},
        source_url: "https://example.com",
        confidence: 1.0,
        timestamp: DateTime.utc_now()
      }

      assert :ok = RevolutionaryPatterns.notify_orchestrator(orchestrator_pid, artifact)

      # Verify message received
      assert_receive {:crawl_artifact, ^artifact}, 1000
    end

    test "returns error for invalid orchestrator PID" do
      assert {:error, :invalid_orchestrator_pid} =
               RevolutionaryPatterns.notify_orchestrator("not a pid", %{})
    end
  end

  describe "predict_crawl_resources/2" do
    test "predicts resources for shallow crawl" do
      prediction = RevolutionaryPatterns.predict_crawl_resources("https://example.com", 1)

      assert is_map(prediction)
      assert is_integer(prediction.estimated_pages)
      assert is_integer(prediction.estimated_duration_ms)
      assert is_integer(prediction.recommended_workers)
      assert is_integer(prediction.estimated_memory_mb)
      assert is_float(prediction.confidence)
      assert prediction.confidence >= 0.0 and prediction.confidence <= 1.0
      assert prediction.target == "https://example.com"
      assert prediction.depth == 1
    end

    test "predicts more resources for deeper crawl" do
      shallow = RevolutionaryPatterns.predict_crawl_resources("https://example.com", 1)
      deep = RevolutionaryPatterns.predict_crawl_resources("https://example.com", 3)

      assert deep.estimated_pages > shallow.estimated_pages
      assert deep.estimated_duration_ms > shallow.estimated_duration_ms
    end
  end

  describe "holographic state restoration" do
    test "creates checkpoint successfully" do
      crawler_id = "test-crawler"
      state = %{progress: 50, urls_crawled: 100}

      assert {:ok, checkpoint_id} = RevolutionaryPatterns.create_checkpoint(crawler_id, state)
      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, crawler_id <> "_")
    end

    test "restores checkpoint successfully" do
      crawler_id = "test-crawler-restore"
      state = %{progress: 75, urls_crawled: 200}

      {:ok, checkpoint_id} = RevolutionaryPatterns.create_checkpoint(crawler_id, state)

      assert {:ok, restored_state} = RevolutionaryPatterns.restore_checkpoint(checkpoint_id)
      assert restored_state == state
    end

    test "returns error for non-existent checkpoint" do
      assert {:error, :not_found} =
               RevolutionaryPatterns.restore_checkpoint("non-existent-checkpoint")
    end

    test "gets latest checkpoint for crawler" do
      crawler_id = "test-crawler-latest"

      # Create multiple checkpoints
      state1 = %{progress: 25}
      state2 = %{progress: 50}
      state3 = %{progress: 75}

      {:ok, _id1} = RevolutionaryPatterns.create_checkpoint(crawler_id, state1)
      Process.sleep(10)
      {:ok, _id2} = RevolutionaryPatterns.create_checkpoint(crawler_id, state2)
      Process.sleep(10)
      {:ok, checkpoint_id3} = RevolutionaryPatterns.create_checkpoint(crawler_id, state3)

      assert {:ok, latest_id, latest_state} =
               RevolutionaryPatterns.get_latest_checkpoint(crawler_id)

      assert latest_id == checkpoint_id3
      assert latest_state == state3
    end

    test "returns error when no checkpoints exist for crawler" do
      assert {:error, :not_found} =
               RevolutionaryPatterns.get_latest_checkpoint("non-existent-crawler")
    end
  end
end
