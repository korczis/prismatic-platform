defmodule PrismaticTooling.Docs.LinkChecker do
  @moduledoc """
  Documentation link validation for Prismatic Platform.

  This module validates internal and external links across all documentation
  files in the platform, ensuring link integrity and preventing broken references.
  """

  @apps_path "apps"
  @docs_extensions ~w(.md .markdown)

  @type link_result :: %{
          source_file: String.t(),
          link: String.t(),
          link_text: String.t(),
          status: :ok | :broken | :warning,
          target: String.t() | nil,
          error: String.t() | nil
        }

  @type check_result :: %{
          total_links: non_neg_integer(),
          valid_links: non_neg_integer(),
          broken_links: non_neg_integer(),
          warning_links: non_neg_integer(),
          details: [link_result()]
        }

  @doc """
  Checks all documentation links across the platform.

  ## Options

  - `:check_external` - Also validate external URLs (default: false)
  - `:timeout` - HTTP timeout for external links in ms (default: 5000)
  - `:apps` - List of specific apps to check (default: all)

  ## Returns

  - `{:ok, check_result}` - Link validation results
  """
  @spec check_all(keyword()) :: {:ok, check_result()} | {:error, term()}
  def check_all(opts \\ []) do
    check_external = Keyword.get(opts, :check_external, false)
    apps = Keyword.get(opts, :apps, list_apps())

    # Collect all markdown files
    all_files = collect_markdown_files(apps)

    # Extract and validate links from each file
    link_results =
      all_files
      |> Task.async_stream(
        fn file -> check_file_links(file, check_external, opts) end,
        max_concurrency: System.schedulers_online() * 2,
        timeout: 30_000
      )
      |> Enum.flat_map(fn
        {:ok, results} -> results
        {:error, _} -> []
      end)

    # Calculate summary statistics
    total = length(link_results)
    valid = Enum.count(link_results, fn r -> r.status == :ok end)
    broken = Enum.count(link_results, fn r -> r.status == :broken end)
    warnings = Enum.count(link_results, fn r -> r.status == :warning end)

    result = %{
      total_links: total,
      valid_links: valid,
      broken_links: broken,
      warning_links: warnings,
      details: link_results
    }

    {:ok, result}
  end

  @doc """
  Checks links in a specific documentation file.

  ## Parameters

  - `file_path` - Path to the markdown file
  - `check_external` - Whether to validate external URLs

  ## Returns

  - List of link validation results
  """
  @spec check_file_links(String.t(), boolean(), keyword()) :: [link_result()]
  def check_file_links(file_path, check_external \\ false, opts \\ []) do
    case File.read(file_path) do
      {:ok, content} ->
        links = extract_links(content)

        links
        |> Enum.map(fn {text, link} ->
          validate_link(file_path, text, link, check_external, opts)
        end)

      {:error, _} ->
        []
    end
  end

  @doc """
  Validates hierarchical links between app documentation and root.

  Ensures all apps properly link to:
  - Root CLAUDE.md
  - Related app documentation
  - Their own README.md <-> CLAUDE.md cross-references

  ## Returns

  - `{:ok, hierarchical_result}` - Validation results
  """
  @spec check_hierarchical_links() :: {:ok, map()} | {:error, term()}
  def check_hierarchical_links do
    apps = list_apps()

    results =
      apps
      |> Enum.map(fn app ->
        app_path = Path.join(@apps_path, app)
        {app, check_app_hierarchy(app_path)}
      end)
      |> Map.new()

    compliant = Enum.count(results, fn {_, r} -> r.compliant end)

    {:ok,
     %{
       total_apps: length(apps),
       compliant_apps: compliant,
       non_compliant_apps: length(apps) - compliant,
       compliance_percentage: compliant / max(length(apps), 1) * 100,
       details: results
     }}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp list_apps do
    @apps_path
    |> File.ls!()
    |> Enum.filter(fn name ->
      path = Path.join(@apps_path, name)
      File.dir?(path) and File.exists?(Path.join(path, "mix.exs"))
    end)
    |> Enum.sort()
  end

  defp collect_markdown_files(apps) do
    # App documentation files
    app_files =
      apps
      |> Enum.flat_map(fn app ->
        app_path = Path.join(@apps_path, app)

        @docs_extensions
        |> Enum.flat_map(fn ext ->
          Path.wildcard(Path.join(app_path, "**/*#{ext}"))
        end)
      end)

    # Root documentation files
    root_files =
      @docs_extensions
      |> Enum.flat_map(fn ext ->
        Path.wildcard("*#{ext}") ++ Path.wildcard("docs/**/*#{ext}")
      end)

    app_files ++ root_files
  end

  defp extract_links(content) do
    # Standard markdown links: [text](link)
    standard_links =
      ~r/\[([^\]]+)\]\(([^)]+)\)/
      |> Regex.scan(content)
      |> Enum.map(fn [_, text, link] -> {text, link} end)

    # Reference-style links: [text][ref] with [ref]: url
    # First, extract references
    references =
      ~r/^\[([^\]]+)\]:\s*(.+)$/m
      |> Regex.scan(content)
      |> Enum.map(fn [_, ref, url] -> {ref, String.trim(url)} end)
      |> Map.new()

    # Then find reference uses
    reference_links =
      ~r/\[([^\]]+)\]\[([^\]]+)\]/
      |> Regex.scan(content)
      |> Enum.map(fn [_, text, ref] ->
        url = Map.get(references, ref, "#broken-reference")
        {text, url}
      end)

    standard_links ++ reference_links
  end

  defp validate_link(source_file, text, link, check_external, opts) do
    cond do
      # Anchor-only links
      String.starts_with?(link, "#") ->
        %{
          source_file: source_file,
          link: link,
          link_text: text,
          status: :ok,
          target: "anchor",
          error: nil
        }

      # External HTTP/HTTPS links
      String.starts_with?(link, "http://") or String.starts_with?(link, "https://") ->
        if check_external do
          check_external_link(source_file, text, link, opts)
        else
          %{
            source_file: source_file,
            link: link,
            link_text: text,
            status: :warning,
            target: "external",
            error: "External link not validated"
          }
        end

      # Email links
      String.starts_with?(link, "mailto:") ->
        %{
          source_file: source_file,
          link: link,
          link_text: text,
          status: :ok,
          target: "email",
          error: nil
        }

      # Internal file links
      true ->
        check_internal_link(source_file, text, link)
    end
  end

  defp check_internal_link(source_file, text, link) do
    source_dir = Path.dirname(source_file)

    # Handle anchor links within file references
    {file_part, _anchor} =
      case String.split(link, "#", parts: 2) do
        [file, anchor] -> {file, anchor}
        [file] -> {file, nil}
      end

    target_path =
      if String.starts_with?(file_part, "/") do
        # Absolute path from project root
        String.trim_leading(file_part, "/")
      else
        # Relative path from source file
        Path.expand(file_part, source_dir)
      end

    if File.exists?(target_path) do
      %{
        source_file: source_file,
        link: link,
        link_text: text,
        status: :ok,
        target: target_path,
        error: nil
      }
    else
      %{
        source_file: source_file,
        link: link,
        link_text: text,
        status: :broken,
        target: target_path,
        error: "File not found"
      }
    end
  end

  defp check_external_link(source_file, text, link, opts) do
    timeout = Keyword.get(opts, :timeout, 5000)

    # Use Finch for HTTP requests if available
    result =
      try do
        if Code.ensure_loaded?(Finch) do
          check_with_finch(link, timeout)
        else
          # Fallback to :httpc
          check_with_httpc(link, timeout)
        end
      rescue
        e -> {:error, Exception.message(e)}
      end

    case result do
      {:ok, status} when status in 200..299 ->
        %{
          source_file: source_file,
          link: link,
          link_text: text,
          status: :ok,
          target: "external:#{status}",
          error: nil
        }

      {:ok, status} when status in 300..399 ->
        %{
          source_file: source_file,
          link: link,
          link_text: text,
          status: :warning,
          target: "external:redirect:#{status}",
          error: "Redirect"
        }

      {:ok, status} ->
        %{
          source_file: source_file,
          link: link,
          link_text: text,
          status: :broken,
          target: "external:#{status}",
          error: "HTTP #{status}"
        }

      {:error, reason} ->
        %{
          source_file: source_file,
          link: link,
          link_text: text,
          status: :broken,
          target: nil,
          error: inspect(reason)
        }
    end
  end

  defp check_with_finch(url, timeout) do
    request = Finch.build(:head, url)

    case Finch.request(request, PrismaticTooling.Finch, receive_timeout: timeout) do
      {:ok, %{status: status}} -> {:ok, status}
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_with_httpc(url, timeout) do
    :inets.start()
    :ssl.start()

    case :httpc.request(:head, {String.to_charlist(url), []}, [timeout: timeout], []) do
      {:ok, {{_, status, _}, _, _}} -> {:ok, status}
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_app_hierarchy(app_path) do
    readme_path = Path.join(app_path, "README.md")
    claude_path = Path.join(app_path, "CLAUDE.md")

    readme_content =
      if File.exists?(readme_path) do
        File.read!(readme_path)
      else
        ""
      end

    claude_content =
      if File.exists?(claude_path) do
        File.read!(claude_path)
      else
        ""
      end

    # Check for required hierarchical links
    checks = %{
      readme_exists: File.exists?(readme_path),
      claude_exists: File.exists?(claude_path),
      readme_links_to_claude:
        String.contains?(readme_content, "CLAUDE.md") or
          String.contains?(readme_content, "./CLAUDE.md"),
      claude_links_to_readme:
        String.contains?(claude_content, "README.md") or
          String.contains?(claude_content, "./README.md"),
      claude_links_to_root:
        String.contains?(claude_content, "../../CLAUDE.md") or
          String.contains?(claude_content, "Platform CLAUDE.md")
    }

    compliant =
      checks.readme_exists and
        checks.claude_exists and
        checks.readme_links_to_claude and
        checks.claude_links_to_readme

    Map.put(checks, :compliant, compliant)
  end
end
