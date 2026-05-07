defmodule Prismatic.Observability.EctoTelemetry do
  @moduledoc """
  Telemetry handler that emits structured slow-query and exception
  logs from every Ecto repo in the umbrella.

  Attaches to:

    * `[:ecto, :repo, :query, :stop]` — emits a `Logger.warning/2` if
      the query exceeded `threshold_ms`. Below threshold the handler
      returns immediately (~200 ns hot path).
    * `[:ecto, :repo, :query, :exception]` — always emits a
      `Logger.error/2`.

  All 9 platform repos use the canonical `[:ecto, :repo, :query, …]`
  prefix (none override `telemetry_prefix`), so a single `attach_many`
  covers them all. The `repo` field in event metadata distinguishes
  callers at log time.

  ## Configuration

      config :prismatic, Prismatic.Observability.EctoTelemetry,
        enabled: true,
        threshold_ms: 1_000,
        params_mode: :redacted,    # :redacted | :summary | :full
        query_max_chars: 512,
        level: :warning            # log level for slow queries

  ## Failure isolation

  Every callback is wrapped in `try/rescue + try/catch`. Internal
  failures bump a `:persistent_term` counter (see `failure_count/0`)
  rather than raising into `:telemetry`'s dispatcher (which would
  permanently detach us).
  """

  require Logger

  @handler_id :prismatic_observability_ecto

  @events [
    [:ecto, :repo, :query, :stop],
    [:ecto, :repo, :query, :exception]
  ]

  @default_threshold_ms 1_000
  @default_params_mode :redacted
  @default_query_max_chars 512
  @default_level :warning

  @doc "Attach the handler. Idempotent. Reads config at attach time."
  @spec attach() :: :ok
  def attach, do: attach(read_config())

  @spec attach(keyword()) :: :ok
  def attach(opts) when is_list(opts) do
    if Keyword.get(opts, :enabled, true) do
      config = %{
        threshold_ms: Keyword.get(opts, :threshold_ms, @default_threshold_ms),
        params_mode: Keyword.get(opts, :params_mode, @default_params_mode),
        query_max_chars: Keyword.get(opts, :query_max_chars, @default_query_max_chars),
        level: Keyword.get(opts, :level, @default_level)
      }

      case :telemetry.attach_many(@handler_id, @events, &__MODULE__.handle_event/4, config) do
        :ok ->
          :ok

        {:error, :already_exists} ->
          :ok

        {:error, reason} ->
          :logger.warning("[observability.ecto_telemetry] attach failed: ~p", [reason])
          :ok
      end
    else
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

  @doc "Reattach with new options atomically."
  @spec configure(keyword()) :: :ok
  def configure(opts) do
    detach()
    attach(opts)
  end

  @doc "Total internal failures since boot."
  @spec failure_count() :: non_neg_integer()
  def failure_count, do: :persistent_term.get({__MODULE__, :failures}, 0)

  @doc false
  def handle_event(event, measurements, metadata, config) do
    handle_safely(event, measurements, metadata, config)
  rescue
    e ->
      bump_failure()
      :logger.debug("[observability.ecto_telemetry] handler crash: ~p", [Exception.message(e)])
      :ok
  catch
    kind, reason ->
      bump_failure()
      :logger.debug("[observability.ecto_telemetry] handler #{kind}: ~p", [reason])
      :ok
  end

  # ---- private

  defp handle_safely([:ecto, :repo, :query, :stop], measurements, metadata, config) do
    total_native = Map.get(measurements, :total_time, 0)
    total_ms = native_to_ms(total_native)

    if total_ms < config.threshold_ms do
      :ok
    else
      Logger.log(
        config.level,
        fn ->
          ["[ecto.slow_query] ", inspect(metadata.repo), " took ", to_string(total_ms), "ms"]
        end,
        slow_query_metadata(measurements, metadata, total_ms, config)
      )
    end
  end

  defp handle_safely([:ecto, :repo, :query, :exception], measurements, metadata, config) do
    duration_ms = measurements |> Map.get(:total_time, 0) |> native_to_ms()

    Logger.error(
      fn ->
        ["[ecto.query_exception] ", inspect(metadata.repo), ": ", exception_summary(metadata)]
      end,
      exception_metadata(measurements, metadata, duration_ms, config)
    )
  end

  defp handle_safely(_event, _measurements, _metadata, _config), do: :ok

  defp slow_query_metadata(measurements, metadata, total_ms, config) do
    [
      subsystem: :ecto,
      repo: format_module(metadata[:repo]),
      source: stringify(metadata[:source]),
      query: truncate(metadata[:query], config.query_max_chars),
      duration_ms: total_ms,
      decode_time_ms: native_to_ms(Map.get(measurements, :decode_time, 0)),
      queue_time_ms: native_to_ms(Map.get(measurements, :queue_time, 0)),
      idle_time_ms: native_to_ms(Map.get(measurements, :idle_time, 0)),
      result_rows: rows_count(metadata[:result]),
      params: redact_params(metadata[:params], config.params_mode),
      request_id: Logger.metadata()[:request_id]
    ]
  end

  defp exception_metadata(_measurements, metadata, duration_ms, config) do
    [
      subsystem: :ecto,
      kind: :error,
      repo: format_module(metadata[:repo]),
      source: stringify(metadata[:source]),
      query: truncate(metadata[:query], config.query_max_chars),
      duration_ms: duration_ms,
      params: redact_params(metadata[:params], config.params_mode),
      reason: exception_summary(metadata),
      request_id: Logger.metadata()[:request_id]
    ]
  end

  defp exception_summary(metadata) do
    case Map.get(metadata, :reason) do
      nil ->
        case Map.get(metadata, :error) do
          nil -> "unknown"
          err when is_exception(err) -> Exception.message(err)
          err -> inspect(err, limit: 5)
        end

      reason when is_exception(reason) ->
        Exception.message(reason)

      reason ->
        inspect(reason, limit: 5)
    end
  end

  defp redact_params(_params, :redacted), do: "[redacted]"
  defp redact_params(nil, _), do: nil

  defp redact_params(params, :summary) when is_list(params) do
    "list(#{length(params)} params)"
  end

  defp redact_params(params, :full) when is_list(params) do
    inspect(params, limit: 50, printable_limit: 1024)
  end

  defp redact_params(_, _), do: "[redacted]"

  defp rows_count({:ok, %{num_rows: n}}) when is_integer(n), do: n
  defp rows_count({:ok, list}) when is_list(list), do: length(list)
  defp rows_count(_), do: nil

  defp native_to_ms(0), do: 0

  defp native_to_ms(native) when is_integer(native),
    do: System.convert_time_unit(native, :native, :millisecond)

  defp native_to_ms(_), do: 0

  defp truncate(nil, _), do: nil

  defp truncate(query, max) when is_binary(query) do
    if byte_size(query) <= max do
      query
    else
      <<head::binary-size(max), _::binary>> = query
      head <> "…"
    end
  end

  defp truncate(query, _), do: inspect(query, limit: 20)

  defp format_module(nil), do: nil

  defp format_module(mod) when is_atom(mod),
    do: mod |> Atom.to_string() |> String.replace_prefix("Elixir.", "")

  defp format_module(other), do: inspect(other, limit: 5)

  defp stringify(nil), do: nil
  defp stringify(v) when is_binary(v), do: v
  defp stringify(v) when is_atom(v), do: Atom.to_string(v)
  defp stringify(v), do: inspect(v, limit: 5)

  defp read_config do
    Application.get_env(:prismatic, __MODULE__, [])
  end

  defp bump_failure do
    counter = :persistent_term.get({__MODULE__, :failures}, 0)
    :persistent_term.put({__MODULE__, :failures}, counter + 1)
    :ok
  rescue
    _ -> :ok
  end
end
