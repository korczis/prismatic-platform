defmodule PrismaticClaude.Mendel.TelemetryHandler do
  @moduledoc """
  Telemetry handler for Mendel A/B testing events.

  Attaches handlers for:
  - [:mendel, :plan, :created]
  - [:mendel, :run, :finished]
  - [:mendel, :eval, :completed]
  """
  require Logger

  @doc """
  Attaches telemetry handlers for Mendel events.
  Call this once during application startup.
  """
  def attach! do
    if Code.ensure_loaded?(:telemetry) do
      :telemetry.attach_many(
        "mendel-ab",
        [
          [:mendel, :plan, :created],
          [:mendel, :run, :finished],
          [:mendel, :eval, :completed]
        ],
        &__MODULE__.handle/4,
        %{}
      )
    else
      Logger.warning("Telemetry not available, skipping Mendel handler attachment")
      :ok
    end
  end

  @doc false
  @spec handle(term(), term(), term(), term(), term(), term()) :: term()
  def handle([:mendel, :plan, :created], _measurements, meta, _config) do
    Logger.info("Mendel plan created run_id=#{meta.run_id}")
  end

  @spec handle(term(), term(), term(), term(), term(), term()) :: term()
  def handle([:mendel, :run, :finished], measurements, meta, _config) do
    Logger.info(
      "Mendel run finished run_id=#{meta.run_id} cohort=#{meta.cohort} ok=#{measurements.ok}"
    )
  end

  @spec handle(term(), term(), term(), term(), term(), term()) :: term()
  def handle([:mendel, :eval, :completed], _measurements, meta, _config) do
    Logger.info("Mendel eval completed run_id=#{meta.run_id} eval=#{inspect(meta.eval)}")
  end
end
