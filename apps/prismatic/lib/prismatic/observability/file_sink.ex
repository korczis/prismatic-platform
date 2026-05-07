defmodule Prismatic.Observability.FileSink do
  @moduledoc """
  Filesystem multiplex for the observability event stream.

  Writes a human-readable text line for every accepted event to a
  timestamped file under `tmp/logs/` (or another configured directory).

  Audience: developers debugging locally with `tail -f`, `grep`,
  `ripgrep`. Format is intentionally line-oriented and self-describing
  so jq/awk are unnecessary in dev.

  ## Defaults

    * **Enabled by default** in `:dev`
    * **Disabled by default** in `:test` (set
      `config :prismatic, Prismatic.Observability.FileSink, enabled: true`
      to opt in)
    * **Disabled by default** in `:prod` — use the JSON formatter +
      Postgres persistence instead. Operators that want a local file
      can opt in.

  ## Layout

      tmp/logs/2026-05-07T01-42-13.482Z-prismatic-dev.log

  Filenames embed the boot timestamp so each `mix phx.server` run
  gets its own log file. Rotation triggers on size; old files are
  pruned to `max_files`.

  ## Line format

      2026-05-07T01:42:13.482Z INFO  [prismatic.osint] pid=#PID<0.421.0> req=Fs1W… case=DD-123 sources_initializer:223 Loaded sources count=27332 expected=27332

  ## Failure handling

  A write failure is reported once via `:logger.warning/2` and then
  the sink switches to `:degraded` mode where it skips writes. This
  prevents recursive log death (sink emits a log → handler enqueues →
  sink fails → emits another log → …).
  """

  use GenServer

  alias Prismatic.Observability.LogEvent

  @default_dir "tmp/logs"
  @default_max_bytes 25_000_000
  @default_max_files 20
  @default_basename "prismatic"

  defstruct enabled: true,
            mode: :ok,
            io: nil,
            path: nil,
            written_bytes: 0,
            max_bytes: @default_max_bytes,
            max_files: @default_max_files,
            dir: @default_dir,
            env: :dev,
            basename: @default_basename,
            warned: false

  # ---------------------------------------------------------------- API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Append an event to the current file. Non-blocking, no return value."
  @spec write(LogEvent.t()) :: :ok
  def write(%LogEvent{} = event) do
    case :erlang.whereis(__MODULE__) do
      :undefined -> :ok
      pid -> send(pid, {:write, event}) && :ok
    end
  rescue
    _ -> :ok
  end

  @doc "Returns the current log file path, or nil if disabled / not yet open."
  @spec current_path() :: String.t() | nil
  def current_path do
    case :erlang.whereis(__MODULE__) do
      :undefined -> nil
      _ -> GenServer.call(__MODULE__, :current_path, 5_000)
    end
  end

  @doc """
  Returns sorted list of `{path, size_bytes}` for all log files in the
  configured directory.
  """
  @spec list_files() :: [{String.t(), non_neg_integer()}]
  def list_files do
    case :erlang.whereis(__MODULE__) do
      :undefined -> []
      _ -> GenServer.call(__MODULE__, :list_files, 5_000)
    end
  end

  @doc "Delete all files in the FileSink directory except the active one."
  @spec clean() :: {:ok, removed :: non_neg_integer()}
  def clean do
    case :erlang.whereis(__MODULE__) do
      :undefined -> {:ok, 0}
      _ -> GenServer.call(__MODULE__, :clean, 30_000)
    end
  end

  @doc """
  Returns true if the sink is enabled in the current mix env.
  Static — does not consult Application env so it can be called before
  the GenServer starts.
  """
  @spec default_enabled?(atom()) :: boolean()
  def default_enabled?(:dev), do: true
  def default_enabled?(:test), do: false
  def default_enabled?(:prod), do: false
  def default_enabled?(_), do: false

  # ---------------------------------------------------------------- Server

  @impl true
  def init(opts) do
    env = Keyword.get(opts, :env, mix_env())
    cfg = config_for(env, opts)

    state = %__MODULE__{
      enabled: cfg.enabled,
      max_bytes: cfg.rotation.max_bytes,
      max_files: cfg.rotation.max_files,
      dir: cfg.dir,
      env: env,
      basename: cfg.basename
    }

    state =
      if state.enabled do
        case open_new_file(state) do
          {:ok, opened} ->
            announce_path(opened.path, env)
            opened

          {:error, reason} ->
            warn_once(state, reason)
        end
      else
        state
      end

    {:ok, state}
  end

  @impl true
  def handle_info({:write, %LogEvent{} = event}, state) do
    if state.enabled and state.mode == :ok do
      handle_write(event, state)
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_other, state), do: {:noreply, state}

  @impl true
  def handle_call(:current_path, _from, state), do: {:reply, state.path, state}
  def handle_call(:list_files, _from, state), do: {:reply, do_list_files(state.dir), state}

  def handle_call(:clean, _from, state) do
    keep = state.path

    {removed, _} =
      do_list_files(state.dir)
      |> Enum.reject(fn {p, _} -> p == keep end)
      |> Enum.reduce({0, nil}, fn {path, _size}, {n, _} ->
        case File.rm(path) do
          :ok -> {n + 1, nil}
          _ -> {n, nil}
        end
      end)

    {:reply, {:ok, removed}, state}
  end

  # ---------------------------------------------------------------- write path

  defp handle_write(event, state) do
    line = format_line(event)
    line_size = byte_size(line)

    # Use `:file.write/2` (Erlang low-level) because the file was
    # opened with `:raw` — `IO.write/2` would call into `:io.request/3`
    # which has no clause for raw file handles and crashes the
    # GenServer (was the production issue in 2026-05-07 dev probe:
    # all tmp/logs/*.log files staying at 0 bytes).
    case :file.write(state.io, line) do
      :ok ->
        new_state = %{state | written_bytes: state.written_bytes + line_size}

        if new_state.written_bytes >= new_state.max_bytes do
          {:noreply, rotate(new_state)}
        else
          {:noreply, new_state}
        end

      {:error, reason} ->
        {:noreply, warn_once(state, reason)}
    end
  rescue
    e -> {:noreply, warn_once(state, Exception.message(e))}
  end

  defp rotate(state) do
    _ = if state.io, do: File.close(state.io)

    case open_new_file(%{state | written_bytes: 0, path: nil, io: nil}) do
      {:ok, opened} ->
        prune(opened)

      {:error, reason} ->
        warn_once(state, reason)
    end
  end

  defp open_new_file(state) do
    File.mkdir_p!(state.dir)

    path = build_path(state.dir, state.basename, state.env)

    # `:delayed_write` with defaults uses a ~64KB buffer + ~2s delay,
    # which means a low-volume dev session can leave the file at 0
    # bytes for minutes (or until BEAM exit). Use an explicit short
    # buffer (1KB / 1s) so files become visible to `tail -f` and
    # `mix logs.tail --file --follow` quickly.
    case File.open(path, [:append, :binary, :raw, {:delayed_write, 1024, 1000}]) do
      {:ok, io} ->
        {:ok, %{state | io: io, path: path, written_bytes: 0, mode: :ok}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp prune(state) do
    files = do_list_files(state.dir)

    if length(files) > state.max_files do
      to_delete = Enum.drop(files, state.max_files)
      Enum.each(to_delete, fn {path, _} -> File.rm(path) end)
    end

    state
  end

  defp build_path(dir, basename, env) do
    iso = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(":", "-")
    Path.join(dir, "#{iso}-#{basename}-#{env}.log")
  end

  defp path_with_size(dir, name) do
    path = Path.join(dir, name)

    size =
      case File.stat(path) do
        {:ok, %{size: s}} -> s
        _ -> 0
      end

    {path, size}
  end

  defp do_list_files(dir) do
    case File.ls(dir) do
      {:ok, names} ->
        names
        |> Enum.filter(&String.ends_with?(&1, ".log"))
        |> Enum.map(&path_with_size(dir, &1))
        |> Enum.sort_by(fn {p, _} -> p end, :desc)

      _ ->
        []
    end
  end

  # ---------------------------------------------------------------- formatting

  defp format_line(%LogEvent{} = e) do
    [
      header_iodata(e),
      correlation_iodata(e),
      ?\s,
      e.module || "-",
      maybe_pair(":", e.line && to_string(e.line)),
      ?\s,
      sanitize(e.message || ""),
      trailer_iodata(e),
      ?\n
    ]
    |> IO.iodata_to_binary()
  end

  # Three small helpers below split the line into stable column groups
  # — keeps each function under cyclomatic 9 while preserving the
  # exact byte-for-byte output.
  defp header_iodata(e) do
    [
      iso8601_ms(e.timestamp || DateTime.utc_now()),
      ?\s,
      level_label(e.level),
      ?\s,
      ?[,
      e.subsystem || e.app || "-",
      ?],
      ?\s,
      "pid=",
      e.pid || "-"
    ]
  end

  defp correlation_iodata(e) do
    [
      maybe_pair(" req=", short(e.request_id)),
      maybe_pair(" trace=", short(e.trace_id)),
      maybe_pair(" case=", e.case_id),
      maybe_pair(" user=", e.user_id)
    ]
  end

  defp trailer_iodata(e) do
    [
      maybe_pair(" duration_ms=", e.duration_ms && to_string(e.duration_ms)),
      maybe_pair(" status=", e.status && to_string(e.status)),
      maybe_pair(" fingerprint=", e.fingerprint)
    ]
  end

  # Pre-built 5-char labels keep the format columns aligned. Map
  # lookup keeps cyclomatic complexity flat (was 11 before, now 1).
  @level_labels %{
    emergency: "EMERG",
    alert: "ALERT",
    critical: "CRIT ",
    error: "ERROR",
    warning: "WARN ",
    warn: "WARN ",
    notice: "NOTIC",
    info: "INFO ",
    debug: "DEBUG"
  }

  defp level_label(nil), do: "INFO "

  defp level_label(level) do
    Map.get_lazy(@level_labels, level, fn ->
      level |> to_string() |> String.upcase() |> String.pad_trailing(5)
    end)
  end

  defp maybe_pair(_label, nil), do: ""
  defp maybe_pair(_label, ""), do: ""
  defp maybe_pair(_label, false), do: ""
  defp maybe_pair(label, value), do: [label, value]

  defp short(nil), do: nil
  defp short(""), do: nil
  defp short(v) when is_binary(v) and byte_size(v) > 8, do: binary_part(v, 0, 8) <> "…"
  defp short(v) when is_binary(v), do: v

  defp sanitize(str) when is_binary(str) do
    String.replace(str, ~r/\r?\n+/, " ⏎ ")
  end

  defp iso8601_ms(%DateTime{} = dt) do
    {micro, _} = dt.microsecond
    ms = div(micro, 1000)

    :io_lib.format(
      ~c"~4..0B-~2..0B-~2..0BT~2..0B:~2..0B:~2..0B.~3..0BZ",
      [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, ms]
    )
    |> IO.iodata_to_binary()
  end

  # ---------------------------------------------------------------- config / lifecycle

  defp config_for(env, opts) do
    app_cfg = Application.get_env(:prismatic, __MODULE__, [])

    enabled =
      Keyword.get(
        opts,
        :enabled,
        Keyword.get(app_cfg, :enabled, default_enabled?(env))
      )

    dir = Keyword.get(opts, :dir, Keyword.get(app_cfg, :dir, @default_dir))

    rotation_opts = Keyword.get(app_cfg, :rotation, [])

    rotation = %{
      max_bytes:
        Keyword.get(opts, :max_bytes, Keyword.get(rotation_opts, :max_bytes, @default_max_bytes)),
      max_files:
        Keyword.get(opts, :max_files, Keyword.get(rotation_opts, :max_files, @default_max_files))
    }

    basename = Keyword.get(opts, :basename, Keyword.get(app_cfg, :basename, @default_basename))

    %{enabled: enabled, dir: dir, rotation: rotation, basename: basename}
  end

  defp announce_path(path, env) do
    # bare_log avoids re-entering our own handler tree.
    :logger.info("[observability.file_sink] dev log file: ~ts (env=~p)", [path, env])
  end

  defp warn_once(%{warned: true} = state, _reason), do: state

  defp warn_once(state, reason) do
    :logger.warning(
      "[observability.file_sink] write failure (~p) — switching to degraded mode (no file output)",
      [reason]
    )

    # Close the underlying file handle BEFORE dropping the reference
    # so we don't leak an fd for the lifetime of the GenServer
    # (which is `:permanent` under the supervisor). Best-effort close
    # — if it errors we already logged the upstream issue.
    if state.io do
      _ = :file.close(state.io)
    end

    %{state | mode: :degraded, warned: true, io: nil}
  end

  defp mix_env do
    if Code.ensure_loaded?(Mix) and function_exported?(Mix, :env, 0) do
      Mix.env()
    else
      Application.get_env(:prismatic, :env, :prod)
    end
  end
end
