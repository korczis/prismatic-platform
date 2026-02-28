defmodule PrismaticAiAlignmentCore.Telemetry do
  @moduledoc """
  Telemetry integration for alignment operations.

  Provides a thin wrapper around `:telemetry` for emitting alignment-specific
  events with consistent naming and metadata conventions. All events are
  prefixed with `[:ai_alignment_core]`.

  ## Event Catalog

  - `[:ai_alignment_core, :trait, :implementation_loaded]` - A trait implementation was loaded
  - `[:ai_alignment_core, :adapter, :verified]` - An adapter passed compile-time verification
  - `[:ai_alignment_core, :contract_test, :executed]` - A contract test was executed
  - `[:ai_alignment_core, :assessment, :start]` - An alignment assessment started
  - `[:ai_alignment_core, :assessment, :stop]` - An alignment assessment completed
  - `[:ai_alignment_core, :assessment, :exception]` - An alignment assessment raised an exception

  ## Usage

      # Emit a simple event
      PrismaticAiAlignmentCore.Telemetry.emit(:adapter_verified, %{count: 1}, %{module: MyAdapter})

      # Wrap a function in start/stop telemetry
      PrismaticAiAlignmentCore.Telemetry.span(:assessment, %{subject: subject}, fn ->
        perform_assessment(subject)
      end)

  """

  @event_prefix [:ai_alignment_core]

  @doc """
  Returns the telemetry event prefix for this application.

  All events emitted by this module are prefixed with `[:ai_alignment_core]`.

  ## Examples

      iex> PrismaticAiAlignmentCore.Telemetry.event_prefix()
      [:ai_alignment_core]

  """
  @spec event_prefix() :: [atom()]
  def event_prefix, do: @event_prefix

  @doc """
  Emits a telemetry event with the given name, measurements, and metadata.

  The event name atom is appended to the `[:ai_alignment_core]` prefix.
  Always returns `:ok`.

  ## Parameters

  - `event_name` - Atom identifying the event (appended to prefix)
  - `measurements` - Map of numeric measurements
  - `metadata` - Map of event metadata

  ## Examples

      PrismaticAiAlignmentCore.Telemetry.emit(:adapter_verified, %{count: 1}, %{module: MyAdapter})

  """
  @spec emit(atom(), map(), map()) :: :ok
  def emit(event_name, measurements, metadata) do
    :telemetry.execute(
      @event_prefix ++ [event_name],
      measurements,
      metadata
    )
  end

  @doc """
  Wraps a function call in telemetry start/stop/exception events.

  Emits `[:ai_alignment_core, event_name, :start]` before execution,
  `[:ai_alignment_core, event_name, :stop]` after successful execution,
  and `[:ai_alignment_core, event_name, :exception]` if an exception is raised.

  The stop event includes a `:duration` measurement in native time units.

  ## Parameters

  - `event_name` - Atom identifying the span (e.g., `:assessment`)
  - `metadata` - Map of metadata attached to all events in the span
  - `func` - Zero-arity function to execute within the span

  ## Examples

      result = PrismaticAiAlignmentCore.Telemetry.span(:assessment, %{subject: "agent_1"}, fn ->
        {:ok, %{score: 0.95}}
      end)

  """
  @spec span(atom(), map(), (-> result)) :: result when result: term()
  def span(event_name, metadata, func) when is_atom(event_name) and is_function(func, 0) do
    start_time = System.monotonic_time()

    :telemetry.execute(
      @event_prefix ++ [event_name, :start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      result = func.()

      duration = System.monotonic_time() - start_time

      :telemetry.execute(
        @event_prefix ++ [event_name, :stop],
        %{duration: duration},
        metadata
      )

      result
    rescue
      exception ->
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          @event_prefix ++ [event_name, :exception],
          %{duration: duration},
          Map.merge(metadata, %{kind: :error, reason: exception})
        )

        reraise exception, __STACKTRACE__
    end
  end

  @doc """
  Returns the list of all known telemetry events emitted by this module.

  Useful for attaching handlers to all events at once.

  ## Examples

      iex> events = PrismaticAiAlignmentCore.Telemetry.known_events()
      iex> [:ai_alignment_core, :trait, :implementation_loaded] in events
      true

  """
  @spec known_events() :: [[atom()]]
  def known_events do
    [
      @event_prefix ++ [:trait, :implementation_loaded],
      @event_prefix ++ [:adapter, :verified],
      @event_prefix ++ [:contract_test, :executed],
      @event_prefix ++ [:assessment, :start],
      @event_prefix ++ [:assessment, :stop],
      @event_prefix ++ [:assessment, :exception]
    ]
  end
end
