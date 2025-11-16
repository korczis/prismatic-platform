defmodule PrismaticWeb.Telemetry.ErrorMetrics do
  @moduledoc """
  Telemetry event handlers for tracking 404 and 500 error rates.
  Emits metrics for dashboarding and Prometheus export.
  """

  require Logger

  @spec attach_handlers() :: term()
  def attach_handlers do
    :telemetry.attach_many(
      "prismatic-error-metrics",
      [
        [:prismatic_web, :router, :not_found],
        [:phoenix, :endpoint, :error_rendered]
      ],
      &__MODULE__.handle_event/4,
      nil
    )
  end

  @spec handle_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :router, :not_found], _measurements, metadata, _config) do
    Logger.info("[Telemetry] 404 error tracked", metadata)

    :telemetry.execute(
      [:prismatic_web, :errors, :not_found],
      %{count: 1},
      metadata
    )
  end

  @spec handle_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:phoenix, :endpoint, :error_rendered], %{status: 500}, metadata, _config) do
    Logger.info("[Telemetry] 500 error tracked", metadata)

    :telemetry.execute(
      [:prismatic_web, :errors, :internal_server_error],
      %{count: 1},
      metadata
    )
  end

  def handle_event(_event, _measurements, _metadata, _config), do: :ok
end
