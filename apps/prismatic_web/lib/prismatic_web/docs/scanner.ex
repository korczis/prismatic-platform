defmodule PrismaticWeb.Docs.Scanner do
  @moduledoc """
  Documentation scanner system for analyzing markdown files and extracting metadata.

  This module provides comprehensive scanning capabilities for the documentation
  health validator system, including:
  - File discovery and categorization
  - Markdown parsing and link extraction
  - Cross-reference analysis
  - Metadata extraction
  """

  require Logger

  @doc_extensions [".md", ".markdown"]
  @docs_root "docs"

  defstruct [
    :path,
    :type,
    :title,
    :content,
    :links,
    :images,
    :anchors,
    :metadata,
    :last_modified,
    :size,
    :status
  ]

  @type t :: %__MODULE__{
          path: String.t(),
          type: :markdown | :other,
          title: String.t() | nil,
          content: String.t(),
          links: list(map()),
          images: list(map()),
          anchors: list(String.t()),
          metadata: map(),
          last_modified: DateTime.t(),
          size: integer(),
          status: :valid | :broken | :orphan
        }

  @doc """
  Scan all documentation files and return structured analysis.

  ## Options
  - `:root_path` - Root directory to scan (default: "docs")
  - `:recursive` - Whether to scan recursively (default: true)
  - `:include_patterns` - File patterns to include (default: all markdown)
  - `:exclude_patterns` - File patterns to exclude

  ## Returns
  - `{:ok, %{documents: [%__MODULE__{}], summary: map()}}` on success
  - `{:error, reason}` on failure
  """
  @spec scan_documentation(keyword()) :: {:ok, map()} | {:error, term()}
  def scan_documentation(opts \\ []) do
    root_path = Keyword.get(opts, :root_path, @docs_root)
    recursive = Keyword.get(opts, :recursive, true)

    try do
      with {:ok, file_paths} <- discover_files(root_path, recursive),
           {:ok, documents, missing_files} <- analyze_files(file_paths),
           {:ok, cross_references} <- analyze_cross_references(documents),
           {:ok, orphans} <- detect_orphaned_files(documents, cross_references) do
        summary = generate_summary(documents, orphans)

        if missing_files != [] do
          Logger.warning("""
          Documentation scan summary: #{length(missing_files)} files were missing and skipped.
          Missing files:
          #{Enum.map_join(missing_files, "\n", &("- " <> &1))}
          """)
        end

        result = %{
          documents: documents,
          cross_references: cross_references,
          orphans: orphans,
          summary: summary,
          missing_files: missing_files,
          scanned_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        if summary.total_count > 0 do
          Logger.info("Documentation scan completed: #{summary.total_count} files analyzed")
        end

        {:ok, result}
      end
    rescue
      error ->
        Logger.error("Documentation scan failed: #{inspect(error)}")
        {:error, {:scan_failed, error}}
    end
  end

  @doc """
  Scan a single documentation file and return analysis.
  """
  @spec scan_file(String.t()) :: {:ok, t()} | {:error, term()}
  def scan_file(file_path) do
    if File.exists?(file_path) do
      with {:ok, content} <- File.read(file_path),
           {:ok, file_stat} <- File.stat(file_path) do
        document = %__MODULE__{
          path: file_path,
          type: determine_file_type(file_path),
          title: extract_title(content),
          content: content,
          links: extract_links(content),
          images: extract_images(content),
          anchors: extract_anchors(content),
          metadata: extract_metadata(content),
          last_modified: safe_from_unix(file_stat.mtime),
          size: file_stat.size,
          status: :valid
        }

        {:ok, document}
      end
    else
      # Do not log a warning for every missing file; collect for summary instead
      {:error, {:file_scan_failed, :enoent, file_path}}
    end
  rescue
    error ->
      Logger.error("Failed to scan file #{file_path}: #{inspect(error)}")
      {:error, {:file_scan_failed, error, file_path}}
  end

  defp safe_from_unix(nil), do: DateTime.truncate(DateTime.utc_now(), :second)
  defp safe_from_unix(ts) when is_integer(ts) and ts > 0, do: DateTime.from_unix!(ts)
  defp safe_from_unix(_), do: DateTime.truncate(DateTime.utc_now(), :second)

  @doc """
  Discover all documentation files in the specified directory.

  Uses git ls-tree for O(1) indexed lookups instead of O(n) filesystem traversal.
  Falls back to Path.wildcard if git is unavailable.
  """
  @spec discover_files(String.t(), boolean()) :: {:ok, list(String.t())} | {:error, term()}
  def discover_files(root_path, recursive \\ true) do
    # Use git ls-tree for O(1) performance (PLAT-GitTrees optimization)
    git_result =
      if recursive do
        PrismaticCore.GitTrees.list_files(root_path, extensions: @doc_extensions)
      else
        PrismaticCore.GitTrees.list_dir(root_path, extensions: @doc_extensions)
      end

    case git_result do
      {:ok, files} ->
        sorted_files = Enum.sort(files)
        {:ok, sorted_files}

      {:error, _reason} ->
        # Fallback to Path.wildcard for non-git environments
        fallback_discover_files(root_path, recursive)
    end
  rescue
    error ->
      {:error, {:discovery_failed, error}}
  end

  # Fallback for non-git environments
  defp fallback_discover_files(root_path, recursive) do
    pattern =
      if recursive do
        Path.join([root_path, "**", "*"])
      else
        Path.join([root_path, "*"])
      end

    files =
      pattern
      # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
      |> Path.wildcard()
      |> Enum.filter(&File.regular?/1)
      |> Enum.filter(&is_documentation_file?/1)
      |> Enum.sort()

    {:ok, files}
  end

  # Private functions

  defp analyze_files(file_paths) do
    {documents, missing_files} =
      file_paths
      |> Enum.map(&scan_file/1)
      |> Enum.reduce({[], []}, fn
        {:ok, document}, {docs, missing} ->
          {[document | docs], missing}

        {:error, {:file_scan_failed, :enoent, file_path}}, {docs, missing} ->
          {docs, [file_path | missing]}

        {:error, {:file_scan_failed, _reason, file_path}}, {docs, missing} ->
          {docs, [file_path | missing]}

        {:error, _reason}, {docs, missing} ->
          {docs, missing}
      end)

    if missing_files != [] do
      Logger.info("Documentation scan: #{length(missing_files)} files were missing and skipped.")
    end

    {:ok, Enum.reverse(documents), Enum.reverse(missing_files)}
  end

  defp analyze_cross_references(documents) do
    cross_refs =
      Enum.flat_map(documents, fn doc ->
        doc.links
        |> Enum.filter(&is_internal_link?/1)
        |> Enum.map(fn link ->
          %{
            source: doc.path,
            target: resolve_link_path(link.href, doc.path),
            link_text: link.text,
            link_type: determine_link_type(link.href)
          }
        end)
      end)

    {:ok, cross_refs}
  end

  defp detect_orphaned_files(documents, cross_references) do
    all_paths = MapSet.new(documents, & &1.path)
    referenced_paths = MapSet.new(cross_references, & &1.target)

    # Files that are never referenced (except README files which are entry points)
    orphans =
      all_paths
      |> MapSet.difference(referenced_paths)
      |> Enum.filter(fn path ->
        not String.ends_with?(path, "README.md") and
          not String.ends_with?(path, "_index.md")
      end)
      |> Enum.sort()

    {:ok, orphans}
  end

  defp generate_summary(documents, orphans) do
    total_count = length(documents)
    valid_count = Enum.count(documents, &(&1.status == :valid))
    broken_count = Enum.count(documents, &(&1.status == :broken))
    orphan_count = length(orphans)

    %{
      total_count: total_count,
      valid_count: valid_count,
      broken_count: broken_count,
      orphan_count: orphan_count,
      coverage_percentage: if(total_count > 0, do: Float.round(valid_count / total_count * 100, 1), else: 0.0)
    }
  end

  defp is_documentation_file?(file_path) do
    extension = Path.extname(file_path)
    extension in @doc_extensions
  end

  defp determine_file_type(file_path) do
    extension = Path.extname(file_path)
    if extension in @doc_extensions, do: :markdown, else: :other
  end

  defp extract_title(content) do
    # Try to extract title from first H1 heading
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] ->
        String.trim(title)

      nil ->
        # Try frontmatter title
        case Regex.run(~r/^title\s*[:=]\s*["\']?([^"\'\n]+)["\']?/m, content) do
          [_, title] -> String.trim(title)
          nil -> nil
        end
    end
  end

  defp extract_links(content) do
    # Split content into lines for line number tracking (PLAT-330)
    lines = String.split(content, "\n")

    # Extract markdown links [text](url) with line numbers
    markdown_links =
      lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line_content, line_num} ->
        ~r/\[([^\]]*)\]\(([^)]+)\)/
        |> Regex.scan(line_content)
        |> Enum.map(fn [_, text, href] ->
          %{
            type: :markdown,
            text: text,
            href: href,
            line: line_num
          }
        end)
      end)

    # Extract HTML links <a href="url">text</a> with line numbers
    html_links =
      lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line_content, line_num} ->
        ~r/<a\s+[^>]*href\s*=\s*["\']([^"\']+)["\'][^>]*>([^<]*)<\/a>/i
        |> Regex.scan(line_content)
        |> Enum.map(fn [_, href, text] ->
          %{
            type: :html,
            text: text,
            href: href,
            line: line_num
          }
        end)
      end)

    markdown_links ++ html_links
  end

  defp extract_images(content) do
    # Extract markdown images ![alt](src)
    markdown_images =
      ~r/!\[([^\]]*)\]\(([^)]+)\)/
      |> Regex.scan(content)
      |> Enum.map(fn [_, alt, src] ->
        %{
          type: :markdown,
          alt: alt,
          src: src,
          line: nil
        }
      end)

    # Extract HTML images <img src="url" alt="text">
    html_images =
      ~r/<img\s+[^>]*src\s*=\s*["\']([^"\']+)["\'][^>]*(?:alt\s*=\s*["\']([^"\']*)["\'])?[^>]*>/i
      |> Regex.scan(content)
      |> Enum.map(fn
        [_, src, alt] -> %{type: :html, alt: alt, src: src, line: nil}
        [_, src] -> %{type: :html, alt: "", src: src, line: nil}
      end)

    markdown_images ++ html_images
  end

  defp extract_anchors(content) do
    # Extract heading anchors (# Heading -> #heading)
    heading_anchors =
      ~r/^#+\s+(.+)$/m
      |> Regex.scan(content)
      |> Enum.map(fn [_, heading] ->
        heading
        |> String.downcase()
        |> String.replace(~r/[^\w\s-]/, "")
        |> String.replace(~r/\s+/, "-")
      end)

    # Extract explicit HTML anchors <a name="anchor">
    html_anchors =
      ~r/<a\s+[^>]*(?:name|id)\s*=\s*["\']([^"\']+)["\'][^>]*>/i
      |> Regex.scan(content)
      |> Enum.map(fn [_, anchor] -> anchor end)

    Enum.uniq(heading_anchors ++ html_anchors)
  end

  defp extract_metadata(content) do
    metadata = %{}

    # Extract frontmatter (YAML or TOML)
    frontmatter =
      case Regex.run(~r/^---\s*\n(.*?)\n---\s*\n/s, content) do
        [_, _yaml_content] ->
          # YAML parsing would require additional dependency
          # For now, just return empty map
          %{}

        nil ->
          case Regex.run(~r/^\+\+\+\s*\n(.*?)\n\+\+\+\s*\n/s, content) do
            [_, _toml_content] ->
              # TOML parsing would require additional dependency
              # For now, just return empty map
              %{}

            nil ->
              %{}
          end
      end

    # Extract word count
    word_count =
      content
      # Remove code blocks
      |> String.replace(~r/```.*?```/s, "")
      # Remove inline code
      |> String.replace(~r/`[^`]+`/, "")
      |> String.split(~r/\s+/)
      |> Enum.reject(&(&1 == ""))
      |> length()

    metadata
    |> Map.merge(frontmatter)
    |> Map.put(:word_count, word_count)
    |> Map.put(:has_frontmatter, frontmatter != %{})
  end

  defp is_internal_link?(%{href: href}) do
    not String.starts_with?(href, "http://") and
      not String.starts_with?(href, "https://") and
      not String.starts_with?(href, "mailto:") and
      not String.starts_with?(href, "ftp://")
  end

  defp resolve_link_path(href, current_file_path) do
    current_dir = Path.dirname(current_file_path)

    cond do
      String.starts_with?(href, "/") ->
        # Absolute path from docs root
        Path.join([@docs_root, String.trim_leading(href, "/")])

      String.starts_with?(href, "#") ->
        # Anchor link within same file
        current_file_path

      true ->
        # Relative path
        href_without_anchor = href |> String.split("#") |> hd()
        [current_dir, href_without_anchor] |> Path.join() |> Path.expand()
    end
  end

  defp determine_link_type(href) do
    cond do
      String.starts_with?(href, "#") -> :anchor
      String.starts_with?(href, "http") -> :external
      String.contains?(href, "#") -> :internal_with_anchor
      true -> :internal
    end
  end
end
