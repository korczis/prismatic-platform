defmodule Prismatic.Evidence.Reference.Telemetry do
  @moduledoc """
  `:telemetry` integration for the reference graph, following the
  attach/handle_event/failure-isolation convention established by
  `Prismatic.Observability.EctoTelemetry`: idempotent `attach/0`, every
  callback wrapped in `try/rescue + try/catch` so a handler bug can never
  detach itself from `:telemetry`'s dispatcher or crash a caller.

  ## Events emitted (namespace: `[:prismatic, :reference_graph, ...]`)

    * `[:prismatic, :reference_graph, :resolve, :stop]` — measurements:
      `%{duration_native: integer}`; metadata: `%{identifier: String.t(),
      found: boolean()}`
    * `[:prismatic, :reference_graph, :edge, :created]` — measurements:
      `%{count: 1}`; metadata: `%{edge_type: atom(), source_id: term(),
      target_id: term()}`
    * `[:prismatic, :reference_graph, :edge, :rejected]` — measurements:
      `%{count: 1}`; metadata: `%{reason: atom(), edge_type: atom() | nil}`
    * `[:prismatic, :reference_graph, :traverse, :stop]` — measurements:
      `%{duration_native: integer, node_count: integer, edge_count: integer}`;
      metadata: `%{direction: atom(), truncated: boolean()}`
    * `[:prismatic, :reference_graph, :cycle_detected]` — measurements:
      `%{cycle_count: integer}`; metadata: `%{edge_type: atom(), cycle_policy: atom()}`

  Callers (`Node`, `Edge`, `Resolver`) emit via the `emit_*/N` helpers
  below rather than calling `:telemetry.execute/3` directly, so the event
  shape stays centralized and documented in one place.
  """

  require Logger

  @handler_id :prismatic_evidence_reference_telemetry

  @events [
    [:prismatic, :reference_graph, :resolve, :stop],
    [:prismatic, :reference_graph, :edge, :created],
    [:prismatic, :reference_graph, :edge, :rejected],
    [:prismatic, :reference_graph, :traverse, :stop],
    [:prismatic, :reference_graph, :cycle_detected]
  ]

  # ---- emit helpers (called by Node/Edge/Resolver) ----

  @doc false
  @spec emit_resolve(String.t(), boolean(), integer()) :: :ok
  def emit_resolve(identifier, found?, duration_native) do
    :telemetry.execute(
      [:prismatic, :reference_graph, :resolve, :stop],
      %{duration_native: duration_native},
      %{identifier: identifier, found: found?}
    )
  end

  @doc false
  @spec emit_edge_created(atom(), term(), term()) :: :ok
  def emit_edge_created(edge_type, source_id, target_id) do
    :telemetry.execute(
      [:prismatic, :reference_graph, :edge, :created],
      %{count: 1},
      %{edge_type: edge_type, source_id: source_id, target_id: target_id}
    )
  end

  @doc false
  @spec emit_edge_rejected(atom(), atom() | nil) :: :ok
  def emit_edge_rejected(reason, edge_type) do
    :telemetry.execute(
      [:prismatic, :reference_graph, :edge, :rejected],
      %{count: 1},
      %{reason: reason, edge_type: edge_type}
    )
  end

  @doc false
  @spec emit_traverse(atom(), integer(), integer(), integer(), boolean()) :: :ok
  def emit_traverse(direction, duration_native, node_count, edge_count, truncated?) do
    :telemetry.execute(
      [:prismatic, :reference_graph, :traverse, :stop],
      %{duration_native: duration_native, node_count: node_count, edge_count: edge_count},
      %{direction: direction, truncated: truncated?}
    )
  end

  @doc false
  @spec emit_cycle_detected(atom(), atom(), integer()) :: :ok
  def emit_cycle_detected(edge_type, cycle_policy, cycle_count) do
    :telemetry.execute(
      [:prismatic, :reference_graph, :cycle_detected],
      %{cycle_count: cycle_count},
      %{edge_type: edge_type, cycle_policy: cycle_policy}
    )
  end

  # ---- handler (attach/detach, observability sink) ----

  @doc "Attach the logging handler. Idempotent."
  @spec attach() :: :ok
  def attach do
    case :telemetry.attach_many(@handler_id, @events, &__MODULE__.handle_event/4, %{}) do
      :ok ->
        :ok

      {:error, :already_exists} ->
        :ok

      {:error, reason} ->
        :logger.warning("[evidence.reference.telemetry] attach failed: ~p", [reason])
        :ok
    end
  end

  @doc "Detach the handler. Idempotent. Test helper."
  @spec detach() :: :ok
  def detach do
    case :telemetry.detach(@handler_id) do
      :ok -> :ok
      {:error, _} -> :ok
    end
  end

  @doc false
  def handle_event(event, measurements, metadata, config) do
    handle_safely(event, measurements, metadata, config)
  rescue
    # ZERO:BARE_RESCUE_OK - this is a :telemetry event handler; :telemetry
    # permanently detaches a handler that raises out of handle_event/4, so
    # this boundary must catch every exception type, not a curated list, to
    # keep the handler attached across an unanticipated failure mode. Same
    # pattern as Prismatic.Observability.EctoTelemetry.handle_event/4.
    e ->
      :logger.debug("[evidence.reference.telemetry] handler crash: ~p", [Exception.message(e)])
      :ok
  catch
    kind, reason ->
      :logger.debug("[evidence.reference.telemetry] handler #{kind}: ~p", [reason])
      :ok
  end

  defp handle_safely(
         [:prismatic, :reference_graph, :resolve, :stop],
         _measurements,
         %{found: false} = metadata,
         _config
       ) do
    Logger.debug(fn -> "[reference_graph.resolve] miss: #{metadata.identifier}" end)
  end

  defp handle_safely(
         [:prismatic, :reference_graph, :edge, :rejected],
         _measurements,
         metadata,
         _config
       ) do
    Logger.info(fn ->
      "[reference_graph.edge_rejected] reason=#{metadata.reason} edge_type=#{inspect(metadata.edge_type)}"
    end)
  end

  defp handle_safely(
         [:prismatic, :reference_graph, :traverse, :stop],
         _measurements,
         %{truncated: true} = metadata,
         _config
       ) do
    Logger.warning(fn ->
      "[reference_graph.traverse] truncated: direction=#{metadata.direction}"
    end)
  end

  defp handle_safely(
         [:prismatic, :reference_graph, :cycle_detected],
         measurements,
         metadata,
         _config
       ) do
    Logger.warning(fn ->
      "[reference_graph.cycle_detected] edge_type=#{metadata.edge_type} policy=#{metadata.cycle_policy} count=#{measurements.cycle_count}"
    end)
  end

  defp handle_safely(_event, _measurements, _metadata, _config), do: :ok
end
