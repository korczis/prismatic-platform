defmodule PrismaticTelemetry.LogDedupFilter do
  @moduledoc """
  OTP `:logger` primary filter that suppresses flooding log patterns.

  Targets Erlang's `logger_std_h.erl` failure-handling messages
  (`"Failed to write log message to stdout, trying stderr"` and the
  symmetric stderr variant), which can fire on every emitted event when
  the underlying io_device is unhealthy. Without dedup, a single broken
  group_leader produces hundreds of identical lines per second and
  overwhelms both the console and the observability writer.

  Pattern: keyed by message fingerprint, the first occurrence within a
  rolling window is allowed; subsequent identical messages are stopped
  (`:stop`) until the window expires. Non-flood messages always pass
  through unchanged.
  """

  @table :prismatic_log_dedup
  @default_window_ms 5_000

  # Substrings that identify the recursive-IO-failure flood. Kept as
  # binaries — fingerprinting reads message text via render/1 first.
  @flood_patterns [
    "Failed to write log message to stdout",
    "Failed to write log message to stderr"
  ]

  @doc """
  Install as a `:logger` primary filter. Idempotent.

  Creates the dedup ETS table if needed, then registers the filter.
  Returns `:ok` if installed (or already installed), `{:error, reason}`
  on unexpected failure.
  """
  @spec install(keyword()) :: :ok | {:error, term()}
  def install(opts \\ []) do
    ensure_table()
    window = Keyword.get(opts, :window_ms, @default_window_ms)

    case :logger.add_primary_filter(
           :prismatic_log_dedup,
           {&__MODULE__.filter/2, %{window_ms: window}}
         ) do
      :ok -> :ok
      {:error, {:already_exist, _}} -> :ok
      {:error, _} = err -> err
    end
  end

  @doc "Remove the primary filter. Test/teardown helper."
  @spec uninstall() :: :ok
  def uninstall do
    case :logger.remove_primary_filter(:prismatic_log_dedup) do
      :ok -> :ok
      {:error, {:not_found, _}} -> :ok
    end
  end

  @doc """
  `:logger` primary filter callback.

  Returns the event unchanged if the message is not a flood pattern OR
  is the first occurrence within the dedup window. Returns `:stop` for
  duplicate flood messages still within the window.
  """
  @spec filter(:logger.log_event(), map()) :: :logger.log_event() | :stop
  def filter(%{msg: msg} = event, extra) do
    text = render(msg)

    if flood_pattern?(text) and not should_emit?(text, extra) do
      :stop
    else
      event
    end
  end

  def filter(event, _extra), do: event

  @doc """
  Reset dedup state. Test helper — clears the table without removing
  the filter.
  """
  @spec reset() :: :ok
  def reset do
    ensure_table()

    try do
      :ets.delete_all_objects(@table)
    catch
      :error, :badarg -> :ok
    end

    :ok
  end

  # ---- private ----

  @spec render(:logger.msg()) :: binary()
  defp render({:string, chardata}) do
    safe_iodata_to_binary(chardata)
  end

  defp render({:report, report}) when is_map(report) do
    report
    |> Map.get(:description, Map.get(report, :msg, ""))
    |> safe_to_string()
  end

  defp render({:report, [_ | _] = report}) do
    report
    |> Keyword.get(:description, Keyword.get(report, :msg, ""))
    |> safe_to_string()
  end

  defp render({format, _args}) when is_list(format) do
    safe_iodata_to_binary(format)
  end

  defp render({format, _args}) when is_binary(format) do
    format
  end

  defp render(_), do: ""

  defp safe_iodata_to_binary(iodata) do
    IO.iodata_to_binary(iodata)
    # ZERO:RESCUE_OK - log filter must not crash on malformed iodata
  rescue
    _ -> ""
  catch
    _, _ -> ""
  end

  defp safe_to_string(term) when is_binary(term), do: term
  defp safe_to_string(term) when is_list(term), do: safe_iodata_to_binary(term)
  defp safe_to_string(term), do: inspect(term)

  defp flood_pattern?(""), do: false

  defp flood_pattern?(text) when is_binary(text) do
    Enum.any?(@flood_patterns, &String.contains?(text, &1))
  end

  defp should_emit?(text, extra) do
    window_ms = Map.get(extra, :window_ms, @default_window_ms)
    now = System.monotonic_time(:millisecond)
    fingerprint = :erlang.phash2(text)

    case lookup(fingerprint) do
      nil ->
        insert(fingerprint, now)
        true

      last when now - last > window_ms ->
        insert(fingerprint, now)
        true

      _ ->
        false
    end
  end

  defp lookup(fingerprint) do
    case :ets.lookup(@table, fingerprint) do
      [{^fingerprint, last}] -> last
      [] -> nil
    end
    # ZERO:RESCUE_OK - dedup ETS race must not crash log pipeline
  rescue
    _ -> nil
  catch
    _, _ -> nil
  end

  defp insert(fingerprint, ts) do
    :ets.insert(@table, {fingerprint, ts})
    # ZERO:RESCUE_OK - dedup ETS race must not crash log pipeline
  rescue
    _ -> false
  catch
    _, _ -> false
  end

  defp ensure_table do
    if :ets.info(@table) == :undefined do
      try do
        :ets.new(@table, [
          :set,
          :public,
          :named_table,
          {:write_concurrency, true},
          {:read_concurrency, true}
        ])
      catch
        :error, :badarg -> :ok
      end
    end

    :ok
  end
end
