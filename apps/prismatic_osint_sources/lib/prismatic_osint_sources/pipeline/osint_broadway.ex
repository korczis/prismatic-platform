defmodule PrismaticOsintSources.Pipeline.OsintBroadway do
  @moduledoc """
  Broadway pipeline for OSINT data processing.

  Applies patterns from visitor intelligence pipeline for:
  - Stream processing with intelligent backpressure
  - Multi-stage enrichment
  - Batch processing optimization
  - Error handling and retry logic

  ## Architecture

  ```
  Producer → Processors → Batchers → Storage
     ↓          ↓           ↓
  Raw Data → Validation → Enrichment → Database
  ```

  ## Pattern Source
  Adapted from PrismaticVisitorIntelligence.Pipeline.VisitorBroadway
  ARCHER SUPREME Evolution - COSMIC CLEARANCE patterns
  """

  use Broadway
  require Logger

  alias PrismaticOsintSources.{
    Enrichment,
    Storage,
    Validation
  }

  @producer_concurrency 2
  @processor_concurrency 10
  @batcher_concurrency 4
  @batch_size 50
  @batch_timeout 1000

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.start_link([])
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.start_link([])
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.start_link([])
    result
  """
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    producer_opts = Keyword.get(opts, :producer_opts, [])

    Broadway.start_link(__MODULE__,
      name: name,
      producer: [
        module: {Broadway.DummyProducer, producer_opts},
        concurrency: @producer_concurrency,
        rate_limiting: [
          allowed_messages: 10_000,
          interval: 1_000
        ]
      ],
      processors: [
        default: [
          concurrency: @processor_concurrency,
          max_demand: 20,
          min_demand: 5
        ]
      ],
      batchers: [
        enrichment: [
          concurrency: @batcher_concurrency,
          batch_size: @batch_size,
          batch_timeout: @batch_timeout
        ],
        storage: [
          concurrency: 2,
          batch_size: 100,
          batch_timeout: 2000
        ]
      ],
      context: %{
        enrichment_client: Keyword.get(opts, :enrichment_client),
        storage_adapter: Keyword.get(opts, :storage_adapter)
      }
    )
  end

  @impl true
  @spec handle_message(atom(), String.t(), String.t()) :: term()
  @doc """
  Handles message given message and given  context.

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_message(:value, arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_message(:value, arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_message(:value, arg_3, arg_3)
    result
  """
  def handle_message(:default, message, _context) do
    Logger.debug("Processing OSINT message: #{inspect(message.data)}")

    message
    |> Broadway.Message.update_data(&process_osint_data/1)
    |> assign_batcher()
    |> handle_backpressure()
  rescue
    error ->
      Logger.error("Failed to process OSINT message: #{inspect(error)}")
      Broadway.Message.failed(message, inspect(error))
  end

  @impl true
  @spec handle_batch(atom(), String.t(), term(), String.t()) :: term()
  @doc """
  Handles batch given messages and given  batch info and given context.

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_batch(:value, arg_1, arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_batch(:value, arg_2, arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_batch(:value, arg_3, arg_3, arg_3)
    result
  """
  def handle_batch(:enrichment, messages, _batch_info, context) do
    Logger.info("Enriching batch of #{length(messages)} OSINT items")

    enriched_messages =
      messages
      |> Enum.map(&extract_data/1)
      |> Enrichment.batch_enrich(context.enrichment_client)
      |> Enum.zip(messages)
      |> Enum.map(fn {enriched_data, message} ->
        Broadway.Message.update_data(message, fn _ -> enriched_data end)
        |> Broadway.Message.put_batcher(:storage)
      end)

    enriched_messages
  end

  @impl true
  def handle_batch(:storage, messages, _batch_info, context) do
    Logger.info("Storing batch of #{length(messages)} enriched OSINT items")

    data_items = Enum.map(messages, &extract_data/1)

    case Storage.batch_insert(data_items, context.storage_adapter) do
      {:ok, _results} ->
        Logger.info("Successfully stored #{length(messages)} OSINT items")
        messages

      {:error, reason} ->
        Logger.error("Failed to store OSINT batch: #{inspect(reason)}")
        Enum.map(messages, &Broadway.Message.failed(&1, inspect(reason)))
    end
  end

  @impl true
  @spec handle_failed(String.t(), String.t()) :: term()
  @doc """
  Handles failed given messages and given  context.

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_failed(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_failed(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Pipeline.OsintBroadway.handle_failed(arg_3, arg_3)
    result
  """
  def handle_failed(messages, _context) do
    Logger.error("Failed to process #{length(messages)} OSINT messages")

    Enum.each(messages, fn message ->
      Logger.error("""
      Failed OSINT message:
      Data: #{inspect(message.data)}
      Error: #{inspect(message.status)}
      """)
    end)

    messages
  end

  # Private functions

  defp process_osint_data(data) do
    data
    |> Validation.validate_osint_data()
    |> extract_entities()
    |> classify_source()
    |> assess_credibility()
    |> add_metadata()
  end

  defp extract_entities(data) do
    Map.put(data, :entities, %{
      emails: extract_emails(data),
      domains: extract_domains(data),
      ips: extract_ips(data),
      social_handles: extract_social_handles(data)
    })
  end

  defp classify_source(data) do
    source_type = determine_source_type(data)
    Map.put(data, :source_classification, source_type)
  end

  defp assess_credibility(data) do
    credibility_score = calculate_credibility(data)
    Map.put(data, :credibility_score, credibility_score)
  end

  defp add_metadata(data) do
    Map.merge(data, %{
      processed_at: DateTime.utc_now(),
      pipeline_version: "1.0.0",
      processor_id: self() |> :erlang.pid_to_list() |> to_string()
    })
  end

  defp assign_batcher(message) do
    if requires_enrichment?(message.data) do
      Broadway.Message.put_batcher(message, :enrichment)
    else
      Broadway.Message.put_batcher(message, :storage)
    end
  end

  defp handle_backpressure(message) do
    case check_downstream_capacity() do
      :ok ->
        message

      :throttle ->
        # Non-blocking alternative using send_after
        delay = calculate_backoff()
        Process.send_after(self(), {:process_delayed, message}, delay)
        message

      :overload ->
        Broadway.Message.failed(message, "System overload")
    end
  end

  defp requires_enrichment?(data) do
    # Determine if data needs external enrichment
    is_nil(Map.get(data, :enriched)) || Map.get(data, :enrichment_required) == true
  end

  defp check_downstream_capacity do
    # Check system metrics for capacity
    case :ets.lookup(:system_metrics, :capacity) do
      [{:capacity, level}] when level > 0.9 -> :overload
      [{:capacity, level}] when level > 0.7 -> :throttle
      _ -> :ok
    end
  end

  defp calculate_backoff do
    # Exponential backoff calculation
    base = 100
    jitter = :rand.uniform(50)
    base + jitter
  end

  defp extract_data(%Broadway.Message{data: data}), do: data

  # Entity extraction helpers
  defp extract_emails(data) do
    text = Map.get(data, :content, "")

    Regex.scan(~r/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_domains(data) do
    text = Map.get(data, :content, "")

    Regex.scan(~r/(?:https?:\/\/)?(?:www\.)?([a-zA-Z0-9-]+\.[a-zA-Z]{2,})/, text)
    |> Enum.map(&List.last/1)
    |> Enum.uniq()
  end

  defp extract_ips(data) do
    text = Map.get(data, :content, "")

    Regex.scan(~r/\b(?:[0-9]{1,3}\.){3}[0-9]{1,3}\b/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_social_handles(data) do
    text = Map.get(data, :content, "")

    %{
      twitter: Regex.scan(~r/@[a-zA-Z0-9_]{1,15}/, text) |> Enum.map(&List.first/1),
      github: Regex.scan(~r/github\.com\/([a-zA-Z0-9-]+)/, text) |> Enum.map(&List.last/1)
    }
  end

  defp determine_source_type(data) do
    source = Map.get(data, :source, "")

    cond do
      source =~ "twitter" -> :social_media
      source =~ "github" -> :code_repository
      source =~ "linkedin" -> :professional_network
      source =~ "news" -> :news_article
      true -> :unknown
    end
  end

  defp calculate_credibility(data) do
    base_score = 0.5

    adjustments = [
      if(Map.get(data, :verified_source), do: 0.2, else: 0),
      if(not Enum.empty?(Map.get(data, :entities, %{}) |> Map.get(:domains, [])),
        do: 0.1,
        else: 0
      ),
      if(Map.get(data, :source_classification) != :unknown, do: 0.1, else: 0),
      if(Map.get(data, :has_references), do: 0.1, else: 0)
    ]

    min(base_score + Enum.sum(adjustments), 1.0)
  end
end
