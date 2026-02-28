defmodule PrismaticOllama.Telemetry do
  @moduledoc """
  Telemetry event definitions for PrismaticOllama.

  All events are emitted under the `[:prismatic_ollama, ...]` prefix.

  ## Events

    * `[:prismatic_ollama, :chat, :start]` - Chat request initiated
    * `[:prismatic_ollama, :chat, :stop]` - Chat request completed
    * `[:prismatic_ollama, :chat, :error]` - Chat request failed
    * `[:prismatic_ollama, :generate, :start]` - Generate request initiated
    * `[:prismatic_ollama, :generate, :stop]` - Generate request completed
    * `[:prismatic_ollama, :generate, :error]` - Generate request failed
    * `[:prismatic_ollama, :embed, :start]` - Embed request initiated
    * `[:prismatic_ollama, :embed, :stop]` - Embed request completed
    * `[:prismatic_ollama, :embed, :error]` - Embed request failed
    * `[:prismatic_ollama, :models, :list]` - Model listing requested
    * `[:prismatic_ollama, :health, :check]` - Health check performed
  """

  @doc "Emit a telemetry event with timing."
  @spec span(list(atom()), map(), (-> result)) :: result when result: var
  def span(event_name, metadata, fun) do
    start_time = System.monotonic_time()
    :telemetry.execute(event_name ++ [:start], %{system_time: System.system_time()}, metadata)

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
      e ->
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          event_name ++ [:error],
          %{duration: duration},
          Map.put(metadata, :error, Exception.message(e))
        )

        reraise e, __STACKTRACE__
    end
  end

  @doc "Emit a simple telemetry event."
  @spec emit(list(atom()), map(), map()) :: :ok
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    :telemetry.execute(event_name, measurements, metadata)
  end
end
