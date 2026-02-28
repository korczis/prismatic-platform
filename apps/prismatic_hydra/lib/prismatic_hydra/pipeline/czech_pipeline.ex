defmodule PrismaticHydra.Pipeline.CzechPipeline do
  @moduledoc """
  Broadway pipeline for Czech OSINT adapter execution.

  Processes 34 Czech adapters (ARES, Justice, CEDR, CNB, etc.) with
  category-specific scheduling: 6-hour polling intervals, 60 RPM rate limit,
  priority 2, 5 max concurrent requests.

  ## Architecture

      Producer (schedule-driven) -> Processor (adapter invocation)
                                       -> Batcher :entity (group by entity)
                                       -> Batcher :monitoring (telemetry)

  ## Configuration

  - Processors: 5 concurrent (matches max_concurrent from Policy)
  - Entity batcher: groups results by entity for efficient downstream processing
  - Monitoring batcher: aggregates telemetry for operational visibility
  """

  use Broadway

  alias Broadway.Message
  alias PrismaticHydra.Pipeline.Processor

  require Logger

  @pipeline_name :hydra_czech_pipeline

  # -- Public API --

  @doc """
  Starts the Czech pipeline.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    producer_module = Keyword.get(opts, :producer_module, PrismaticHydra.Pipeline.Producer)

    Broadway.start_link(__MODULE__,
      name: @pipeline_name,
      producer: [
        module: {producer_module, [category_filter: :czech] ++ opts},
        concurrency: 1
      ],
      processors: [
        default: [
          concurrency: Keyword.get(opts, :processors, 5),
          max_demand: 5
        ]
      ],
      batchers: [
        entity: [
          concurrency: 2,
          batch_size: Keyword.get(opts, :batch_size, 20),
          batch_timeout: :timer.seconds(10)
        ],
        monitoring: [
          concurrency: 1,
          batch_size: 50,
          batch_timeout: :timer.seconds(30)
        ]
      ]
    )
  end

  @doc """
  Returns the pipeline name for external reference.
  """
  @spec pipeline_name() :: atom()
  def pipeline_name, do: @pipeline_name

  # -- Broadway Callbacks --

  @impl true
  @spec handle_message(atom(), Message.t(), term()) :: Message.t()
  def handle_message(_processor_name, message, _context) do
    start_time = System.monotonic_time(:millisecond)

    case Processor.process(message.data) do
      {:ok, result} ->
        duration = System.monotonic_time(:millisecond) - start_time

        enriched_result =
          Map.merge(result, %{
            pipeline: :czech,
            processed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            processing_duration_ms: duration
          })

        message
        |> Message.update_data(fn _ -> enriched_result end)
        |> Message.put_batcher(:entity)

      {:error, :circuit_open} ->
        Message.failed(message, :circuit_open)

      {:error, :dead_lettered, dl_id} ->
        Logger.warning("[CzechPipeline] Message dead-lettered: #{dl_id}")
        Message.failed(message, {:dead_lettered, dl_id})

      {:error, :adapter_error, reason} ->
        Message.failed(message, {:adapter_error, reason})
    end
  end

  @impl true
  @spec handle_batch(atom(), [Message.t()], term(), term()) :: [Message.t()]
  def handle_batch(:entity, messages, batch_info, _context) do
    batch_size = length(messages)
    Logger.info("[CzechPipeline] Entity batch: #{batch_size} results")

    # Group results by entity for downstream processing
    results = Enum.map(messages, & &1.data)

    by_entity =
      Enum.group_by(results, fn r -> Map.get(r, :entity_key, "unknown") end)

    entity_count = map_size(by_entity)

    emit_telemetry(:entity_batch_processed, %{
      batch_size: batch_size,
      entity_count: entity_count,
      batch_key: batch_info.batch_key
    })

    messages
  end

  def handle_batch(:monitoring, messages, _batch_info, _context) do
    batch_size = length(messages)
    results = Enum.map(messages, & &1.data)

    # Aggregate monitoring metrics
    classifications =
      results
      |> Enum.group_by(fn r -> Map.get(r, :classification, :unknown) end)
      |> Map.new(fn {k, v} -> {k, length(v)} end)

    avg_duration =
      case results do
        [] ->
          0

        list ->
          total = Enum.sum(Enum.map(list, fn r -> Map.get(r, :duration_ms, 0) end))
          div(total, length(list))
      end

    emit_telemetry(:monitoring_batch, %{
      pipeline: :czech,
      batch_size: batch_size,
      classifications: classifications,
      avg_duration_ms: avg_duration
    })

    messages
  end

  @impl true
  @spec handle_failed([Message.t()], term()) :: [Message.t()]
  def handle_failed(messages, _context) do
    failed_count = length(messages)
    Logger.warning("[CzechPipeline] #{failed_count} messages failed")

    Enum.each(messages, fn msg ->
      status = msg.status

      emit_telemetry(:message_failed, %{
        pipeline: :czech,
        reason: status,
        adapter_key: get_in_data(msg, :adapter_key)
      })
    end)

    messages
  end

  # -- Private Functions --

  @spec get_in_data(Message.t(), atom()) :: term()
  defp get_in_data(message, key) do
    case message.data do
      data when is_map(data) -> Map.get(data, key)
      _ -> nil
    end
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :czech_pipeline, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
