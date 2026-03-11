defmodule PrismaticSystem.Events.SystemEvent do
  @moduledoc """
  Unified event structure for all system events in the Prismatic Platform.

  This module provides a consistent schema for events across logging, crashes,
  supervisor reports, and SASL events. All events are normalized to this format
  before processing by the EventRouter.
  """

  @type level :: :debug | :info | :warn | :error | :critical
  @type kind :: :log | :crash | :supervisor | :sasl | :telemetry | :custom
  @type classification ::
          :child_start_failure | :logic_error | :network_error | :resource_exhaustion | :unknown

  @type t :: %__MODULE__{
          # Core identification
          id: String.t(),
          ts: integer(),
          node: node(),

          # Event categorization
          level: level(),
          kind: kind(),
          classification: classification(),

          # Source information
          source: module(),
          pid: pid() | nil,
          function: {atom(), integer()} | nil,

          # Event content
          message: String.t(),
          reason: term(),
          metadata: map(),

          # Processing flags
          should_stream: boolean(),
          should_persist: boolean(),
          should_classify: boolean()
        }

  @enforce_keys [:id, :ts, :level, :kind, :message]
  defstruct [
    # Core identification
    :id,
    :ts,
    :node,

    # Event categorization
    :level,
    :kind,

    # Source information
    :source,
    :pid,
    :function,

    # Event content
    :message,

    # Fields with defaults (must be at the end)
    classification: :unknown,
    reason: nil,
    metadata: %{},
    should_stream: true,
    should_persist: false,
    should_classify: false
  ]

  @doc """
  Creates a new SystemEvent from a Logger event.

  Expects a Logger event tuple in the format `{level, gl, {Logger, message, timestamp, metadata}}`.
  """
  @spec from_logger(tuple()) :: t()
  def from_logger({level, _gl, {Logger, msg, ts, metadata}}) do
    %__MODULE__{
      id: generate_id(),
      ts: system_time_to_milliseconds(ts),
      node: Node.self(),
      level: level,
      kind: :log,
      source: Map.get(metadata, :module),
      pid: Map.get(metadata, :pid),
      function: Map.get(metadata, :function),
      message: format_message(msg),
      metadata: metadata,
      should_stream: should_stream_level?(level),
      should_persist: should_persist_level?(level),
      should_classify: false
    }
  end

  @doc """
  Creates a new SystemEvent from an OTP crash report.
  """
  @spec from_crash_report(term()) :: t()
  def from_crash_report(report) do
    %__MODULE__{
      id: generate_id(),
      ts: System.system_time(:millisecond),
      node: Node.self(),
      level: :error,
      kind: :crash,
      source: extract_module_from_report(report),
      pid: extract_pid_from_report(report),
      message: format_crash_message(report),
      reason: extract_reason_from_report(report),
      metadata: %{report: report},
      should_stream: true,
      should_persist: true,
      should_classify: true
    }
  end

  @doc """
  Creates a new SystemEvent from a supervisor report.
  """
  @spec from_supervisor_report(term()) :: t()
  def from_supervisor_report(report) do
    %__MODULE__{
      id: generate_id(),
      ts: System.system_time(:millisecond),
      node: Node.self(),
      level: :warn,
      kind: :supervisor,
      source: extract_supervisor_module(report),
      pid: extract_supervisor_pid(report),
      message: format_supervisor_message(report),
      reason: extract_supervisor_reason(report),
      metadata: %{report: report},
      should_stream: true,
      should_persist: true,
      should_classify: true
    }
  end

  @doc """
  Creates a new SystemEvent from SASL reports.
  """
  @spec from_sasl_report(term()) :: t()
  def from_sasl_report(report) do
    %__MODULE__{
      id: generate_id(),
      ts: System.system_time(:millisecond),
      node: Node.self(),
      level: :error,
      kind: :sasl,
      message: format_sasl_message(report),
      reason: report,
      metadata: %{report: report},
      should_stream: true,
      should_persist: true,
      should_classify: true
    }
  end

  @doc """
  Creates a new SystemEvent from telemetry events.
  """
  @spec from_telemetry(list(), map(), map(), term()) :: t()
  def from_telemetry(event_name, measurements, metadata, config) do
    %__MODULE__{
      id: generate_id(),
      ts: System.system_time(:millisecond),
      node: Node.self(),
      level: determine_telemetry_level(event_name, measurements),
      kind: :telemetry,
      source: Map.get(metadata, :module),
      message: format_telemetry_message(event_name, measurements),
      metadata:
        Map.merge(metadata, %{
          event_name: event_name,
          measurements: measurements,
          config: config
        }),
      should_stream: should_stream_telemetry?(event_name),
      should_persist: should_persist_telemetry?(event_name),
      should_classify: false
    }
  end

  @doc """
  Classifies an event using pattern matching on reason and source.
  """
  @spec classify(t()) :: t()
  def classify(%__MODULE__{} = event) do
    classification =
      case {event.kind, event.reason, event.source} do
        {:crash, {:shutdown, {:failed_to_start_child, _mod, _reason}}, _} ->
          :child_start_failure

        {:crash, {:badmatch, _}, _} ->
          :logic_error

        {:crash, {:badarg, _}, _} ->
          :logic_error

        {:crash, {:noproc, _}, _} ->
          :process_not_found

        {:crash, {:timeout, _}, _} ->
          :timeout_error

        {:crash, {:badrpc, _}, _} ->
          :network_error

        {:crash, {:system_limit, _}, _} ->
          :resource_exhaustion

        {:supervisor, reason, _} when is_tuple(reason) ->
          :supervisor_failure

        {_, _, _} ->
          :unknown
      end

    %{event | classification: classification}
  end

  @doc """
  Determines if an event should trigger autoheal suggestions.
  """
  @spec suggest_autoheal?(t()) :: boolean()
  def suggest_autoheal?(%__MODULE__{classification: classification}) do
    classification in [:child_start_failure, :resource_exhaustion, :supervisor_failure]
  end

  @doc """
  Formats event for display in UI.
  """
  @spec format_for_ui(t()) :: map()
  def format_for_ui(%__MODULE__{} = event) do
    %{
      id: event.id,
      timestamp: format_timestamp(event.ts),
      level: event.level,
      kind: event.kind,
      classification: event.classification,
      source: format_source(event.source),
      message: event.message,
      reason: format_reason(event.reason),
      can_autoheal: suggest_autoheal?(event)
    }
  end

  # Private helper functions

  defp generate_id do
    UUID.uuid4()
  end

  defp system_time_to_milliseconds({mega, sec, micro}) do
    (mega * 1_000_000 + sec) * 1_000 + div(micro, 1_000)
  end

  defp system_time_to_milliseconds(ts) when is_integer(ts), do: ts
  defp system_time_to_milliseconds(_), do: System.system_time(:millisecond)

  defp format_message(msg) when is_binary(msg), do: msg
  defp format_message(msg) when is_list(msg), do: IO.iodata_to_binary(msg)
  defp format_message(msg), do: inspect(msg)

  defp should_stream_level?(:debug), do: false
  defp should_stream_level?(_), do: true

  defp should_persist_level?(level) when level in [:error, :warn], do: true
  defp should_persist_level?(_), do: false

  defp extract_module_from_report(%{initial_call: {mod, _, _}}), do: mod
  defp extract_module_from_report(_), do: nil

  defp extract_pid_from_report(%{pid: pid}), do: pid
  defp extract_pid_from_report(_), do: nil

  defp format_crash_message(%{initial_call: {mod, fun, arity}, reason: reason}) do
    "Process crash in #{mod}.#{fun}/#{arity}: #{inspect(reason)}"
  end

  defp format_crash_message(report), do: "Process crash: #{inspect(report)}"

  defp extract_reason_from_report(%{reason: reason}), do: reason
  defp extract_reason_from_report(_), do: :unknown

  defp extract_supervisor_module(%{supervisor: {_, mod}}), do: mod
  defp extract_supervisor_module(_), do: nil

  defp extract_supervisor_pid(%{supervisor: {pid, _}}), do: pid
  defp extract_supervisor_pid(_), do: nil

  defp format_supervisor_message(%{context: context, reason: reason}) do
    "Supervisor #{context}: #{inspect(reason)}"
  end

  defp format_supervisor_message(report), do: "Supervisor report: #{inspect(report)}"

  defp extract_supervisor_reason(%{reason: reason}), do: reason
  defp extract_supervisor_reason(_), do: :unknown

  defp format_sasl_message(report), do: "SASL report: #{inspect(report)}"

  defp determine_telemetry_level([:phoenix, :endpoint, :stop], %{duration: d}) when d > 1000,
    do: :warn

  defp determine_telemetry_level([:vm, :memory], %{total: t}) when t > 1_000_000_000, do: :warn
  defp determine_telemetry_level(_, _), do: :info

  defp format_telemetry_message(event_name, measurements) do
    event_str = event_name |> Enum.join(".")
    measurements_str = measurements |> Enum.map(fn {k, v} -> "#{k}=#{v}" end) |> Enum.join(", ")
    "#{event_str}: #{measurements_str}"
  end

  defp should_stream_telemetry?([:phoenix | _]), do: true
  defp should_stream_telemetry?([:vm | _]), do: false
  defp should_stream_telemetry?([:prismatic | _]), do: true
  defp should_stream_telemetry?(_), do: false

  defp should_persist_telemetry?([:phoenix, :endpoint, :stop]), do: true
  defp should_persist_telemetry?([:vm, :memory]), do: true
  defp should_persist_telemetry?(_), do: false

  defp format_timestamp(ts) when is_integer(ts) do
    ts
    |> DateTime.from_unix!(:millisecond)
    |> DateTime.to_string()
  end

  defp format_timestamp(_), do: DateTime.utc_now() |> DateTime.to_string()

  defp format_source(nil), do: "unknown"
  defp format_source(module) when is_atom(module), do: to_string(module)
  defp format_source(source), do: inspect(source)

  defp format_reason(nil), do: nil
  defp format_reason(reason), do: inspect(reason)
end
