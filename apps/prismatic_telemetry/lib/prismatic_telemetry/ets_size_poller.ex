defmodule PrismaticTelemetry.EtsSizePoller do
  @moduledoc """
  Periodic emitter of ETS table size telemetry.

  Walks every live ETS table on a fixed interval and emits a
  `[:prismatic, :cache, :size]` event per table:

      measurements: %{entries: size, memory_bytes: memory_words * wordsize}
      metadata:     %{name: tname, type: type, owner_name: registered_name}

  Centralizing this here means *every* cache exposes size telemetry
  without each one having to opt in. Subscribers can attach handlers
  for per-cache thresholding, dashboard rendering, or anomaly
  detection.

  ## Configuration

      config :prismatic_telemetry, PrismaticTelemetry.EtsSizePoller,
        enabled: true,
        interval_ms: 60_000,
        warn_bytes: 100 * 1024 * 1024,
        warn_entries: 1_000_000

  Setting `enabled: false` skips startup (useful for tests).
  """

  use GenServer
  require Logger

  @default_interval_ms 60_000
  @default_warn_bytes 100 * 1024 * 1024
  @default_warn_entries 1_000_000

  # Public API ---------------------------------------------------------

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Force one immediate poll. Returns count of tables observed."
  @spec poll_now() :: non_neg_integer()
  def poll_now do
    GenServer.call(__MODULE__, :poll_now, 30_000)
  end

  # Server callbacks ---------------------------------------------------

  @impl GenServer
  def init(opts) do
    cfg = build_config(opts)

    if cfg.enabled do
      Process.send_after(self(), :poll, cfg.interval_ms)
    end

    {:ok, cfg}
  end

  @impl GenServer
  def handle_info(:poll, cfg) do
    _ = do_poll(cfg)
    Process.send_after(self(), :poll, cfg.interval_ms)
    {:noreply, cfg}
  end

  @impl GenServer
  def handle_call(:poll_now, _from, cfg) do
    count = do_poll(cfg)
    {:reply, count, cfg}
  end

  # ---- private ----

  defp build_config(opts) do
    env = Application.get_env(:prismatic_telemetry, __MODULE__, [])

    %{
      enabled: Keyword.get(opts, :enabled, Keyword.get(env, :enabled, true)),
      interval_ms:
        Keyword.get(opts, :interval_ms, Keyword.get(env, :interval_ms, @default_interval_ms)),
      warn_bytes:
        Keyword.get(opts, :warn_bytes, Keyword.get(env, :warn_bytes, @default_warn_bytes)),
      warn_entries:
        Keyword.get(
          opts,
          :warn_entries,
          Keyword.get(env, :warn_entries, @default_warn_entries)
        )
    }
  end

  defp do_poll(cfg) do
    word_size = :erlang.system_info(:wordsize)
    tables = :ets.all()

    Enum.each(tables, fn table ->
      emit_for_table(table, word_size, cfg)
    end)

    length(tables)
  end

  defp emit_for_table(table, word_size, cfg) do
    info = :ets.info(table)

    if info != :undefined do
      size = Keyword.get(info, :size, 0)
      memory_words = Keyword.get(info, :memory, 0)
      memory_bytes = memory_words * word_size
      name = Keyword.get(info, :name, table)
      owner = Keyword.get(info, :owner)
      owner_name = registered_name_of(owner)
      type = Keyword.get(info, :type)

      :telemetry.execute(
        [:prismatic, :cache, :size],
        %{entries: size, memory_bytes: memory_bytes},
        %{name: name, type: type, owner_name: owner_name}
      )

      maybe_warn(name, size, memory_bytes, cfg)
    end
    # ZERO:RESCUE_OK - poller must never crash on dead/stale ETS table
  rescue
    _ -> :ok
  catch
    _, _ -> :ok
  end

  defp registered_name_of(pid) when is_pid(pid) do
    case Process.info(pid, :registered_name) do
      {:registered_name, name} when is_atom(name) and name != [] -> name
      _ -> nil
    end
    # ZERO:RESCUE_OK - Process.info on dead pid must not crash poller
  rescue
    _ -> nil
  catch
    _, _ -> nil
  end

  defp registered_name_of(_), do: nil

  defp maybe_warn(name, size, memory_bytes, cfg) do
    cond do
      memory_bytes > cfg.warn_bytes ->
        Logger.warning(
          "[ets-size-poller] table #{inspect(name)} memory=#{memory_bytes}B " <>
            "exceeds threshold #{cfg.warn_bytes}B"
        )

      size > cfg.warn_entries ->
        Logger.warning(
          "[ets-size-poller] table #{inspect(name)} entries=#{size} " <>
            "exceeds threshold #{cfg.warn_entries}"
        )

      true ->
        :ok
    end
  end
end
