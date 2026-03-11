defmodule PrismaticTalentAcquisition.Telemetry do
  @moduledoc """
  Telemetry handler for PrismaticTalentAcquisition events.

  Handles telemetry events for monitoring, logging, and metrics collection
  across the talent acquisition platform.
  """

  require Logger

  @doc """
  Handle telemetry events.

  ## Parameters
  - `event_name` - Name of the telemetry event
  - `measurements` - Event measurements (duration, count, etc.)
  - `metadata` - Event metadata (context, identifiers, etc.)
  - `config` - Handler configuration

  ## Returns
  - `:ok` - Event handled successfully
  """
  @spec handle_event(list(atom()), map(), map(), map()) :: :ok
  def handle_event(event_name, measurements, metadata, _config) do
    case event_name do
      [:prismatic_talent_acquisition, :candidate, :discovered] ->
        handle_candidate_discovered(measurements, metadata)

      [:prismatic_talent_acquisition, :candidate, :assessed] ->
        handle_candidate_assessed(measurements, metadata)

      [:prismatic_talent_acquisition, :bias, :detected] ->
        handle_bias_detected(measurements, metadata)

      [:prismatic_talent_acquisition, :pipeline, :updated] ->
        handle_pipeline_updated(measurements, metadata)

      [:prismatic_talent_acquisition, :intelligence, :refreshed] ->
        handle_intelligence_refreshed(measurements, metadata)

      _ ->
        Logger.debug("Unhandled telemetry event: #{inspect(event_name)}")
    end

    :ok
  end

  # Private event handlers

  defp handle_candidate_discovered(measurements, metadata) do
    Logger.info("Candidate discovered",
      candidate_id: Map.get(metadata, :candidate_id),
      source: Map.get(metadata, :source),
      discovery_time_ms: Map.get(measurements, :duration)
    )
  end

  defp handle_candidate_assessed(measurements, metadata) do
    Logger.info("Candidate assessed",
      candidate_id: Map.get(metadata, :candidate_id),
      role_id: Map.get(metadata, :role_id),
      score: Map.get(measurements, :score),
      assessment_time_ms: Map.get(measurements, :duration)
    )
  end

  defp handle_bias_detected(measurements, metadata) do
    Logger.warning("Bias detected in assessment",
      type: Map.get(metadata, :bias_type),
      severity: Map.get(measurements, :severity),
      candidate_id: Map.get(metadata, :candidate_id),
      corrective_action: Map.get(metadata, :action)
    )
  end

  defp handle_pipeline_updated(measurements, metadata) do
    Logger.info("Pipeline updated",
      pipeline_id: Map.get(metadata, :pipeline_id),
      stage: Map.get(metadata, :stage),
      candidate_count: Map.get(measurements, :candidate_count),
      update_time_ms: Map.get(measurements, :duration)
    )
  end

  defp handle_intelligence_refreshed(measurements, metadata) do
    Logger.info("Intelligence refreshed",
      source: Map.get(metadata, :source),
      insights_count: Map.get(measurements, :insights_count),
      refresh_time_ms: Map.get(measurements, :duration)
    )
  end
end