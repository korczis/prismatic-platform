defmodule PrismaticSystem.LoggerHandler do
  @moduledoc """
  Custom Logger handler for capturing all log events in the Prismatic System.

  This handler implements the `:gen_event` behavior and captures all Logger
  events, forwarding them to the EventRouter for processing. It's designed
  to be extremely lightweight and reliable.

  The handler captures:
  - Standard log messages (debug, info, warn, error)
  - Crash reports
  - Supervisor reports
  - SASL reports
  - Progress reports

  All events are forwarded to PrismaticSystem.EventRouter for routing to
  appropriate handlers (streaming, persistence, classification).
  """

  @behaviour :gen_event

  alias PrismaticSystem.EventRouter

  # gen_event callbacks

  @doc false
  def init(config) do
    {:ok, config}
  end

  @doc false
  def handle_event({_level, _gl, {Logger, _msg, _ts, _metadata}} = event, state) do
    # Forward Logger events to EventRouter
    EventRouter.route_logger(event)
    {:ok, state}
  end

  @doc false
  def handle_event({:report, %{label: {:supervisor, _}, report: report}}, state) do
    # Handle supervisor reports
    EventRouter.route_supervisor(report)
    {:ok, state}
  end

  @doc false
  def handle_event({:report, %{label: {:crash_report, _}, report: report}}, state) do
    # Handle crash reports
    EventRouter.route_crash(report)
    {:ok, state}
  end

  @doc false
  def handle_event({:report, %{label: {:error_report, _}, report: report}}, state) do
    # Handle error reports as SASL reports
    EventRouter.route_sasl(report)
    {:ok, state}
  end

  @doc false
  def handle_event({:report, %{label: {:info_report, _}, report: report}}, state) do
    # Handle info reports as SASL reports
    EventRouter.route_sasl(report)
    {:ok, state}
  end

  @doc false
  def handle_event({:report, %{label: {:progress, _}, report: _report}}, state) do
    # Ignore progress reports to avoid noise
    {:ok, state}
  end

  @doc false
  def handle_event(event, state) do
    # Forward unknown events to EventRouter for normalization
    EventRouter.route(event)
    {:ok, state}
  end

  @doc false
  def handle_call(_request, state) do
    {:ok, :ok, state}
  end

  @doc false
  def handle_info(_info, state) do
    {:ok, state}
  end

  @doc false
  def terminate(_reason, _state) do
    :ok
  end

  @doc false
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end
end
