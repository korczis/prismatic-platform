defmodule Mix.Tasks.Context do
  @moduledoc """
  Mix tasks for session context management with mycelial compression.

  ## Tasks

      mix context.load [session_id]    # Load session context
      mix context.save <session_id>    # Save session context (reads from stdin)
      mix context.list                 # List all sessions
      mix context.compress             # Compress old sessions
      mix context.stats                # Show compression statistics
      mix context.benchmark            # Run compression benchmark

  """

  use Mix.Task

  @shortdoc "Session context management tasks"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Context.Benchmark.run(arg_1)
    result

    iex> Mix.Tasks.Context.Benchmark.run(arg_2)
    result

    iex> Mix.Tasks.Context.Benchmark.run(arg_3)
    result
  """
  def run(args) do
    case args do
      ["load" | rest] -> Mix.Tasks.Context.Load.run(rest)
      ["save" | rest] -> Mix.Tasks.Context.Save.run(rest)
      ["list" | rest] -> Mix.Tasks.Context.List.run(rest)
      ["compress" | rest] -> Mix.Tasks.Context.Compress.run(rest)
      ["stats" | rest] -> Mix.Tasks.Context.Stats.run(rest)
      ["benchmark" | rest] -> Mix.Tasks.Context.Benchmark.run(rest)
      _ ->
        Mix.shell().info("""
        Usage: mix context <command> [args]

        Commands:
          load [session_id]    Load session context (latest if no ID given)
          save <session_id>    Save session context (reads from stdin)
          list                 List all sessions
          compress             Compress old sessions
          stats                Show compression statistics
          benchmark            Run compression benchmark
        """)
    end
  end
end

defmodule Mix.Tasks.Context.Load do
  @moduledoc """
  Load a session context with automatic decompression.

  ## Usage

      mix context.load                    # Load latest session
      mix context.load 2025-12-05-mission # Load specific session

  ## Options

      --metadata-only   Only show metadata, not content
      --json            Output as JSON

  """

  use Mix.Task

  @shortdoc "Load session context"

  @impl Mix.Task
  def run(args) do
    {opts, rest, _} = OptionParser.parse(args, switches: [
      metadata_only: :boolean,
      json: :boolean
    ])

    Mix.Task.run("app.start")

    alias PrismaticClaude.SessionContext.MycelialContext

    result = case rest do
      [] -> MycelialContext.load_latest()
      [session_id | _] -> MycelialContext.load_context(session_id)
    end

    case result do
      {:ok, content, metadata} ->
        if Keyword.get(opts, :json) do
          output = %{
            session_id: metadata.session_id,
            compression_level: metadata.compression_level,
            original_size: metadata.original_size,
            loaded_from: metadata.loaded_from,
            critical_facts: metadata.critical_facts,
            content: if(Keyword.get(opts, :metadata_only), do: nil, else: content)
          }
          Mix.shell().info(Jason.encode!(output, pretty: true))
        else
          Mix.shell().info("""

          ================================================================================
          Session: #{metadata.session_id}
          ================================================================================
          Compression Level: #{metadata.compression_level}
          Original Size: #{format_size(metadata.original_size)}
          Loaded From: #{metadata.loaded_from}
          Loaded At: #{metadata.loaded_at}
          Critical Facts:
            - Decisions: #{length(Map.get(metadata.critical_facts, :decisions) || [])}
            - Files: #{length(Map.get(metadata.critical_facts, :files) || [])}
            - Tickets: #{length(Map.get(metadata.critical_facts, :tickets) || [])}
          ================================================================================
          """)

          unless Keyword.get(opts, :metadata_only) do
            Mix.shell().info(content)
          end
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load context: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)}KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1024 / 1024, 2)}MB"
end

defmodule Mix.Tasks.Context.Save do
  @moduledoc """
  Save a session context with optional compression.

  ## Usage

      echo "# My Session" | mix context.save 2025-12-05-mission
      mix context.save 2025-12-05-mission --file session.md

  ## Options

      --file <path>     Read content from file instead of stdin
      --compress <1-4>  Force compression level
      --skip-patterns   Skip pattern extraction

  """

  use Mix.Task

  @shortdoc "Save session context"

  @impl Mix.Task
  def run(args) do
    {opts, rest, _} = OptionParser.parse(args, switches: [
      file: :string,
      compress: :integer,
      skip_patterns: :boolean
    ])

    case rest do
      [session_id | _] ->
        Mix.Task.run("app.start")

        content = case Keyword.get(opts, :file) do
          nil -> IO.read(:stdio, :eof)
          path -> File.read!(path)
        end

        alias PrismaticClaude.SessionContext.MycelialContext

        save_opts = []
        save_opts = if Keyword.get(opts, :compress), do: [{:compress, Keyword.get(opts, :compress)} | save_opts], else: save_opts
        save_opts = if Keyword.get(opts, :skip_patterns), do: [{:extract_patterns, false} | save_opts], else: save_opts

        case MycelialContext.save_context(session_id, content, save_opts) do
          {:ok, path} ->
            Mix.shell().info("Saved to: #{path}")

          {:error, reason} ->
            Mix.shell().error("Failed to save: #{inspect(reason)}")
            exit({:shutdown, 1})
        end

      [] ->
        Mix.shell().error("Usage: mix context.save <session_id> [--file path]")
        exit({:shutdown, 1})
    end
  end
end

defmodule Mix.Tasks.Context.List do
  @moduledoc """
  List all session contexts.

  ## Usage

      mix context.list
      mix context.list --limit 20
      mix context.list --level 2

  ## Options

      --limit <n>    Maximum sessions to show (default: 50)
      --level <1-4>  Filter by compression level
      --json         Output as JSON

  """

  use Mix.Task

  @shortdoc "List session contexts"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _} = OptionParser.parse(args, switches: [
      limit: :integer,
      level: :integer,
      json: :boolean
    ])

    Mix.Task.run("app.start")

    alias PrismaticClaude.SessionContext.MycelialContext

    list_opts = [
      limit: Keyword.get(opts, :limit) || 50
    ]
    list_opts = if Keyword.get(opts, :level), do: [{:level, Keyword.get(opts, :level)} | list_opts], else: list_opts

    case MycelialContext.list_sessions(list_opts) do
      {:ok, sessions} ->
        if Keyword.get(opts, :json) do
          Mix.shell().info(Jason.encode!(sessions, pretty: true))
        else
          Mix.shell().info("\nSession Contexts (#{length(sessions)} found):\n")

          sessions
          |> Enum.each(fn session ->
            level_badge = level_to_badge(session.level)
            Mix.shell().info("  #{level_badge} #{session.session_id} (#{format_size(session.size)})")
          end)

          Mix.shell().info("")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to list: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp level_to_badge(1), do: "[L1:MD]"
  defp level_to_badge(2), do: "[L2:SM]"
  defp level_to_badge(3), do: "[L3:IR]"
  defp level_to_badge(4), do: "[L4:PV]"
  defp level_to_badge(_), do: "[L?]"

  defp format_size(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)}KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1024 / 1024, 2)}MB"
end

defmodule Mix.Tasks.Context.Compress do
  @moduledoc """
  Compress old session contexts.

  ## Usage

      mix context.compress
      mix context.compress --age 30
      mix context.compress --dry-run

  ## Options

      --age <days>   Minimum age to compress (default: 30)
      --dry-run      Show what would be compressed

  """

  use Mix.Task

  @shortdoc "Compress old sessions"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _} = OptionParser.parse(args, switches: [
      age: :integer,
      dry_run: :boolean
    ])

    Mix.Task.run("app.start")

    alias PrismaticClaude.SessionContext.MycelialContext

    compress_opts = [
      age_days: Keyword.get(opts, :age) || 30,
      dry_run: Keyword.get(opts, :dry_run) || false
    ]

    case MycelialContext.compress_old_sessions(compress_opts) do
      {:ok, results} ->
        if Keyword.get(opts, :dry_run) do
          Mix.shell().info("""

          Compression Preview (--dry-run mode)
          =====================================
          Candidates: #{results.candidates} sessions
          Total Size: #{format_size(results.total_size_bytes)}
          Est. Compressed: #{format_size(results.estimated_compressed_size)}
          Est. Space Saved: #{format_size(results.estimated_space_saved)}

          Files to compress:
          #{Enum.map_join(results.files, "\n", &"  - #{&1}")}
          """)
        else
          Mix.shell().info("""

          Compression Complete
          ====================
          Successful: #{results.successful}
          Failed: #{results.failed}
          Space Saved: #{format_size(results.space_saved_bytes)}
          """)
        end

      {:error, reason} ->
        Mix.shell().error("Compression failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)}KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1024 / 1024, 2)}MB"
end

defmodule Mix.Tasks.Context.Stats do
  @moduledoc """
  Show compression statistics.

  ## Usage

      mix context.stats
      mix context.stats --json

  ## Options

      --json   Output as JSON

  """

  use Mix.Task

  @shortdoc "Show compression stats"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _} = OptionParser.parse(args, switches: [json: :boolean])

    Mix.Task.run("app.start")

    alias PrismaticClaude.SessionContext.MycelialContext

    case MycelialContext.stats() do
      {:ok, stats} ->
        if Keyword.get(opts, :json) do
          Mix.shell().info(Jason.encode!(stats, pretty: true))
        else
          Mix.shell().info("""

          Compression Statistics
          ======================

          Level 1 (Markdown):
            Count: #{stats.level_1.count}
            Size: #{format_size(stats.level_1.size_bytes)}
            Oldest: #{stats.level_1.oldest_days} days

          Level 2 (Summary):
            Count: #{stats.level_2.count}
            Size: #{format_size(stats.level_2.size_bytes)}
            Oldest: #{stats.level_2.oldest_days} days

          Level 3 (IR):
            Count: #{stats.level_3.count}
            Size: #{format_size(stats.level_3.size_bytes)}
            Oldest: #{stats.level_3.oldest_days} days

          Level 4 (PVM):
            Count: #{stats.level_4.count}
            Size: #{format_size(stats.level_4.size_bytes)}
            Oldest: #{stats.level_4.oldest_days} days

          Total Space Saved: #{format_size(stats.total_space_saved)}

          Mycelial Integration:
            PubSub: #{if stats.mycelial_integration.pubsub_enabled, do: "Enabled", else: "Disabled"}
            Pattern Extraction: #{if stats.mycelial_integration.pattern_extraction, do: "Enabled", else: "Disabled"}
            Encoding Version: #{stats.mycelial_integration.encoding_version}
          """)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get stats: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)}KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1024 / 1024, 2)}MB"
end

defmodule Mix.Tasks.Context.Benchmark do
  @moduledoc """
  Run compression benchmark on session contexts.

  ## Usage

      mix context.benchmark
      mix context.benchmark --samples 10

  ## Options

      --samples <n>   Number of sessions to benchmark (default: 5)

  """

  use Mix.Task

  @shortdoc "Benchmark compression"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _} = OptionParser.parse(args, switches: [samples: :integer])

    Mix.Task.run("app.start")

    samples = Keyword.get(opts, :samples) || 5
    base_dir = ".claude/session-context"

    case File.ls(base_dir) do
      {:ok, files} ->
        session_files = files
        |> Enum.filter(&String.ends_with?(&1, "-session.md"))
        |> Enum.take(samples)

        if session_files == [] do
          Mix.shell().error("No session files found to benchmark")
          exit({:shutdown, 1})
        end

        Mix.shell().info("\nCompression Benchmark (#{length(session_files)} samples)\n")
        Mix.shell().info(String.duplicate("=", 80))

        alias PrismaticClaude.SessionContext.Compressor

        results = Enum.map(session_files, fn filename ->
          path = Path.join(base_dir, filename)
          content = File.read!(path)
          original_size = byte_size(content)

          {time_us, result} = :timer.tc(fn ->
            Compressor.compress(content)
          end)

          case result do
            {:ok, _compressed, meta} ->
              %{
                filename: filename,
                original_size: original_size,
                compressed_size: meta.compressed_size,
                ratio: meta.compression_ratio,
                time_ms: time_us / 1000,
                decisions: meta.decisions_count,
                files: meta.files_count,
                tickets: meta.tickets_count,
                status: :ok
              }

            {:error, reason} ->
              %{
                filename: filename,
                original_size: original_size,
                status: :error,
                error: reason
              }
          end
        end)

        # Print results
        Enum.each(results, fn result ->
          case result.status do
            :ok ->
              Mix.shell().info("""
              #{result.filename}
                Original: #{format_size(result.original_size)} -> Compressed: #{format_size(result.compressed_size)}
                Ratio: #{Float.round(result.ratio, 2)}:1 | Time: #{Float.round(result.time_ms, 2)}ms
                Facts: #{result.decisions} decisions, #{result.files} files, #{result.tickets} tickets
              """)

            :error ->
              Mix.shell().error("#{result.filename}: FAILED - #{inspect(result.error)}")
          end
        end)

        # Summary
        successful = Enum.filter(results, &(&1.status == :ok))

        if successful != [] do
          avg_ratio = Enum.reduce(successful, 0, &(&1.ratio + &2)) / length(successful)
          avg_time = Enum.reduce(successful, 0, &(&1.time_ms + &2)) / length(successful)
          total_original = Enum.reduce(successful, 0, &(&1.original_size + &2))
          total_compressed = Enum.reduce(successful, 0, &(&1.compressed_size + &2))

          Mix.shell().info("""

          Summary
          -------
          Samples: #{length(successful)}/#{length(results)} successful
          Avg Ratio: #{Float.round(avg_ratio, 2)}:1
          Avg Time: #{Float.round(avg_time, 2)}ms
          Total Original: #{format_size(total_original)}
          Total Compressed: #{format_size(total_compressed)}
          Total Saved: #{format_size(total_original - total_compressed)}
          """)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to read session directory: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)}KB"
  defp format_size(bytes), do: "#{Float.round(bytes / 1024 / 1024, 2)}MB"
end
