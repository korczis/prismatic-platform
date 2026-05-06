defmodule PrismaticVisitorIntelligence.BroadwayIngest.TelemetryReporter do
  @moduledoc """
  Telemetry reporter for Broadway Ingest pipeline.

  Stub implementation - full telemetry integration planned for future release.
  """

  require Logger

  @doc false
  @spec emit_pipeline_started(keyword()) :: :ok
  def emit_pipeline_started(_opts) do
    Logger.debug("Broadway pipeline started")
    :ok
  end

  @doc false
  @spec emit_pipeline_stopped(atom()) :: :ok
  def emit_pipeline_stopped(_name) do
    Logger.debug("Broadway pipeline stopped")
    :ok
  end

  @doc false
  @spec emit_event_processed(map()) :: :ok
  def emit_event_processed(_event) do
    :ok
  end

  @doc false
  @spec emit_processing_error(map(), term()) :: :ok
  def emit_processing_error(_event, _reason) do
    :ok
  end

  @doc false
  @spec emit_processing_completed(map(), non_neg_integer()) :: :ok
  def emit_processing_completed(_event, _latency_us) do
    :ok
  end

  @doc false
  @spec emit_validation_error(map(), term()) :: :ok
  def emit_validation_error(_event, _errors) do
    :ok
  end

  @doc false
  @spec emit_processing_exception(map(), Exception.t()) :: :ok
  def emit_processing_exception(_event, _exception) do
    :ok
  end

  @doc false
  @spec emit_batch_error(atom(), list(), Exception.t()) :: :ok
  def emit_batch_error(_batcher, _messages, _exception) do
    :ok
  end

  @doc false
  @spec emit_batch_completed(atom(), list(), non_neg_integer()) :: :ok
  def emit_batch_completed(_batcher, _messages, _latency_us) do
    :ok
  end

  @doc false
  @spec get_processing_stats() :: map()
  def get_processing_stats do
    %{events_processed: 0, errors: 0}
  end

  @doc false
  @spec get_performance_metrics() :: map()
  def get_performance_metrics do
    %{avg_latency_ms: 0, throughput_per_sec: 0}
  end

  @doc false
  @spec emit_events_produced(list()) :: :ok
  def emit_events_produced(_events) do
    :ok
  end

  @doc false
  @spec emit_producer_started(map()) :: :ok
  def emit_producer_started(_config) do
    Logger.debug("WebSocket producer started")
    :ok
  end

  @doc false
  @spec emit_event_processing_error(String.t(), map(), term()) :: :ok
  def emit_event_processing_error(_client_id, _event_data, _reason) do
    :ok
  end

  @doc false
  @spec emit_client_connected(String.t(), map()) :: :ok
  def emit_client_connected(_client_id, _client_info) do
    Logger.debug("Client connected")
    :ok
  end

  @doc false
  @spec emit_client_disconnected(String.t(), term()) :: :ok
  def emit_client_disconnected(_client_id, _reason) do
    Logger.debug("Client disconnected")
    :ok
  end

  @doc false
  @spec emit_rate_limit_exceeded(String.t()) :: :ok
  def emit_rate_limit_exceeded(_client_id) do
    :ok
  end

  @doc false
  @spec emit_stale_connections_cleaned(non_neg_integer()) :: :ok
  def emit_stale_connections_cleaned(_count) do
    :ok
  end

  @doc false
  @spec emit_acknowledgment_failures(list()) :: :ok
  def emit_acknowledgment_failures(_failed) do
    :ok
  end
end
