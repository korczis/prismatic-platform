defmodule PrismaticCrawler.ExtractionJob do
  @moduledoc """
  Coordinated extraction job for web scraping with LLM integration.

  Orchestrates the complete extraction pipeline:
  1. **HTML fetching** - Retrieve HTML content
  2. **LLM extraction** - Intelligent data extraction
  3. **Validation** - Data quality checks
  4. **Storage** - Persist results
  5. **Telemetry** - Track performance

  ## Architecture

  ```
  URL → Fetch HTML → LLM Extract → Validate → Store
                ↓            ↓           ↓        ↓
            Telemetry    Telemetry  Telemetry Telemetry
  ```

  ## Usage

      # Define extraction job
      job = %ExtractionJob{
        url: "https://ares.gov.cz/company/12345678",
        schema: %{
          company_name: "Extract company name",
          ico: "Extract IČO",
          address: "Extract address"
        },
        css_rules: %{
          company_name: ".company-name",
          ico: ".company-ico"
        },
        extraction_mode: :hybrid,
        validate: true,
        store: true
      }

      {:ok, result} = ExtractionJob.execute(job)

  ## Result Format

      {:ok, %{
        url: "https://ares.gov.cz/company/12345678",
        data: %{
          company_name: "ACME Corp s.r.o.",
          ico: "12345678",
          address: "Praha 1"
        },
        extraction: %{
          method: :hybrid,
          confidence: 0.92,
          fallback_used: false
        },
        validation: %{
          completeness: 1.0,
          consistency: 0.95,
          fields_enriched: []
        },
        performance: %{
          fetch_ms: 234,
          extract_ms: 1456,
          validate_ms: 892,
          total_ms: 2582
        },
        stored_at: ~U[2025-01-01 12:00:00Z]
      }}
  """

  require Logger

  alias PrismaticCrawler.{HttpClient, LLMExtractor, LLMValidator}
  alias PrismaticStorage

  defstruct [
    :url,
    :schema,
    :css_rules,
    :extraction_mode,
    :validate,
    :store,
    :storage_key,
    :metadata
  ]

  @type t :: %__MODULE__{
          url: String.t(),
          schema: map(),
          css_rules: map(),
          extraction_mode: LLMExtractor.extraction_mode(),
          validate: boolean(),
          store: boolean(),
          storage_key: String.t() | nil,
          metadata: map()
        }

  @type execution_result :: %{
          url: String.t(),
          data: map(),
          extraction: map(),
          validation: map() | nil,
          performance: map(),
          stored_at: DateTime.t() | nil
        }

  @doc """
  Execute an extraction job.

  Performs the complete extraction pipeline with telemetry tracking.

  ## Parameters

  - `job` - Extraction job struct with configuration

  ## Returns

  - `{:ok, result}` - Extraction successful
  - `{:error, reason}` - Extraction failed

  ## Examples

      iex> job = %ExtractionJob{
      ...>   url: "https://example.com",
      ...>   schema: %{title: "Extract page title"},
      ...>   extraction_mode: :semantic
      ...> }
      iex> ExtractionJob.execute(job)
      {:ok, %{data: %{title: "Example"}, ...}}
  """
  @spec execute(t()) :: {:ok, execution_result()} | {:error, term()}
  def execute(%__MODULE__{} = job) do
    job_start = System.monotonic_time(:millisecond)

    # Telemetry: Job start
    :telemetry.execute(
      [:prismatic_crawler, :extraction_job, :start],
      %{timestamp: System.system_time(:millisecond)},
      %{url: job.url, mode: job.extraction_mode}
    )

    result =
      with {:ok, html, fetch_time} <- fetch_html(job.url),
           {:ok, extraction_result, extract_time} <-
             extract_data(html, job.schema, job.css_rules, job.extraction_mode),
           {:ok, validation_result, validate_time} <- validate_data(extraction_result, job),
           {:ok, storage_time, stored_at} <- store_data(validation_result, job) do
        # Calculate total time
        total_time = System.monotonic_time(:millisecond) - job_start

        execution_result = %{
          url: job.url,
          data: validation_result.validated_data,
          extraction: %{
            method: extraction_result.method,
            confidence: extraction_result.confidence,
            fallback_used: extraction_result.fallback_used,
            tokens_used: extraction_result.llm_tokens_used
          },
          validation:
            if job.validate do
              %{
                completeness: validation_result.validation_report.completeness,
                consistency: validation_result.validation_report.consistency,
                confidence: validation_result.validation_report.confidence,
                fields_enriched: validation_result.validation_report.fields_enriched,
                anomalies: validation_result.validation_report.anomalies
              }
            else
              nil
            end,
          performance: %{
            fetch_ms: fetch_time,
            extract_ms: extract_time,
            validate_ms: validate_time,
            store_ms: storage_time,
            total_ms: total_time
          },
          stored_at: stored_at,
          metadata: job.metadata || %{}
        }

        # Telemetry: Job success
        :telemetry.execute(
          [:prismatic_crawler, :extraction_job, :stop],
          %{
            duration: total_time,
            confidence: execution_result.extraction.confidence
          },
          %{
            url: job.url,
            method: execution_result.extraction.method,
            stored: job.store
          }
        )

        {:ok, execution_result}
      else
        {:error, reason} = error ->
          total_time = System.monotonic_time(:millisecond) - job_start

          # Telemetry: Job error
          :telemetry.execute(
            [:prismatic_crawler, :extraction_job, :exception],
            %{duration: total_time},
            %{url: job.url, error: inspect(reason)}
          )

          error
      end

    result
  end

  @doc """
  Execute extraction job asynchronously.

  Returns immediately with a task reference.

  ## Examples

      iex> job = %ExtractionJob{url: "https://example.com", ...}
      iex> task = ExtractionJob.execute_async(job)
      iex> result = Task.await(task, 60_000)
  """
  @spec execute_async(t()) :: Task.t()
  def execute_async(%__MODULE__{} = job) do
    Task.async(fn -> execute(job) end)
  end

  @doc """
  Execute multiple extraction jobs in parallel.

  ## Parameters

  - `jobs` - List of extraction jobs
  - `opts` - Options:
    - `:max_concurrency` - Maximum parallel jobs (default: 5)
    - `:timeout` - Timeout per job in milliseconds (default: 60000)

  ## Returns

  - `{:ok, results}` - List of results (including errors)

  ## Examples

      iex> jobs = [job1, job2, job3]
      iex> {:ok, results} = ExtractionJob.execute_batch(jobs)
  """
  @spec execute_batch(list(t()), keyword()) :: {:ok, list(execution_result() | {:error, term()})}
  def execute_batch(jobs, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 5)
    timeout = Keyword.get(opts, :timeout, 60_000)

    results =
      jobs
      |> Task.async_stream(&execute/1, max_concurrency: max_concurrency, timeout: timeout)
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, {:task_exit, reason}}
      end)

    {:ok, results}
  end

  # Private Functions

  # Fetch HTML content
  defp fetch_html(url) do
    start_time = System.monotonic_time(:millisecond)

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html}} ->
        duration = System.monotonic_time(:millisecond) - start_time
        {:ok, html, duration}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, {:fetch_failed, reason}}
    end
  end

  # Extract data using LLM
  defp extract_data(html, schema, css_rules, extraction_mode) do
    start_time = System.monotonic_time(:millisecond)

    opts = [
      mode: extraction_mode,
      css_rules: css_rules,
      enable_fallback: true
    ]

    case LLMExtractor.extract_with_llm(html, schema, opts) do
      {:ok, result} ->
        duration = System.monotonic_time(:millisecond) - start_time
        {:ok, result, duration}

      {:error, reason} ->
        {:error, {:extraction_failed, reason}}
    end
  end

  # Validate extracted data
  defp validate_data(extraction_result, job) do
    start_time = System.monotonic_time(:millisecond)

    if job.validate do
      case LLMValidator.validate_and_enrich(
             extraction_result.data,
             job.schema,
             enable_enrichment: true
           ) do
        {:ok, validation_result} ->
          duration = System.monotonic_time(:millisecond) - start_time
          {:ok, validation_result, duration}

        {:error, reason} ->
          {:error, {:validation_failed, reason}}
      end
    else
      # Skip validation, create dummy result
      duration = System.monotonic_time(:millisecond) - start_time

      validation_result = %{
        validated_data: extraction_result.data,
        validation_report: %{
          completeness: 1.0,
          consistency: 1.0,
          confidence: extraction_result.confidence,
          fields_enriched: [],
          anomalies: []
        },
        field_confidence: %{}
      }

      {:ok, validation_result, duration}
    end
  end

  # Store extracted data
  defp store_data(validation_result, job) do
    start_time = System.monotonic_time(:millisecond)

    if job.store do
      storage_key = job.storage_key || generate_storage_key(job.url)

      storage_data = %{
        data: validation_result.validated_data,
        validation_report: validation_result.validation_report,
        field_confidence: validation_result.field_confidence,
        extracted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        source_url: job.url,
        metadata: job.metadata || %{}
      }

      case PrismaticStorage.put(:database, storage_key, storage_data) do
        {:ok, _} ->
          duration = System.monotonic_time(:millisecond) - start_time
          {:ok, duration, DateTime.utc_now() |> DateTime.truncate(:second)}

        {:error, reason} ->
          Logger.error("Failed to store extracted data: #{inspect(reason)}")
          {:error, {:storage_failed, reason}}
      end
    else
      # Skip storage
      duration = System.monotonic_time(:millisecond) - start_time
      {:ok, duration, nil}
    end
  end

  # Generate storage key from URL
  defp generate_storage_key(url) do
    hash =
      :crypto.hash(:sha256, url)
      |> Base.encode16(case: :lower)
      |> String.slice(0, 16)

    "extraction:#{hash}"
  end
end
