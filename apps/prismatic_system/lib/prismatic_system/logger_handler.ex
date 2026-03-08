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

  alias PrismaticSystem.EventRouter

  @doc """
  Erlang :logger handler callback. Called for each log event.
  """
  @spec log(:logger.log_event(), :logger.handler_config()) :: :ok
  def log(%{level: level, msg: msg, meta: meta}, _config) do
    message = format_message(msg)

    event =
      {level, self(),
       {Logger, message, NaiveDateTime.utc_now() |> NaiveDateTime.to_erl(), Map.to_list(meta)}}

    EventRouter.route_logger(event)
    :ok
  rescue
    _ -> :ok
  end

  @doc """
  Called when the handler is added via :logger.add_handler/3.
  """
  @spec adding_handler(:logger.handler_config()) :: {:ok, :logger.handler_config()}
  def adding_handler(config) do
    {:ok, config}
  end

  @doc """
  Called when the handler is removed.
  """
  @spec removing_handler(:logger.handler_config()) :: :ok
  def removing_handler(_config) do
    :ok
  end

  defp format_message({:string, msg}), do: IO.iodata_to_binary(msg)
  defp format_message({:report, report}), do: inspect(report)
  defp format_message(msg) when is_binary(msg), do: msg
  defp format_message(msg), do: inspect(msg)
end
