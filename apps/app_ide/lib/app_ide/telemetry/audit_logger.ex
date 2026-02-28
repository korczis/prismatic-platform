defmodule AppIde.Telemetry.AuditLogger do
  @moduledoc """
  Audit logging for IDE operations.

  Subscribes to telemetry events and records an immutable audit trail
  of all IDE operations. Logs are structured for compliance and
  security analysis.

  ## Tracked Events

  - Session creation/destruction/expiry
  - Job submission/completion/failure
  - File read/write operations
  - Security violations (blocked paths, rate limits)
  """

  use GenServer

  require Logger

  @events [
    [:app_ide, :session, :created],
    [:app_ide, :session, :destroyed],
    [:app_ide, :session, :expired],
    [:app_ide, :job, :registered],
    [:app_ide, :job, :status_changed],
    [:app_ide, :security, :violation]
  ]

  @spec start_link(term()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, %{}}
  def init(_opts) do
    if Application.get_env(:app_ide, :audit_enabled, true) do
      Enum.each(@events, fn event ->
        :telemetry.attach(
          "app-ide-audit-#{Enum.join(event, "-")}",
          event,
          &__MODULE__.handle_event/4,
          nil
        )
      end)

      Logger.info(
        "[AppIde.Telemetry.AuditLogger] Attached to #{length(@events)} telemetry events"
      )
    end

    {:ok, %{}}
  end

  @doc false
  @spec handle_event(list(), map(), map(), term()) :: :ok
  def handle_event(event, measurements, metadata, _config) do
    audit_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      event: Enum.join(event, "."),
      measurements: measurements,
      metadata: sanitize_metadata(metadata)
    }

    Logger.info("[AppIde.Audit] #{Jason.encode!(audit_entry)}")
    :ok
  end

  # Remove potentially sensitive data from metadata before logging
  defp sanitize_metadata(metadata) do
    metadata
    |> Map.drop([:content, :result, :password, :token, :secret])
    |> Map.new(fn {k, v} -> {k, sanitize_value(v)} end)
  end

  defp sanitize_value(v) when is_binary(v) and byte_size(v) > 500 do
    String.slice(v, 0, 500) <> "...[truncated]"
  end

  defp sanitize_value(v), do: v
end
