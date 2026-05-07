defmodule Mix.Tasks.Logs.Search do
  @shortdoc "Search the persisted observability store by message text + filters."

  @moduledoc """
  Search by message text and structured filters (request_id, trace_id,
  case_id, fingerprint, level, subsystem, autoheal candidate, time
  range).

      mix logs.search "DBConnection.ConnectionError" --min-level error --since 1h
      mix logs.search --request-id Fs1WAbc... --json
      mix logs.search --autoheal-only --limit 25
  """

  use Mix.Task

  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Queries

  @switches [
    limit: :integer,
    level: :string,
    min_level: :string,
    subsystem: :string,
    request_id: :string,
    trace_id: :string,
    case_id: :string,
    fingerprint: :string,
    autoheal_only: :boolean,
    since: :string,
    until: :string,
    json: :boolean
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, args, _} = OptionParser.parse(argv, switches: @switches)
    Mix.Task.run("app.start")

    search_term = List.first(args)

    filters =
      []
      |> add_filter(:search, search_term)
      |> add_filter(:level, opt_level(opts, :level))
      |> add_filter(:min_level, opt_level(opts, :min_level))
      |> add_filter(:subsystem, opts[:subsystem])
      |> add_filter(:request_id, opts[:request_id])
      |> add_filter(:trace_id, opts[:trace_id])
      |> add_filter(:case_id, opts[:case_id])
      |> add_filter(:fingerprint, opts[:fingerprint])
      |> add_filter(:autoheal_only, opts[:autoheal_only])
      |> add_filter(:since, parse_time(opts[:since]))
      |> add_filter(:until, parse_time(opts[:until]))

    events =
      Queries.list(filters, limit: Keyword.get(opts, :limit, 100))

    if opts[:json] do
      Enum.each(events, fn %LogEvent{} = e -> IO.puts(Jason.encode!(LogEvent.to_map(e))) end)
    else
      Mix.shell().info("Found #{length(events)} events.")

      Enum.each(events, fn %LogEvent{} = e ->
        ts = e.timestamp && DateTime.to_iso8601(e.timestamp)
        level = e.level |> to_string() |> String.upcase() |> String.pad_trailing(5)
        IO.puts("#{ts} #{level} [#{e.subsystem || "-"}] #{e.message}")
      end)
    end
  end

  defp add_filter(filters, _key, nil), do: filters
  defp add_filter(filters, _key, false), do: filters
  defp add_filter(filters, _key, ""), do: filters
  defp add_filter(filters, key, value), do: [{key, value} | filters]

  defp opt_level(opts, key) do
    case Keyword.get(opts, key) do
      nil -> nil
      v -> parse_level(v)
    end
  end

  defp parse_level(s) when is_binary(s), do: String.to_existing_atom(s)
  defp parse_level(_), do: nil

  defp parse_time(nil), do: nil

  defp parse_time(spec) when is_binary(spec) do
    case Regex.run(~r/^(\d+)\s*([smhd])?$/i, spec) do
      [_, n, unit] -> relative_time(n, unit)
      _ -> parse_iso8601(spec)
    end
  end

  defp relative_time(n, unit) do
    seconds = String.to_integer(n) * unit_seconds(unit)
    DateTime.utc_now() |> DateTime.add(-seconds, :second)
  end

  @unit_seconds %{"s" => 1, "m" => 60, "h" => 3600, "d" => 86_400}
  defp unit_seconds(unit), do: Map.get(@unit_seconds, String.downcase(unit || "s"), 0)

  defp parse_iso8601(spec) do
    case DateTime.from_iso8601(spec) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end
end
