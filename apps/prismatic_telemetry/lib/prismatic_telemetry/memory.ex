defmodule PrismaticTelemetry.Memory do
  @moduledoc """
  BEAM memory snapshot + diagnostics.

  Stateless module — every call walks the live runtime. Use it from
  IEx, from `mix prismatic.memory.snapshot`, or from any health/dev
  route that needs a point-in-time picture of where memory is going.

  Captures:

    * `:erlang.memory/0` totals (process / system / atom / binary / code / ets)
    * top processes by heap memory
    * top processes by `:message_queue_len`
    * top processes retaining binary references
    * top ETS tables by bytes and entry count
    * port count
    * atom count vs atom-table limit

  Emits these telemetry events when `snapshot/1` runs:

    * `[:prismatic, :memory, :snapshot]` — totals
    * `[:prismatic, :memory, :top_process]` — per top process
    * `[:prismatic, :memory, :ets]` — per top ETS table

  Threshold logging (configurable via opts) emits `Logger.warning` when:

    * a single process exceeds `process_memory_warn_bytes` (default 50 MB)
    * a process queue exceeds `queue_warn_len` (default 1_000)
    * an ETS table exceeds `ets_warn_bytes` (default 100 MB)
    * binary retention exceeds `binary_warn_bytes` (default 200 MB)
  """

  require Logger

  @type process_summary :: %{
          pid: String.t(),
          registered_name: String.t() | nil,
          memory_bytes: non_neg_integer(),
          message_queue_len: non_neg_integer(),
          binary_count: non_neg_integer(),
          binary_bytes: non_neg_integer(),
          initial_call: String.t(),
          current_function: String.t()
        }

  @type ets_summary :: %{
          name: term(),
          table_id: term(),
          size: non_neg_integer(),
          memory_bytes: non_neg_integer(),
          owner: String.t() | nil,
          owner_name: String.t() | nil,
          type: atom(),
          protection: atom(),
          named_table?: boolean()
        }

  @type snapshot :: %{
          timestamp: DateTime.t(),
          node: node(),
          memory: map(),
          processes: %{
            count: non_neg_integer(),
            top_by_memory: [process_summary()],
            top_by_queue: [process_summary()],
            top_by_binary: [process_summary()]
          },
          ets: %{
            count: non_neg_integer(),
            top_by_memory: [ets_summary()],
            top_by_size: [ets_summary()]
          },
          ports: %{count: non_neg_integer()},
          atoms: %{count: non_neg_integer(), limit: non_neg_integer(), ratio: float()},
          warnings: [String.t()]
        }

  @default_opts %{
    top_n: 25,
    process_memory_warn_bytes: 50 * 1024 * 1024,
    queue_warn_len: 1_000,
    ets_warn_bytes: 100 * 1024 * 1024,
    binary_warn_bytes: 200 * 1024 * 1024,
    emit_telemetry: true
  }

  @doc """
  Capture a point-in-time snapshot.

  Options:

    * `:top_n` — how many top entries per category (default 25)
    * `:process_memory_warn_bytes` / `:queue_warn_len` /
      `:ets_warn_bytes` / `:binary_warn_bytes` — threshold knobs
    * `:emit_telemetry` — set to `false` to suppress telemetry events
  """
  @spec snapshot(keyword() | map()) :: snapshot()
  def snapshot(opts \\ []) do
    config = build_opts(opts)
    memory = :erlang.memory() |> Enum.into(%{})
    processes = collect_processes(config)
    ets = collect_ets(config)
    ports = collect_ports()
    atoms = collect_atoms()

    snapshot = %{
      timestamp: DateTime.utc_now(),
      node: Node.self(),
      memory: memory,
      processes: processes,
      ets: ets,
      ports: ports,
      atoms: atoms,
      warnings: []
    }

    snapshot = annotate_warnings(snapshot, config)

    if config.emit_telemetry, do: emit_telemetry(snapshot)
    log_warnings(snapshot.warnings)

    snapshot
  end

  @doc """
  Force a global garbage collection across all live processes.

  Useful before snapshotting to distinguish *retained* memory from
  uncollected garbage. Returns the number of processes that were GC'd.
  """
  @spec gc_all() :: non_neg_integer()
  def gc_all do
    Process.list()
    |> Enum.reduce(0, fn pid, acc ->
      if :erlang.garbage_collect(pid), do: acc + 1, else: acc
    end)
  end

  @doc """
  Render a snapshot as a human-readable multi-line string. Suitable
  for `Mix.shell().info/1` and IEx output.
  """
  @spec format_text(snapshot()) :: iodata()
  def format_text(snap) do
    [
      "==== BEAM Memory Snapshot ====\n",
      "Node:        ", to_string(snap.node), "\n",
      "Timestamp:   ", DateTime.to_iso8601(snap.timestamp), "\n",
      "\n",
      "--- :erlang.memory ---\n",
      format_memory_totals(snap.memory),
      "\n",
      "Processes:   ", to_string(snap.processes.count), " live\n",
      "ETS tables:  ", to_string(snap.ets.count), "\n",
      "Ports:       ", to_string(snap.ports.count), "\n",
      "Atoms:       ", to_string(snap.atoms.count),
      " / ", to_string(snap.atoms.limit),
      " (",
      :io_lib.format("~.2f", [snap.atoms.ratio * 100]),
      "%)\n",
      "\n",
      "--- Top processes by memory ---\n",
      format_processes(snap.processes.top_by_memory, :memory_bytes),
      "\n--- Top processes by message queue ---\n",
      format_processes(snap.processes.top_by_queue, :message_queue_len),
      "\n--- Top processes by binary retention ---\n",
      format_processes(snap.processes.top_by_binary, :binary_bytes),
      "\n--- Top ETS tables by memory ---\n",
      format_ets(snap.ets.top_by_memory, :memory_bytes),
      "\n--- Top ETS tables by entry count ---\n",
      format_ets(snap.ets.top_by_size, :size),
      "\n",
      format_warnings(snap.warnings)
    ]
  end

  @doc """
  Encode a snapshot as JSON-safe map (PIDs and refs are stringified).
  Pair with `Jason.encode!/2` for export.
  """
  @spec to_json_safe(snapshot()) :: map()
  def to_json_safe(snap) do
    %{
      "timestamp" => DateTime.to_iso8601(snap.timestamp),
      "node" => to_string(snap.node),
      "memory" => Map.new(snap.memory, fn {k, v} -> {Atom.to_string(k), v} end),
      "processes" => %{
        "count" => snap.processes.count,
        "top_by_memory" => Enum.map(snap.processes.top_by_memory, &process_to_json/1),
        "top_by_queue" => Enum.map(snap.processes.top_by_queue, &process_to_json/1),
        "top_by_binary" => Enum.map(snap.processes.top_by_binary, &process_to_json/1)
      },
      "ets" => %{
        "count" => snap.ets.count,
        "top_by_memory" => Enum.map(snap.ets.top_by_memory, &ets_to_json/1),
        "top_by_size" => Enum.map(snap.ets.top_by_size, &ets_to_json/1)
      },
      "ports" => snap.ports,
      "atoms" => snap.atoms,
      "warnings" => snap.warnings
    }
  end

  @doc """
  Write a snapshot as JSON to `tmp/memory/<timestamp>-snapshot.json`
  (relative to the current working directory). Creates the directory
  if needed. Returns `{:ok, path}` or `{:error, reason}`.
  """
  @spec write_json(snapshot(), keyword()) :: {:ok, Path.t()} | {:error, term()}
  def write_json(snap, opts \\ []) do
    dir = Keyword.get(opts, :dir, Path.join([File.cwd!(), "tmp", "memory"]))

    with :ok <- File.mkdir_p(dir),
         {:ok, encoded} <- Jason.encode(to_json_safe(snap), pretty: true) do
      filename = build_filename(snap)
      path = Path.join(dir, filename)

      case File.write(path, encoded) do
        :ok -> {:ok, path}
        err -> err
      end
    end
  end

  # ---- private: collection ----

  defp build_opts(opts) when is_list(opts), do: build_opts(Map.new(opts))

  defp build_opts(opts) when is_map(opts) do
    Map.merge(@default_opts, opts)
  end

  defp collect_processes(config) do
    pids = Process.list()

    summaries =
      pids
      |> Enum.map(&summarize_process/1)
      |> Enum.reject(&is_nil/1)

    %{
      count: length(pids),
      top_by_memory:
        summaries
        |> Enum.sort_by(& &1.memory_bytes, :desc)
        |> Enum.take(config.top_n),
      top_by_queue:
        summaries
        |> Enum.sort_by(& &1.message_queue_len, :desc)
        |> Enum.take(config.top_n),
      top_by_binary:
        summaries
        |> Enum.sort_by(& &1.binary_bytes, :desc)
        |> Enum.take(config.top_n)
    }
  end

  defp summarize_process(pid) when is_pid(pid) do
    keys = [
      :memory,
      :message_queue_len,
      :registered_name,
      :initial_call,
      :current_function,
      :binary
    ]

    case Process.info(pid, keys) do
      nil ->
        nil

      info ->
        binary_refs = Keyword.get(info, :binary, [])
        binary_bytes = Enum.reduce(binary_refs, 0, fn {_id, size, _refc}, acc -> acc + size end)

        %{
          pid: inspect(pid),
          registered_name: registered_name(Keyword.get(info, :registered_name)),
          memory_bytes: Keyword.get(info, :memory, 0),
          message_queue_len: Keyword.get(info, :message_queue_len, 0),
          binary_count: length(binary_refs),
          binary_bytes: binary_bytes,
          initial_call: format_mfa(Keyword.get(info, :initial_call)),
          current_function: format_mfa(Keyword.get(info, :current_function))
        }
    end
    # ZERO:RESCUE_OK - process snapshot on dying pid must not crash poller
  rescue
    _ -> nil
  catch
    _, _ -> nil
  end

  defp registered_name([]), do: nil
  defp registered_name(name) when is_atom(name), do: Atom.to_string(name)
  defp registered_name(_), do: nil

  defp format_mfa({m, f, a}) when is_atom(m) and is_atom(f), do: "#{inspect(m)}.#{f}/#{a}"
  defp format_mfa(_), do: ""

  defp collect_ets(config) do
    tables = :ets.all()
    word_size = :erlang.system_info(:wordsize)

    summaries =
      tables
      |> Enum.map(&summarize_ets(&1, word_size))
      |> Enum.reject(&is_nil/1)

    %{
      count: length(tables),
      top_by_memory:
        summaries
        |> Enum.sort_by(& &1.memory_bytes, :desc)
        |> Enum.take(config.top_n),
      top_by_size:
        summaries
        |> Enum.sort_by(& &1.size, :desc)
        |> Enum.take(config.top_n)
    }
  end

  defp summarize_ets(table, word_size) do
    info = :ets.info(table)

    if info == :undefined do
      nil
    else
      memory_words = Keyword.get(info, :memory, 0)
      owner = Keyword.get(info, :owner)
      owner_name = ets_owner_name(owner)

      %{
        name: Keyword.get(info, :name, table),
        table_id: inspect(table),
        size: Keyword.get(info, :size, 0),
        memory_bytes: memory_words * word_size,
        owner: if(is_pid(owner), do: inspect(owner), else: nil),
        owner_name: owner_name,
        type: Keyword.get(info, :type),
        protection: Keyword.get(info, :protection),
        named_table?: Keyword.get(info, :named_table, false)
      }
    end
    # ZERO:RESCUE_OK - ETS snapshot on dying table must not crash poller
  rescue
    _ -> nil
  catch
    _, _ -> nil
  end

  defp ets_owner_name(pid) when is_pid(pid) do
    case Process.info(pid, :registered_name) do
      {:registered_name, name} when is_atom(name) and name != [] -> Atom.to_string(name)
      _ -> nil
    end
    # ZERO:RESCUE_OK - Process.info on dead pid must not crash poller
  rescue
    _ -> nil
  catch
    _, _ -> nil
  end

  defp ets_owner_name(_), do: nil

  defp collect_ports do
    %{count: length(:erlang.ports())}
  end

  defp collect_atoms do
    count = :erlang.system_info(:atom_count)
    limit = :erlang.system_info(:atom_limit)
    ratio = if limit > 0, do: count / limit, else: 0.0

    %{count: count, limit: limit, ratio: ratio}
  end

  # ---- private: warnings + telemetry ----

  defp annotate_warnings(snap, config) do
    warnings =
      []
      |> add_warning(
        snap.processes.top_by_memory
        |> Enum.find(&(&1.memory_bytes > config.process_memory_warn_bytes)),
        fn p ->
          "process #{p.pid} (#{p.registered_name || p.initial_call}) memory=#{p.memory_bytes}B exceeds #{config.process_memory_warn_bytes}B"
        end
      )
      |> add_warning(
        snap.processes.top_by_queue
        |> Enum.find(&(&1.message_queue_len > config.queue_warn_len)),
        fn p ->
          "process #{p.pid} (#{p.registered_name || p.initial_call}) message_queue_len=#{p.message_queue_len} exceeds #{config.queue_warn_len}"
        end
      )
      |> add_warning(
        snap.ets.top_by_memory
        |> Enum.find(&(&1.memory_bytes > config.ets_warn_bytes)),
        fn t ->
          "ETS table #{inspect(t.name)} memory=#{t.memory_bytes}B exceeds #{config.ets_warn_bytes}B"
        end
      )
      |> add_warning(
        if Map.get(snap.memory, :binary, 0) > config.binary_warn_bytes do
          %{bytes: snap.memory.binary, threshold: config.binary_warn_bytes}
        end,
        fn %{bytes: b, threshold: t} ->
          "binary retention=#{b}B exceeds #{t}B"
        end
      )

    %{snap | warnings: Enum.reverse(warnings)}
  end

  defp add_warning(acc, nil, _builder), do: acc
  defp add_warning(acc, value, builder), do: [builder.(value) | acc]

  defp emit_telemetry(snap) do
    :telemetry.execute(
      [:prismatic, :memory, :snapshot],
      Map.put(snap.memory, :process_count, snap.processes.count),
      %{node: snap.node, ets_count: snap.ets.count, port_count: snap.ports.count}
    )

    Enum.each(snap.processes.top_by_memory, fn p ->
      :telemetry.execute(
        [:prismatic, :memory, :top_process],
        %{
          memory_bytes: p.memory_bytes,
          message_queue_len: p.message_queue_len,
          binary_bytes: p.binary_bytes
        },
        %{
          pid: p.pid,
          registered_name: p.registered_name,
          initial_call: p.initial_call
        }
      )
    end)

    Enum.each(snap.ets.top_by_memory, fn t ->
      :telemetry.execute(
        [:prismatic, :memory, :ets],
        %{memory_bytes: t.memory_bytes, size: t.size},
        %{name: inspect(t.name), owner: t.owner_name, type: t.type}
      )
    end)

    :ok
  end

  defp log_warnings([]), do: :ok

  defp log_warnings(warnings) do
    Enum.each(warnings, fn w -> Logger.warning("[memory] " <> w) end)
  end

  # ---- private: formatting ----

  defp format_memory_totals(memory) do
    keys = [:total, :processes, :processes_used, :system, :atom, :atom_used, :binary, :code, :ets]

    keys
    |> Enum.map(fn k ->
      label = k |> Atom.to_string() |> String.pad_trailing(16)
      bytes = Map.get(memory, k, 0)
      [label, ": ", format_bytes(bytes), "\n"]
    end)
  end

  defp format_processes(list, sort_key) do
    Enum.map(list, fn p ->
      [
        "  ",
        String.pad_trailing(p.pid, 14),
        " ",
        String.pad_trailing(p.registered_name || p.initial_call, 50),
        " ",
        format_metric(p, sort_key),
        "\n"
      ]
    end)
  end

  defp format_metric(p, :memory_bytes), do: format_bytes(p.memory_bytes)
  defp format_metric(p, :message_queue_len), do: "queue=#{p.message_queue_len}"
  defp format_metric(p, :binary_bytes), do: format_bytes(p.binary_bytes)

  defp format_ets(list, sort_key) do
    Enum.map(list, fn t ->
      label = inspect(t.name) |> String.slice(0, 40) |> String.pad_trailing(40)
      owner = t.owner_name || t.owner || ""

      metric =
        case sort_key do
          :memory_bytes -> format_bytes(t.memory_bytes)
          :size -> "entries=#{t.size}"
        end

      ["  ", label, " ", String.pad_trailing(owner, 30), " ", metric, "\n"]
    end)
  end

  defp format_warnings([]), do: ""

  defp format_warnings(list) do
    [
      "\n--- WARNINGS (",
      to_string(length(list)),
      ") ---\n",
      Enum.map(list, fn w -> ["  ! ", w, "\n"] end)
    ]
  end

  defp format_bytes(b) when is_integer(b) and b >= 1024 * 1024 * 1024 do
    :io_lib.format("~.2f GB", [b / (1024 * 1024 * 1024)]) |> IO.iodata_to_binary()
  end

  defp format_bytes(b) when is_integer(b) and b >= 1024 * 1024 do
    :io_lib.format("~.2f MB", [b / (1024 * 1024)]) |> IO.iodata_to_binary()
  end

  defp format_bytes(b) when is_integer(b) and b >= 1024 do
    :io_lib.format("~.2f KB", [b / 1024]) |> IO.iodata_to_binary()
  end

  defp format_bytes(b) when is_integer(b), do: "#{b} B"
  defp format_bytes(_), do: "?"

  defp process_to_json(p), do: p

  defp ets_to_json(t) do
    %{t | name: inspect(t.name), type: to_string_safe(t.type), protection: to_string_safe(t.protection)}
  end

  defp to_string_safe(a) when is_atom(a), do: Atom.to_string(a)
  defp to_string_safe(t), do: inspect(t)

  defp build_filename(snap) do
    iso = DateTime.to_iso8601(snap.timestamp) |> String.replace([":", "."], "-")
    "#{iso}-snapshot.json"
  end
end
