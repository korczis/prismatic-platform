defmodule PrismaticCrawler.PipelineOrchestrator do
  @moduledoc """
  Orchestrates the execution of all 4 stages of the ingestion pipeline.

  The pipeline consists of:
  1. **Fetch** - Download content from URL
  2. **Parse** - Extract structured data
  3. **Summarize** - Generate AI summary
  4. **Store** - Persist to storage adapters

  ## Features

  - **Stage Coordination** - Manages execution flow through all stages
  - **Error Handling** - Handles failures at each stage gracefully
  - **Retry Logic** - Exponential backoff for transient failures
  - **Telemetry** - Emits events at each stage completion
  - **Fallback Support** - Uses storage fallback when services unavailable

  ## Usage

      iex> PrismaticCrawler.PipelineOrchestrator.execute("https://example.com")
      {:ok, %{
        job_id: "job_123",
        stored_id: "doc_456",
        summary: %{title: "...", key_points: [...]}
      }}

  """

  require Logger

  alias PrismaticCrawler.Pipeline.{Fetch, Parse, Summarize, Store}

  @typedoc "Pipeline result"
  @type pipeline_result :: %{
          url: String.t(),
          raw_content: binary(),
          parsed_data: map(),
          summary: map(),
          stored_id: String.t(),
          metadata: map()
        }

  @typedoc "Pipeline options"
  @type opts :: keyword()

  @doc """
  Executes the complete ingestion pipeline for a URL.

  ## Options

    * `:max_retries` - Maximum number of retry attempts (default: 3)
    * `:timeout` - Timeout for each stage in milliseconds (default: 30_000)
    * `:storage_adapters` - List of storage adapters to use (default: [:ecto, :meilisearch])

  ## Returns

    * `{:ok, result}` - Pipeline completed successfully
    * `{:error, {stage, reason}}` - Pipeline failed at given stage

  ## Examples

      iex> PrismaticCrawler.PipelineOrchestrator.execute("https://example.com/article")
      {:ok, %{url: "https://example.com/article", stored_id: "doc_123", ...}}

  """
  @spec execute(String.t(), opts()) :: {:ok, pipeline_result()} | {:error, {atom(), term()}}
  def execute(url, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    max_retries = Keyword.get(opts, :max_retries, 3)

    Logger.info("[PipelineOrchestrator] Starting pipeline for URL: #{url}")

    result =
      with {:ok, fetch_result} <- execute_stage(:fetch, url, opts, max_retries),
           {:ok, parse_result} <- execute_stage(:parse, fetch_result, opts, max_retries),
           {:ok, summarize_result} <-
             execute_stage(:summarize, parse_result, opts, max_retries),
           {:ok, store_result} <- execute_stage(:store, summarize_result, opts, max_retries) do
        duration = System.monotonic_time(:millisecond) - start_time

        # Emit pipeline complete event
        emit_pipeline_complete(url, duration, store_result)

        {:ok, store_result}
      else
        {:error, {stage, reason}} = error ->
          duration = System.monotonic_time(:millisecond) - start_time

          Logger.error(
            "[PipelineOrchestrator] Pipeline failed at stage #{stage}: #{inspect(reason)}"
          )

          # Emit pipeline failed event
          emit_pipeline_failed(url, stage, reason, duration)

          error
      end

    result
  end

  # Private Functions

  @spec execute_stage(atom(), term(), opts(), non_neg_integer()) ::
          {:ok, term()} | {:error, {atom(), term()}}
  defp execute_stage(stage, input, opts, retries_left) do
    start_time = System.monotonic_time(:millisecond)

    Logger.debug("[PipelineOrchestrator] Executing stage: #{stage}")

    result =
      try do
        case stage do
          :fetch -> Fetch.execute(input, opts)
          :parse -> Parse.execute(input, opts)
          :summarize -> Summarize.execute(input, opts)
          :store -> Store.execute(input, opts)
        end
      rescue
        error ->
          {:error, {stage, {:exception, error, __STACKTRACE__}}}
      catch
        kind, value ->
          {:error, {stage, {:caught, kind, value}}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, stage_result} ->
        # Emit stage complete event
        emit_stage_complete(stage, duration, byte_size(inspect(stage_result)))

        Logger.info(
          "[PipelineOrchestrator] Stage #{stage} completed in #{duration}ms"
        )

        {:ok, stage_result}

      {:error, _reason} when retries_left > 0 ->
        # Retry with exponential backoff
        backoff_ms = calculate_backoff(retries_left)

        Logger.warning(
          "[PipelineOrchestrator] Stage #{stage} failed, retrying in #{backoff_ms}ms (#{retries_left} retries left)"
        )

        # ARCHER SUPREME BRAVO SQUAD FIX: Non-blocking pipeline retry
        # Use receive/after to enable cancellation of retry delays
        receive do
          {:cancel_stage_retry, reason} ->
            Logger.info("[PipelineOrchestrator] Stage #{stage} retry cancelled: #{inspect(reason)}")
            {:error, :retry_cancelled}
        after
          backoff_ms ->
            execute_stage(stage, input, opts, retries_left - 1)
        end

      {:error, reason} ->
        Logger.error(
          "[PipelineOrchestrator] Stage #{stage} failed after all retries: #{inspect(reason)}"
        )

        {:error, {stage, reason}}
    end
  end

  @spec calculate_backoff(non_neg_integer()) :: non_neg_integer()
  defp calculate_backoff(retries_left) do
    # Exponential backoff: 1s, 2s, 4s, 8s...
    base_delay = 1000
    max_retries = 3
    attempt = max_retries - retries_left + 1
    min(base_delay * :math.pow(2, attempt - 1), 30_000) |> round()
  end

  @spec emit_stage_complete(atom(), non_neg_integer(), non_neg_integer()) :: :ok
  defp emit_stage_complete(stage, duration_ms, data_size_bytes) do
    :telemetry.execute(
      [:crawler, :ingestion, :stage_complete],
      %{
        duration: duration_ms,
        data_size: data_size_bytes
      },
      %{
        stage: stage,
        success: true
      }
    )
  end

  @spec emit_pipeline_complete(String.t(), non_neg_integer(), map()) :: :ok
  defp emit_pipeline_complete(url, duration_ms, result) do
    :telemetry.execute(
      [:crawler, :ingestion, :pipeline_complete],
      %{
        duration: duration_ms,
        result_size: byte_size(inspect(result))
      },
      %{
        url: url,
        stored_id: Map.get(result, :stored_id),
        success: true
      }
    )

    Logger.info(
      "[PipelineOrchestrator] Pipeline completed successfully for #{url} in #{duration_ms}ms"
    )
  end

  @spec emit_pipeline_failed(String.t(), atom(), term(), non_neg_integer()) :: :ok
  defp emit_pipeline_failed(url, stage, reason, duration_ms) do
    :telemetry.execute(
      [:crawler, :ingestion, :pipeline_failed],
      %{
        duration: duration_ms
      },
      %{
        url: url,
        stage: stage,
        reason: inspect(reason),
        success: false
      }
    )
  end
end
