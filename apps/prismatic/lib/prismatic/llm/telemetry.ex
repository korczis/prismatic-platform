defmodule Prismatic.LLM.Telemetry do
  @moduledoc """
  Unified telemetry events for the LLM subsystem.

  All LLM operations emit telemetry through this module under the
  `[:prismatic, :llm, ...]` event namespace. This replaces the
  fragmented telemetry previously scattered across:
  - `[:prismatic, :llm, :claude, ...]`
  - `[:prismatic, :llm, :ollama, ...]`
  - `[:prismatic, :llm, :openai, ...]`
  - `[:prismatic_claude, :run, ...]`
  - `[:prismatic_ollama, :chat, ...]`
  - `[:api, :request, ...]`

  ## Event Reference

  ### Provider Execution
    * `[:prismatic, :llm, :provider, :start]` - Request dispatched to provider
    * `[:prismatic, :llm, :provider, :stop]` - Provider returned (success or error)

  ### Routing
    * `[:prismatic, :llm, :router, :decision]` - Routing decision made
    * `[:prismatic, :llm, :router, :fallback]` - Fallback to another provider

  ### Health
    * `[:prismatic, :llm, :health, :check]` - Health check executed
    * `[:prismatic, :llm, :health, :status_change]` - Provider health changed

  ## Attaching Handlers

      Prismatic.LLM.Telemetry.attach_default_handlers()
  """

  require Logger

  @events [
    [:prismatic, :llm, :provider, :start],
    [:prismatic, :llm, :provider, :stop],
    [:prismatic, :llm, :router, :decision],
    [:prismatic, :llm, :router, :fallback],
    [:prismatic, :llm, :health, :check],
    [:prismatic, :llm, :health, :status_change]
  ]

  @doc "Return all telemetry event names emitted by the LLM subsystem."
  @spec events() :: [list()]
  def events, do: @events

  @doc "Attach the default log-based telemetry handlers."
  @spec attach_default_handlers() :: :ok
  def attach_default_handlers do
    :telemetry.attach_many(
      "prismatic-llm-default",
      @events,
      &handle_event/4,
      %{}
    )
  end

  @doc "Emit a routing decision event."
  @spec emit_routing_decision(map()) :: :ok
  def emit_routing_decision(metadata) do
    :telemetry.execute(
      [:prismatic, :llm, :router, :decision],
      %{system_time: System.system_time(:millisecond)},
      metadata
    )
  end

  @doc "Emit a routing fallback event."
  @spec emit_routing_fallback(atom(), atom(), term()) :: :ok
  def emit_routing_fallback(from_provider, to_provider, reason) do
    :telemetry.execute(
      [:prismatic, :llm, :router, :fallback],
      %{system_time: System.system_time(:millisecond)},
      %{from: from_provider, to: to_provider, reason: reason}
    )
  end

  @doc "Emit a health check event."
  @spec emit_health_check(atom(), atom(), non_neg_integer()) :: :ok
  def emit_health_check(provider, status, latency_ms) do
    :telemetry.execute(
      [:prismatic, :llm, :health, :check],
      %{latency_ms: latency_ms},
      %{provider: provider, status: status}
    )
  end

  @doc "Wrap a function in a telemetry span."
  @spec span(list(), map(), (-> result)) :: result when result: term()
  def span(event_prefix, metadata, fun) do
    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      event_prefix ++ [:start],
      %{system_time: System.system_time(:millisecond)},
      metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time(:millisecond) - start_time

      :telemetry.execute(
        event_prefix ++ [:stop],
        %{duration_ms: duration},
        Map.put(metadata, :status, :ok)
      )

      result
    rescue
      e ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          event_prefix ++ [:stop],
          %{duration_ms: duration},
          Map.put(metadata, :status, :error)
        )

        reraise e, __STACKTRACE__
    end
  end

  # Default handler — logs at appropriate levels
  @doc false
  def handle_event([:prismatic, :llm, :provider, :stop], measurements, metadata, _config) do
    case metadata.status do
      :ok ->
        Logger.debug(
          "[LLM] #{metadata.provider}/#{metadata.model || "?"} completed in #{measurements.duration_ms}ms " <>
            "(tokens: #{measurements.tokens}, type: #{metadata.type})"
        )

      :error ->
        Logger.warning(
          "[LLM] #{metadata.provider}/#{metadata.model || "?"} failed in #{measurements.duration_ms}ms " <>
            "(error: #{metadata[:error_code] || :unknown}, type: #{metadata.type})"
        )
    end
  end

  def handle_event([:prismatic, :llm, :router, :decision], _measurements, metadata, _config) do
    Logger.debug(
      "[LLM Router] #{metadata[:strategy] || :auto} -> #{metadata[:selected_provider]} " <>
        "(profile: #{metadata[:task_profile] || :none}, local_first: #{metadata[:local_first] || false})"
    )
  end

  def handle_event([:prismatic, :llm, :router, :fallback], _measurements, metadata, _config) do
    Logger.info(
      "[LLM Router] Fallback #{metadata.from} -> #{metadata.to} (reason: #{inspect(metadata.reason)})"
    )
  end

  def handle_event([:prismatic, :llm, :health, :check], measurements, metadata, _config) do
    Logger.debug(
      "[LLM Health] #{metadata.provider}: #{metadata.status} (#{measurements.latency_ms}ms)"
    )
  end

  def handle_event([:prismatic, :llm, :health, :status_change], _measurements, metadata, _config) do
    Logger.info(
      "[LLM Health] #{metadata.provider} status changed: #{metadata.previous} -> #{metadata.current}"
    )
  end

  def handle_event(_event, _measurements, _metadata, _config), do: :ok
end
