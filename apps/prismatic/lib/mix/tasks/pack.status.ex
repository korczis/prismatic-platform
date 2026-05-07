defmodule Mix.Tasks.Pack.Status do
  @moduledoc """
  Lists recent source archives with metadata.

  Displays archives created by the pack-sources system with their
  size, creation date, and manifest information if available.

  ## Usage

      mix pack.status
      mix pack.status --limit 10
      mix pack.status --dir ./archives
      mix pack.status --json

  ## Options

      --limit N     Number of archives to show (default: 5)
      --dir PATH    Directory to search (default: current directory)
      --json        Output as JSON for scripting
      --verbose     Show full manifest details
  """

  use Mix.Task

  @shortdoc "List recent source archives"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          limit: :integer,
          dir: :string,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [
          l: :limit,
          d: :dir,
          j: :json,
          v: :verbose
        ]
      )

    limit = Map.get(opts, :limit, 5)
    dir = opts[:dir] || "."
    json_output = Map.get(opts, :json, false)
    verbose = Map.get(opts, :verbose, false)

    archives = find_archives(dir, limit)

    if json_output do
      output_json(archives)
    else
      output_table(archives, verbose)
    end
  end

  defp find_archives(dir, limit) do
    pattern = Path.join(dir, "prismatic-platform-*.zip")

    Path.wildcard(pattern)
    |> Enum.map(&archive_info/1)
    |> Enum.sort_by(& &1.modified, {:desc, DateTime})
    |> Enum.take(limit)
  end

  defp archive_info(path) do
    stat = File.stat!(path)
    manifest_path = String.replace(path, ".zip", ".manifest.json")

    manifest =
      if File.exists?(manifest_path) do
        case File.read(manifest_path) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, data} -> data
              _ -> nil
            end

          _ ->
            nil
        end
      else
        nil
      end

    %{
      path: path,
      name: Path.basename(path),
      size: stat.size,
      size_human: format_size(stat.size),
      modified: stat.mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC"),
      manifest: manifest,
      has_manifest: manifest != nil
    }
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)} KB"

  defp format_size(bytes) when bytes < 1024 * 1024 * 1024,
    do: "#{Float.round(bytes / (1024 * 1024), 1)} MB"

  defp format_size(bytes), do: "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"

  defp output_json(archives) do
    data =
      Enum.map(archives, fn archive ->
        %{
          name: archive.name,
          path: archive.path,
          size_bytes: archive.size,
          size_human: archive.size_human,
          modified: DateTime.to_iso8601(archive.modified),
          has_manifest: archive.has_manifest,
          quality_score: get_in(archive.manifest, ["quality", "score"]),
          file_count: get_in(archive.manifest, ["stats", "file_count"])
        }
      end)

    IO.puts(Jason.encode!(data, pretty: true))
  end

  defp output_table(archives, verbose) do
    Mix.shell().info("\n#{IO.ANSI.cyan()}Recent Source Archives#{IO.ANSI.reset()}")
    Mix.shell().info(String.duplicate("─", 70))

    if Enum.empty?(archives) do
      Mix.shell().info("#{IO.ANSI.yellow()}No archives found#{IO.ANSI.reset()}")
    else
      Enum.each(archives, fn archive ->
        output_archive(archive, verbose)
      end)

      Mix.shell().info(String.duplicate("─", 70))
      total_size = archives |> Enum.map(& &1.size) |> Enum.sum()
      Mix.shell().info("Total: #{length(archives)} archives, #{format_size(total_size)}")
    end

    Mix.shell().info("")
  end

  defp output_archive(archive, verbose) do
    # Status icon
    icon = if archive.has_manifest, do: "#{IO.ANSI.green()}●#{IO.ANSI.reset()}", else: "○"

    # Quality badge
    quality =
      case get_in(archive.manifest, ["quality", "score"]) do
        score when is_number(score) and score == 100 ->
          "#{IO.ANSI.green()}[100/100]#{IO.ANSI.reset()}"

        score when is_number(score) and score >= 95 ->
          "#{IO.ANSI.yellow()}[#{score}/100]#{IO.ANSI.reset()}"

        score when is_number(score) ->
          "#{IO.ANSI.red()}[#{score}/100]#{IO.ANSI.reset()}"

        _ ->
          ""
      end

    # Mode from filename
    mode =
      cond do
        String.contains?(archive.name, "-fast-") -> "fast"
        String.contains?(archive.name, "-full-") -> "full"
        true -> "standard"
      end

    # Time ago
    time_ago = format_time_ago(archive.modified)

    Mix.shell().info("#{icon} #{IO.ANSI.bright()}#{archive.name}#{IO.ANSI.reset()} #{quality}")

    Mix.shell().info(
      "  #{IO.ANSI.faint()}#{archive.size_human} | #{mode} | #{time_ago}#{IO.ANSI.reset()}"
    )

    if verbose && archive.manifest do
      file_count = get_in(archive.manifest, ["stats", "file_count"]) || "?"
      git_commit = get_in(archive.manifest, ["git", "commit"]) || "?"

      Mix.shell().info(
        "  #{IO.ANSI.faint()}Files: #{file_count} | Commit: #{git_commit}#{IO.ANSI.reset()}"
      )

      # Show mycelial evolution options if present
      mycelial = archive.manifest["mycelial_evolution"]

      if mycelial do
        enabled =
          [:garden, :session_context, :mycelial_patterns, :osint_sources]
          |> Enum.filter(fn key -> mycelial[Atom.to_string(key)] == true end)
          |> Enum.map(&Atom.to_string/1)
          |> Enum.join(", ")

        if enabled != "" do
          Mix.shell().info("  #{IO.ANSI.faint()}Mycelial: #{enabled}#{IO.ANSI.reset()}")
        end
      end
    end

    Mix.shell().info("")
  end

  defp format_time_ago(datetime) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, datetime, :second)

    cond do
      diff < 60 -> "just now"
      diff < 3600 -> "#{div(diff, 60)} minutes ago"
      diff < 86_400 -> "#{div(diff, 3600)} hours ago"
      diff < 604_800 -> "#{div(diff, 86400)} days ago"
      true -> Calendar.strftime(datetime, "%Y-%m-%d")
    end
  end
end
