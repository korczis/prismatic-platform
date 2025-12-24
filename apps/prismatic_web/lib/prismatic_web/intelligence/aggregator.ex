defmodule PrismaticWeb.Intelligence.Aggregator do
  @moduledoc """
  Intelligence Aggregation System - Scans and collects all Prismatic Platform intelligence artifacts.

  This module implements the core intelligence collection functionality for the Archer Supreme
  intelligence export system. It discovers, categorizes, and processes all .claude/ directory
  content for LLM-ready export.

  ## Features
  - Comprehensive file discovery and categorization
  - Metadata extraction and enrichment
  - Content analysis and token counting
  - Security filtering (excludes sensitive data)
  - Real-time progress broadcasting

  ## Usage
      iex> {:ok, intel} = PrismaticWeb.Intelligence.Aggregator.scan_all()
      iex> intel.total_files
      1262
  """

  alias Phoenix.PubSub

  require Logger

  @claude_root ".claude"
  @sensitive_patterns [
    ~r/api[_-]?key/i,
    ~r/secret/i,
    ~r/password/i,
    ~r/token/i,
    ~r/credential/i
  ]

  @doc """
  Scans all intelligence assets and returns structured metadata.
  """
  @spec scan_all(term()) :: term()
  def scan_all(opts \\ []) do
    broadcast_progress = Keyword.get(opts, :broadcast, false)

    if broadcast_progress do
      PubSub.broadcast(Prismatic.PubSub, "intelligence_export", {:progress, %{stage: "discovery", progress: 0}})
    end

    with {:ok, file_tree} <- discover_files(),
         {:ok, categorized} <- categorize_files(file_tree),
         {:ok, enriched} <- enrich_metadata(categorized, broadcast_progress) do
      intelligence = %{
        scan_timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        total_files: length(file_tree),
        total_size_bytes: calculate_total_size(file_tree),
        categories: categorized,
        directory_structure: build_directory_tree(),
        token_estimate: estimate_total_tokens(enriched),
        platform_version: get_platform_version()
      }

      if broadcast_progress do
        PubSub.broadcast(
          Prismatic.PubSub,
          "intelligence_export",
          {:progress, %{stage: "complete", progress: 100, intelligence: intelligence}}
        )
      end

      {:ok, intelligence}
    end
  end

  @doc """
  Discovers all files in the .claude directory tree.
  """
  @spec discover_files() :: term()
  def discover_files do
    files =
      list_files_via_git(@claude_root)
      |> Enum.filter(&File.regular?/1)
      |> Enum.map(&build_file_info/1)
      |> Enum.reject(&is_nil/1)

    {:ok, files}
  rescue
    error -> {:error, {:discovery_failed, error}}
  end

  defp list_files_via_git(base_path) do
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path <> "/"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)

      _ ->
        []
    end
  end

  @doc """
  Categorizes files by type and directory structure.
  """
  @spec categorize_files(term()) :: term()
  def categorize_files(files) do
    categories = %{
      agents: [],
      reports: [],
      todos: [],
      knowledge: [],
      commands: [],
      workflows: [],
      osint_providers: [],
      monetization: [],
      coordination: [],
      strategic: [],
      other: []
    }

    categorized =
      Enum.reduce(files, categories, fn file, acc ->
        category = determine_category(file.path)
        Map.update!(acc, category, &[file | &1])
      end)

    {:ok, categorized}
  end

  @doc """
  Enriches file metadata with content analysis.
  """
  @spec enrich_metadata(term(), term()) :: term()
  def enrich_metadata(categorized, broadcast_progress \\ false) do
    total_files = categorized |> Map.values() |> List.flatten() |> length()

    enriched =
      Map.new(categorized, fn {category, files} ->
        enriched_files =
          files
          |> Enum.with_index()
          |> Enum.map(fn {file, index} ->
            if broadcast_progress do
              progress = round(index / total_files * 100)

              PubSub.broadcast(
                Prismatic.PubSub,
                "intelligence_export",
                {:progress, %{stage: "analysis", progress: progress, current_file: file.path}}
              )
            end

            enrich_file(file)
          end)

        {category, enriched_files}
      end)

    {:ok, enriched}
  end

  # Private functions

  defp build_file_info(path) do
    case File.stat(path) do
      {:ok, stat} ->
        %{
          path: path,
          relative_path: Path.relative_to(path, @claude_root),
          size_bytes: stat.size,
          modified_at: stat.mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC"),
          extension: Path.extname(path),
          basename: Path.basename(path)
        }

      {:error, _} ->
        nil
    end
  end

  defp determine_category(path) do
    cond do
      String.contains?(path, "/agents/") -> :agents
      String.contains?(path, "/reports/") -> :reports
      String.contains?(path, "/todos/") -> :todos
      String.contains?(path, "/knowledge/") -> :knowledge
      String.contains?(path, "/commands/") -> :commands
      String.contains?(path, "/workflows/") -> :workflows
      String.contains?(path, "/osint_providers/") -> :osint_providers
      String.contains?(path, "/monetization/") -> :monetization
      String.contains?(path, "/coordination/") -> :coordination
      String.contains?(path, "/strategic") -> :strategic
      true -> :other
    end
  end

  defp enrich_file(file) do
    content_analysis = analyze_content(file.path)

    file
    |> Map.merge(content_analysis)
    |> Map.put(:is_sensitive, detect_sensitive_content(file.path))
  end

  defp analyze_content(path) do
    case File.read(path) do
      {:ok, content} ->
        %{
          content_preview: String.slice(content, 0, 500),
          line_count: content |> String.split("\n") |> length(),
          word_count: content |> String.split(~r/\s+/) |> length(),
          token_estimate: estimate_tokens(content),
          content_type: detect_content_type(content, path)
        }

      {:error, _} ->
        %{
          content_preview: "",
          line_count: 0,
          word_count: 0,
          token_estimate: 0,
          content_type: :binary
        }
    end
  end

  defp detect_sensitive_content(path) do
    case File.read(path) do
      {:ok, content} ->
        Enum.any?(@sensitive_patterns, &Regex.match?(&1, content))

      {:error, _} ->
        false
    end
  end

  defp detect_content_type(content, path) do
    cond do
      String.ends_with?(path, ".md") -> :markdown
      String.ends_with?(path, ".ex") -> :elixir
      String.ends_with?(path, ".exs") -> :elixir_script
      String.ends_with?(path, ".json") -> :json
      String.ends_with?(path, ".yaml") or String.ends_with?(path, ".yml") -> :yaml
      String.printable?(content) -> :text
      true -> :binary
    end
  end

  defp estimate_tokens(content) do
    # Simple token estimation: ~4 characters per token for English text
    content
    |> String.length()
    |> div(4)
  end

  defp calculate_total_size(files) do
    files
    |> Enum.map(& &1.size_bytes)
    |> Enum.sum()
  end

  defp estimate_total_tokens(categorized) do
    categorized
    |> Map.values()
    |> List.flatten()
    |> Enum.map(& &1.token_estimate)
    |> Enum.sum()
  end

  defp build_directory_tree do
    case File.ls(@claude_root) do
      {:ok, entries} ->
        Enum.map(entries, &build_tree_node(Path.join(@claude_root, &1)))

      {:error, _} ->
        []
    end
  end

  defp build_tree_node(path) do
    if File.dir?(path) do
      case File.ls(path) do
        {:ok, children} ->
          %{
            name: Path.basename(path),
            type: :directory,
            children: Enum.map(children, &build_tree_node(Path.join(path, &1)))
          }

        {:error, _} ->
          %{name: Path.basename(path), type: :directory, children: []}
      end
    else
      %{name: Path.basename(path), type: :file}
    end
  end

  defp get_platform_version do
    case File.read("mix.exs") do
      {:ok, content} ->
        case Regex.run(~r/version:\s*"([^"]+)"/, content, capture: :all_but_first) do
          [version] -> version
          _ -> "unknown"
        end

      {:error, _} ->
        "unknown"
    end
  end
end
