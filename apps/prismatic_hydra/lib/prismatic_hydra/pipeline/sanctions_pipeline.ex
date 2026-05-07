defmodule PrismaticHydra.Pipeline.SanctionsPipeline do
  @moduledoc """
  Broadway pipeline for Sanctions/Compliance OSINT adapter execution.

  Processes 6 sanctions and compliance adapters (EU Sanctions, OFAC SDN,
  UN Sanctions, plus EU/UK/US compliance sources) with highest priority
  scheduling: 12-hour polling intervals, 20 RPM rate limit, priority 1,
  3 max concurrent requests.

  ## Architecture

      Producer (schedule-driven) -> Processor (adapter invocation)
                                       -> Batcher :entity (group by entity)
                                       -> Batcher :alert (high-priority changes)
                                       -> Batcher :monitoring (telemetry)

  ## Sanctions-Specific Features

  - Highest priority (1) in the scheduling system
  - Additional :alert batcher for immediate notification of sanctions changes
  - Stricter error handling -- sanctions data changes are critical
  - Lower concurrency to respect rate limits of government APIs

  ## Configuration

  - Processors: 3 concurrent (matches max_concurrent from Policy)
  - Alert batcher: immediate delivery for sanctions changes
  - Conservative batch sizes due to data sensitivity
  """

  use Broadway

  alias Broadway.Message
  alias PrismaticHydra.Emit.EventBus
  alias PrismaticHydra.Pipeline.Processor

  require Logger

  @pipeline_name :hydra_sanctions_pipeline

  @alert_classifications [:new, :modified, :removed]

  # -- Public API --

  @doc """
  Starts the Sanctions pipeline.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    producer_module = Keyword.get(opts, :producer_module, PrismaticHydra.Pipeline.Producer)

    # Sanctions pipeline covers :sanctions, :eu, :uk, :us categories
    Broadway.start_link(__MODULE__,
      name: @pipeline_name,
      producer: [
        module: {producer_module, [category_filter: nil] ++ opts},
        concurrency: 1
      ],
      processors: [
        default: [
          concurrency: Keyword.get(opts, :processors, 3),
          max_demand: 3
        ]
      ],
      batchers: [
        entity: [
          concurrency: 1,
          batch_size: Keyword.get(opts, :batch_size, 10),
          batch_timeout: :timer.seconds(10)
        ],
        alert: [
          concurrency: 1,
          batch_size: 5,
          batch_timeout: :timer.seconds(5)
        ],
        monitoring: [
          concurrency: 1,
          batch_size: 20,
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
    # Filter: only process sanctions-related categories
    category = Map.get(message.data, :category)

    if category in [:sanctions, :eu, :uk, :us] do
      process_sanctions_message(message)
    else
      Message.failed(message, {:wrong_category, category})
    end
  end

  @impl true
  @spec handle_batch(atom(), [Message.t()], term(), term()) :: [Message.t()]
  def handle_batch(:entity, messages, batch_info, _context) do
    batch_size = length(messages)
    Logger.info("[SanctionsPipeline] Entity batch: #{batch_size} results")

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

  def handle_batch(:alert, messages, _batch_info, _context) do
    batch_size = length(messages)
    Logger.info("[SanctionsPipeline] ALERT batch: #{batch_size} sanctions changes detected")

    # Alert batch contains only new/modified/removed sanctions data
    results = Enum.map(messages, & &1.data)

    Enum.each(results, fn result ->
      EventBus.emit_change(%{
        adapter_key: Map.get(result, :adapter_key, "unknown"),
        entity_key: Map.get(result, :entity_key, "unknown"),
        classification: Map.get(result, :classification, :unknown),
        data: Map.get(result, :data),
        alert: true,
        priority: :critical
      })
    end)

    emit_telemetry(:alert_batch_processed, %{
      batch_size: batch_size,
      classifications:
        results
        |> Enum.group_by(fn r -> Map.get(r, :classification) end)
        |> Map.new(fn {k, v} -> {k, length(v)} end)
    })

    messages
  end

  def handle_batch(:monitoring, messages, _batch_info, _context) do
    batch_size = length(messages)
    results = Enum.map(messages, & &1.data)

    classifications =
      results
      |> Enum.group_by(fn r -> Map.get(r, :classification, :unknown) end)
      |> Map.new(fn {k, v} -> {k, length(v)} end)

    emit_telemetry(:monitoring_batch, %{
      pipeline: :sanctions,
      batch_size: batch_size,
      classifications: classifications
    })

    messages
  end

  @impl true
  @spec handle_failed([Message.t()], term()) :: [Message.t()]
  def handle_failed(messages, _context) do
    failed_count = length(messages)
    Logger.warning("[SanctionsPipeline] #{failed_count} messages failed")

    Enum.each(messages, fn msg ->
      emit_telemetry(:message_failed, %{
        pipeline: :sanctions,
        reason: msg.status,
        adapter_key: get_in_data(msg, :adapter_key)
      })
    end)

    messages
  end

  # -- Private Functions --

  @spec process_sanctions_message(Message.t()) :: Message.t()
  defp process_sanctions_message(message) do
    start_time = System.monotonic_time(:millisecond)

    case Processor.process(message.data) do
      {:ok, result} ->
        duration = System.monotonic_time(:millisecond) - start_time
        classification = Map.get(result, :classification)

        enriched_result =
          Map.merge(result, %{
            pipeline: :sanctions,
            processed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            processing_duration_ms: duration
          })

        batcher = determine_batcher(classification)

        message
        |> Message.update_data(fn _ -> enriched_result end)
        |> Message.put_batcher(batcher)

      {:error, :circuit_open} ->
        Message.failed(message, :circuit_open)

      {:error, :dead_lettered, dl_id} ->
        Logger.warning("[SanctionsPipeline] Message dead-lettered: #{dl_id}")
        Message.failed(message, {:dead_lettered, dl_id})

      {:error, :adapter_error, reason} ->
        Message.failed(message, {:adapter_error, reason})
    end
  end

  @spec determine_batcher(atom()) :: atom()
  defp determine_batcher(classification) when classification in @alert_classifications do
    :alert
  end

  defp determine_batcher(_classification), do: :entity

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
      [:prismatic_hydra, :sanctions_pipeline, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
