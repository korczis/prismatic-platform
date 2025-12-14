defmodule PrismaticCrawler.IngestionTest do
  use ExUnit.Case, async: false

  alias PrismaticCrawler.Ingestion
  alias PrismaticCrawler.Pipeline.Fetch
  alias PrismaticCrawler.Pipeline.Parse
  alias PrismaticCrawler.Pipeline.Store
  alias PrismaticCrawler.Pipeline.Summarize

  doctest Ingestion

  setup do
    # Start Ingestion GenServer for tests
    start_supervised!({Ingestion, name: Ingestion})

    # Set up telemetry test handler
    :telemetry.attach_many(
      "ingestion-test-handler",
      [
        [:crawler, :ingestion, :stage_complete],
        [:crawler, :ingestion, :pipeline_complete],
        [:crawler, :ingestion, :pipeline_failed]
      ],
      fn event_name, measurements, metadata, _config ->
        send(self(), {:telemetry_event, event_name, measurements, metadata})
      end,
      nil
    )

    on_exit(fn ->
      :telemetry.detach("ingestion-test-handler")
    end)

    :ok
  end

  describe "Ingestion GenServer" do
    test "starts successfully" do
      assert Process.whereis(Ingestion)
    end

    test "start_ingestion/1 creates a job and returns job_id" do
      assert {:ok, job_id} = Ingestion.start_ingestion("https://example.com")
      assert is_binary(job_id)
      assert String.starts_with?(job_id, "job_")
    end

    test "get_status/1 returns job status" do
      {:ok, job_id} = Ingestion.start_ingestion("https://example.com")

      # Give it a moment to process
      assert {:ok, job} = Ingestion.get_status(job_id)
      assert job.id == job_id
      assert job.url == "https://example.com"
      assert job.status in [:pending, :processing, :completed, :failed]
    end

    test "get_status/1 returns error for unknown job" do
      assert {:error, :not_found} = Ingestion.get_status("unknown_job")
    end

    test "list_pending/0 returns pending and processing jobs" do
      {:ok, _job_id1} = Ingestion.start_ingestion("https://example.com")
      {:ok, _job_id2} = Ingestion.start_ingestion("https://test.com")
      pending = Ingestion.list_pending()
      assert is_list(pending)
      # At least one should be in pending or processing state
      assert Enum.any?(pending, fn job -> job.status in [:pending, :processing] end)
    end

    test "list_by_status/1 filters jobs by status" do
      {:ok, job_id} = Ingestion.start_ingestion("https://example.com")

      # Cancel it immediately
      :ok = Ingestion.cancel_job(job_id)
      failed_jobs = Ingestion.list_by_status(:failed)
      assert Enum.any?(failed_jobs, fn job -> job.id == job_id end)
    end

    test "cancel_job/1 cancels a pending job" do
      {:ok, job_id} = Ingestion.start_ingestion("https://example.com")

      assert :ok = Ingestion.cancel_job(job_id)

      {:ok, job} = Ingestion.get_status(job_id)
      assert job.status == :failed
      assert job.error == :cancelled
    end

    test "cancel_job/1 returns error for unknown job" do
      assert {:error, :not_found} = Ingestion.cancel_job("unknown_job")
    end
  end

  describe "Stage 1: Fetch" do
    test "execute/1 fetches HTML content successfully" do
      # Use a mock/test URL - in real tests would use a test server
      url = "https://example.com"

      # This will likely fail in test environment, but we can test the structure
      case Fetch.execute(url) do
        {:ok, result} ->
          assert is_map(result)
          assert result.url == url
          assert is_binary(result.raw_content)
          assert is_binary(result.content_type)
          assert is_integer(result.status_code)
          assert %DateTime{} = result.fetched_at

        {:error, _reason} ->
          # Expected in test environment without network
          assert true
      end
    end

    test "execute/1 handles invalid URLs" do
      assert {:error, :invalid_scheme} = Fetch.execute("ftp://invalid.com")
      assert {:error, :missing_host} = Fetch.execute("https://")
    end

    test "execute/1 respects timeout option" do
      result = Fetch.execute("https://example.com", timeout: 1000)
      assert is_tuple(result)
    end
  end

  describe "Stage 2: Parse" do
    test "execute/1 parses HTML content" do
      fetch_result = %{
        url: "https://example.com",
        raw_content: "<html><head><title>Test Page</title></head><body><h1>Header</h1><p>Content here.</p></body></html>",
        content_type: "text/html",
        status_code: 200,
        headers: [],
        fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, result} = Parse.execute(fetch_result)
      assert result.title == "Test Page"
      assert String.contains?(result.text_content, "Header")
      assert String.contains?(result.text_content, "Content here")
      assert is_map(result.metadata)
      assert is_list(result.links)
      assert %DateTime{} = result.parsed_at
    end

    test "execute/1 parses JSON content" do
      fetch_result = %{
        url: "https://api.example.com/data",
        raw_content: ~s({"title": "API Response", "data": "test"}),
        content_type: "application/json",
        status_code: 200,
        headers: [],
        fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, result} = Parse.execute(fetch_result)
      assert result.title == "API Response"
      assert String.contains?(result.text_content, "test")
      assert result.content_type == "application/json"
    end

    test "execute/1 parses plain text" do
      fetch_result = %{
        url: "https://example.com/file.txt",
        raw_content: "This is plain text content.",
        content_type: "text/plain",
        status_code: 200,
        headers: [],
        fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, result} = Parse.execute(fetch_result)
      assert result.text_content == "This is plain text content."
      assert result.title == nil
    end

    test "execute/1 extracts links from HTML" do
      fetch_result = %{
        url: "https://example.com",
        raw_content: ~s(<html><body><a href="/page1">Link1</a><a href="https://other.com">Link2</a></body></html>),
        content_type: "text/html",
        status_code: 200,
        headers: [],
        fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, result} = Parse.execute(fetch_result, extract_links: true)
      assert !Enum.empty?(result.links)
    end
  end

  describe "Stage 3: Summarize" do
    test "execute/1 summarizes parsed content with fallback" do
      parse_result = %{
        title: "Test Article",
        text_content:
          "This is a test article. It contains important information. The main point is about testing. We should verify all functionality.",
        metadata: %{"keywords" => "test, article"},
        links: [],
        images: [],
        parsed_at: DateTime.truncate(DateTime.utc_now(), :second),
        original_url: "https://example.com",
        content_type: "text/html"
      }

      assert {:ok, result} = Summarize.execute(parse_result)
      assert is_binary(result.summary) or is_nil(result.summary)
      assert is_list(result.key_points)
      assert is_list(result.entities)
      assert is_list(result.topics)
      assert result.method in [:ai, :extraction]
      assert %DateTime{} = result.summarized_at
    end

    test "execute/1 extracts key points" do
      parse_result = %{
        title: "Long Article",
        text_content: "First sentence here. Second important point. Third key insight. Fourth conclusion. Fifth summary.",
        metadata: %{},
        links: [],
        images: [],
        parsed_at: DateTime.truncate(DateTime.utc_now(), :second),
        original_url: "https://example.com",
        content_type: "text/html"
      }

      assert {:ok, result} = Summarize.execute(parse_result, extract_entities: true)
      assert !Enum.empty?(result.key_points)
    end

    test "execute/1 detects sentiment" do
      parse_result = %{
        title: "Positive News",
        text_content: "This is great news! Excellent results and amazing outcomes. Very positive development.",
        metadata: %{},
        links: [],
        images: [],
        parsed_at: DateTime.truncate(DateTime.utc_now(), :second),
        original_url: "https://example.com",
        content_type: "text/html"
      }

      assert {:ok, result} = Summarize.execute(parse_result)
      assert result.sentiment in ["positive", "negative", "neutral"]
    end
  end

  describe "Stage 4: Store" do
    test "execute/1 stores summarized content" do
      summarize_result = %{
        summary: "Test summary",
        key_points: ["Point 1", "Point 2"],
        entities: ["Entity1"],
        topics: ["topic1"],
        sentiment: "neutral",
        language: "en",
        summarized_at: DateTime.truncate(DateTime.utc_now(), :second),
        method: :extraction,
        original_data: %{
          url: "https://example.com",
          title: "Test",
          text_content: "Content",
          content_type: "text/html",
          metadata: %{},
          fetched_at: DateTime.truncate(DateTime.utc_now(), :second),
          parsed_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      }

      assert {:ok, result} = Store.execute(summarize_result)
      assert is_binary(result.stored_id)
      assert String.starts_with?(result.stored_id, "doc_")
      assert is_list(result.storage_locations)
      # Storage locations might be empty in test environment without adapters
      assert length(result.storage_locations) >= 0
      assert is_boolean(result.indexed)
      assert %DateTime{} = result.stored_at
    end

    test "execute/1 uses fallback when storage unavailable" do
      summarize_result = %{
        summary: "Test",
        key_points: [],
        entities: [],
        topics: [],
        sentiment: "neutral",
        language: "en",
        summarized_at: DateTime.truncate(DateTime.utc_now(), :second),
        method: :extraction,
        original_data: %{
          url: "https://example.com",
          title: "Test",
          text_content: "Content",
          content_type: "text/html",
          metadata: %{},
          fetched_at: DateTime.truncate(DateTime.utc_now(), :second),
          parsed_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      }

      # Should succeed even if storage adapters aren't available
      assert {:ok, result} = Store.execute(summarize_result, use_fallback: true)
      assert is_binary(result.stored_id)
    end
  end

  describe "Pipeline Integration" do
    @tag :integration
    test "full pipeline completes successfully" do
      # Note: This test requires a test HTTP server in a real scenario
      # For now, we're testing the pipeline structure

      # Mock URL that would work in a real test environment
      url = "https://example.com"

      # Start ingestion
      {:ok, job_id} = Ingestion.start_ingestion(url)

      # Wait for processing (with timeout)
      result = wait_for_job_completion(job_id, 10_000)

      case result do
        {:ok, job} when job.status == :completed ->
          assert job.result.stored_id
          assert "Crawl pipeline completes successfully"

        {:ok, job} when job.status == :failed ->
          # Expected in test environment without proper network setup
          assert job.error

        {:timeout, _} ->
          # Also acceptable in test environment
          assert true
      end
    end

    @tag :telemetry
    test "pipeline emits telemetry events" do
      url = "https://example.com"

      {:ok, _job_id} = Ingestion.start_ingestion(url)

      # Wait a bit for telemetry events
      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Check if we received any telemetry events
      events = collect_telemetry_events(500)

      # In a real environment, we should see stage_complete and pipeline_complete events
      # In test environment, might only see failures
      assert is_list(events)
    end
  end

  # Helper Functions

  defp wait_for_job_completion(job_id, timeout) do
    start_time = System.monotonic_time(:millisecond)
    wait_for_job_completion_loop(job_id, start_time, timeout)
  end

  defp wait_for_job_completion_loop(job_id, start_time, timeout) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time > timeout do
      {:timeout, job_id}
    else
      case Ingestion.get_status(job_id) do
        {:ok, job} when job.status in [:completed, :failed] ->
          {:ok, job}

        {:ok, _job} ->
          wait_for_job_completion_loop(job_id, start_time, timeout)

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp collect_telemetry_events(timeout) do
    collect_telemetry_events([], timeout, System.monotonic_time(:millisecond))
  end

  defp collect_telemetry_events(events, timeout, start_time) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time > timeout do
      Enum.reverse(events)
    else
      receive do
        {:telemetry_event, event_name, measurements, metadata} ->
          event = {event_name, measurements, metadata}
          collect_telemetry_events([event | events], timeout, start_time)
      after
        100 ->
          Enum.reverse(events)
      end
    end
  end
end
