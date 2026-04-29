defmodule PrismaticFlatzone.Telemetry do
  @moduledoc """
  Telemetry event definitions for PrismaticFlatzone (OTEL pillar).

  All events use the `[:prismatic_flatzone, ...]` prefix.

  ## Events

    * `[:prismatic_flatzone, :graphql, :start | :stop | :error]` — GraphQL request lifecycle
    * `[:prismatic_flatzone, :data_url, :start | :stop | :error]` — signed URL download
    * `[:prismatic_flatzone, :cache, :hit | :miss | :expired]` — Cache outcomes
    * `[:prismatic_flatzone, :refresh, :start | :complete | :skipped]` — Oban refresh worker
    * `[:prismatic_flatzone, :auth, :token_refresh]` — JWT refresh trigger
  """

  @doc """
  Wraps `fun` with telemetry start/stop/error events.

  Re-raises any exception after emitting the `:error` event so that
  callers retain stacktrace fidelity.
  """
  @spec span(list(atom()), map(), (-> result)) :: result when result: var
  def span(event_name, metadata, fun) do
    start_time = System.monotonic_time()

    :telemetry.execute(
      event_name ++ [:start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time

      :telemetry.execute(
        event_name ++ [:stop],
        %{duration: duration},
        Map.put(metadata, :result, :ok)
      )

      result
    rescue
      e in [
        RuntimeError,
        ArgumentError,
        Req.TransportError,
        Jason.DecodeError,
        File.Error,
        MatchError,
        Protocol.UndefinedError
      ] ->
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          event_name ++ [:error],
          %{duration: duration},
          Map.put(metadata, :error, Exception.message(e))
        )

        reraise e, __STACKTRACE__
    end
  end

  @doc "Emit a fire-and-forget telemetry event."
  @spec emit(list(atom()), map(), map()) :: :ok
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    :telemetry.execute(event_name, measurements, metadata)
  end
end
