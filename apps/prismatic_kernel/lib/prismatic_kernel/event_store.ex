defmodule Prismatic.Kernel.EventStore do
  @moduledoc """
  Simple Event Store for Prismatic Singularity.

  Persists events as JSON lines to a log file, to enable audit, history
  and basic event sourcing for ADR orchestrátor a další subsystémy.

  This is a minimalist but real, not stub, implementation.
  """

  @event_log_path Application.compile_env(:prismatic_kernel, :event_log_path, "priv/event_store.log")

  @doc """
  Appends an event to the event log.

  ## Parameters
    - stream (string) – logical stream/category (used as metadata)
    - event (map) – event payload

  Returns:
    - :ok | {:error, reason}
  """
  @spec append(String.t(), map()) :: :ok | {:error, term()}
  def append(stream, event) when is_binary(stream) and is_map(event) do
    log_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      stream: stream,
      event: event
    }

    line = Jason.encode!(log_entry) <> "\n"

    with :ok <- ensure_log_dir(),
         :ok <- File.write(@event_log_path, line, [:append]) do
      :ok
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, error}
    end
  end

  # Ensure priv/ subdir exists for logs, even in release
  defp ensure_log_dir do
    path = Path.dirname(@event_log_path)
    File.mkdir_p(path)
  end
end
