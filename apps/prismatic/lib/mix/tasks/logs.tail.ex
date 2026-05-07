defmodule Mix.Tasks.Logs.Tail do
  @shortdoc "Live-tail observability events from the persisted store or a log file."

  @moduledoc """
  Tail recent observability events.

  Default: read the most recent N events from Postgres (the persisted
  observability store) and exit. Use `--follow` for live polling.
  Use `--file [PATH]` to tail the dev FileSink instead.

  ## Flags

      --limit N           Number of events to print (default: 100).
      --follow            Live-poll for new events every 1s.
      --file [PATH]       Read from a FileSink log file. If PATH is omitted,
                          uses the current FileSink path.
      --level LEVEL       Only events at LEVEL (debug|info|warning|error|...).
      --min-level LEVEL   Only events at or above LEVEL.
      --subsystem NAME    Filter by `subsystem` metadata.
      --request-id ID     Filter by request_id.
      --trace-id ID       Filter by trace_id.
      --case-id ID        Filter by case_id.
      --fingerprint FP    Filter by fingerprint.
      --autoheal-only     Only autoheal candidates.
      --since DURATION    e.g. "5m", "2h", "1d" (relative to now).
      --json              Emit one event per line as JSON instead of pretty.

  ## Examples

      mix logs.tail
      mix logs.tail --limit 500 --min-level warning --follow
      mix logs.tail --request-id Fs1WAbc... --json
      mix logs.tail --file --follow
  """

  use Mix.Task

  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Queries

  @aliases [
    l: :limit,
    f: :follow,
    j: :json
  ]

  @switches [
    limit: :integer,
    follow: :boolean,
    file: :string,
    level: :string,
    min_level: :string,
    subsystem: :string,
    request_id: :string,
    trace_id: :string,
    case_id: :string,
    fingerprint: :string,
    autoheal_only: :boolean,
    since: :string,
    json: :boolean
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} = OptionParser.parse(argv, switches: @switches, aliases: @aliases)

    Mix.Task.run("app.start")

    cond do
      opts[:file] != nil -> tail_file(opts)
      opts[:follow] -> tail_db_follow(opts)
      true -> tail_db_once(opts)
    end
  end

  defp tail_db_once(opts) do
    opts
    |> build_filters()
    |> Queries.list(limit: Keyword.get(opts, :limit, 100))
    |> Enum.reverse()
    |> render_events(opts)
  end

  defp tail_db_follow(opts) do
    Mix.shell().info("[logs.tail] following Postgres event store. Ctrl-C to exit.")
    last_seen = follow_loop(opts, nil)
    _ = last_seen
    :ok
  end

  defp follow_loop(opts, last_ts) do
    filters =
      opts
      |> build_filters()
      |> maybe_after(last_ts)

    events =
      Queries.list(filters, limit: Keyword.get(opts, :limit, 200))
      |> Enum.reverse()

    render_events(events, opts)

    new_last =
      case List.last(events) do
        %LogEvent{timestamp: ts} -> ts
        _ -> last_ts
      end

    Process.sleep(1_000)
    follow_loop(opts, new_last)
  end

  defp maybe_after(filters, nil), do: filters
  defp maybe_after(filters, %DateTime{} = ts), do: [{:since, ts} | filters]

  defp tail_file(opts) do
    path = resolve_file_path(opts)

    if path == nil or not File.exists?(path) do
      Mix.shell().error("[logs.tail] file not found: #{inspect(path)}")
      exit({:shutdown, 1})
    end

    if opts[:follow] do
      Mix.shell().info("[logs.tail] tail -f #{path}")
      System.cmd("tail", ["-f", path], into: IO.stream(:stdio, :line))
    else
      limit = Keyword.get(opts, :limit, 100)
      {out, 0} = System.cmd("tail", ["-n", to_string(limit), path])
      IO.write(out)
    end
  end

  defp resolve_file_path(opts) do
    case Keyword.get(opts, :file) do
      "" <> p -> p
      true -> Prismatic.Observability.FileSink.current_path()
      _ -> Prismatic.Observability.FileSink.current_path()
    end
  end

  defp build_filters(opts) do
    []
    |> maybe_put(opts, :level, fn v -> {:level, parse_level(v)} end)
    |> maybe_put(opts, :min_level, fn v -> {:min_level, parse_level(v)} end)
    |> maybe_put(opts, :subsystem, fn v -> {:subsystem, v} end)
    |> maybe_put(opts, :request_id, fn v -> {:request_id, v} end)
    |> maybe_put(opts, :trace_id, fn v -> {:trace_id, v} end)
    |> maybe_put(opts, :case_id, fn v -> {:case_id, v} end)
    |> maybe_put(opts, :fingerprint, fn v -> {:fingerprint, v} end)
    |> maybe_put(opts, :autoheal_only, fn v -> {:autoheal_only, v} end)
    |> maybe_put(opts, :since, fn v -> {:since, parse_since(v)} end)
  end

  defp maybe_put(acc, opts, key, builder) do
    case Keyword.get(opts, key) do
      nil -> acc
      v -> [builder.(v) | acc]
    end
  end

  defp parse_level("debug"), do: :debug
  defp parse_level("info"), do: :info
  defp parse_level("notice"), do: :notice
  defp parse_level("warn"), do: :warning
  defp parse_level("warning"), do: :warning
  defp parse_level("error"), do: :error
  defp parse_level("critical"), do: :critical
  defp parse_level("alert"), do: :alert
  defp parse_level("emergency"), do: :emergency
  defp parse_level(_), do: :info

  defp parse_since(spec) when is_binary(spec) do
    case Regex.run(~r/^(\d+)\s*([smhd])?$/i, spec) do
      [_, n, unit] ->
        seconds =
          case String.downcase(unit || "s") do
            "s" -> String.to_integer(n)
            "m" -> String.to_integer(n) * 60
            "h" -> String.to_integer(n) * 3600
            "d" -> String.to_integer(n) * 86_400
            _ -> 0
          end

        DateTime.utc_now() |> DateTime.add(-seconds, :second)

      _ ->
        DateTime.utc_now() |> DateTime.add(-3600, :second)
    end
  end

  defp render_events(events, opts) do
    if opts[:json] do
      Enum.each(events, fn %LogEvent{} = e ->
        IO.puts(Jason.encode!(LogEvent.to_map(e)))
      end)
    else
      Enum.each(events, &render_pretty/1)
    end
  end

  defp render_pretty(%LogEvent{} = e) do
    ts = e.timestamp && DateTime.to_iso8601(e.timestamp)
    level = e.level |> to_string() |> String.upcase() |> String.pad_trailing(5)
    sub = e.subsystem || e.app || "-"

    correlation =
      [
        e.request_id && "req=#{short(e.request_id)}",
        e.trace_id && "trace=#{short(e.trace_id)}",
        e.case_id && "case=#{e.case_id}",
        e.fingerprint && "fp=#{e.fingerprint}"
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")

    IO.puts("#{ts} #{level} [#{sub}] #{correlation} #{single_line(e.message || "")}")
  end

  defp short(v) when is_binary(v) and byte_size(v) > 8, do: binary_part(v, 0, 8) <> "…"
  defp short(v) when is_binary(v), do: v
  defp short(_), do: ""

  defp single_line(s), do: String.replace(s, ~r/\r?\n+/, " ⏎ ")
end
