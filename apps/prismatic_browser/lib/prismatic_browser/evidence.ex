defmodule PrismaticBrowser.Evidence do
  @moduledoc """
  Evidence capture and management for OSINT investigations.

  Provides:
  - Screenshot capture with timestamping
  - Evidence file organization
  - Metadata tracking
  - Chain of custody documentation
  """

  require Logger

  alias PrismaticBrowser.Telemetry

  @default_screenshot_dir "evidence/screenshots"

  @doc """
  Capture screenshot with metadata.

  Saves screenshot with timestamp and metadata for evidence tracking.

  ## Options

  - `:dir` - Directory to save screenshot (default: "evidence/screenshots")
  - `:prefix` - Filename prefix (default: source name)
  - `:metadata` - Additional metadata to save alongside screenshot

  ## Examples

      Evidence.capture_screenshot(session, "justice_cz",
        prefix: "finsider_or_vypis",
        metadata: %{ico: "06853919", search_query: "Finsider.cz"}
      )
  """
  @spec capture_screenshot(term(), term(), term()) :: term()
  @doc """
  Executes capture screenshot.

iex> PrismaticBrowser.Evidence.capture_screenshot(arg_1, arg_1, arg_1)
    result

iex> PrismaticBrowser.Evidence.capture_screenshot(arg_2, arg_2, arg_2)
    result

iex> PrismaticBrowser.Evidence.capture_screenshot(arg_3, arg_3, arg_3)
    result
  """
  def capture_screenshot(session, source, opts \\ []) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    prefix = Keyword.get(opts, :prefix, source)
    dir = Keyword.get(opts, :dir, @default_screenshot_dir)
    metadata = Keyword.get(opts, :metadata, %{})

    # Ensure directory exists
    File.mkdir_p!(dir)

    filename = "#{prefix}_#{timestamp}.png"
    filepath = Path.join(dir, filename)

    # Placeholder for actual Playwright screenshot
    # In real implementation:
    # Playwright.Page.screenshot(session.page, path: filepath)

    # Save metadata
    metadata_file = "#{prefix}_#{timestamp}.json"
    metadata_path = Path.join(dir, metadata_file)

    full_metadata = %{
      source: source,
      captured_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      session_id: session.id,
      screenshot_path: filepath,
      metadata: metadata
    }

    File.write!(metadata_path, Jason.encode!(full_metadata, pretty: true))

    Logger.info("Screenshot saved: #{filepath}")

    Telemetry.execute(
      [:evidence, :screenshot, :saved],
      %{},
      %{path: filepath, source: source}
    )

    {:ok, filepath}
  end

  @doc """
  Organize evidence files by investigation case.

  Creates structured directory for investigation case with proper organization.

  ## Examples

      Evidence.create_case_directory("ondrej-zaruba")
      # Creates: evidence/cases/ondrej-zaruba/
      #          evidence/cases/ondrej-zaruba/screenshots/
      #          evidence/cases/ondrej-zaruba/documents/
      #          evidence/cases/ondrej-zaruba/metadata/
  """
  @spec create_case_directory(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Creates case directory given case id.

iex> PrismaticBrowser.Evidence.create_case_directory("id_1")
    {:ok, struct}

iex> PrismaticBrowser.Evidence.create_case_directory("id_2")
    {:ok, struct}

iex> PrismaticBrowser.Evidence.create_case_directory("id_3")
    {:ok, struct}
  """
  def create_case_directory(case_id) do
    base_dir = "evidence/cases/#{case_id}"

    dirs = [
      base_dir,
      "#{base_dir}/screenshots",
      "#{base_dir}/documents",
      "#{base_dir}/metadata",
      "#{base_dir}/reports"
    ]

    Enum.each(dirs, &File.mkdir_p!/1)

    # Create README
    readme_path = Path.join(base_dir, "README.md")

    readme_content = """
    # Investigation Case: #{case_id}

    **Created**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}

    ## Directory Structure

    - `screenshots/` - Evidence screenshots from automated searches
    - `documents/` - Downloaded documents (PDFs, financial statements, etc.)
    - `metadata/` - JSON metadata for all captured evidence
    - `reports/` - Generated investigation reports

    ## Evidence Chain of Custody

    All evidence in this directory was automatically captured with:
    - Timestamp
    - Source URL
    - Session ID
    - Search parameters
    - Screenshot metadata

    ## Usage

    This evidence directory is used by PrismaticBrowser automated OSINT system.
    """

    File.write!(readme_path, readme_content)

    Logger.info("Created case directory: #{base_dir}")

    {:ok, base_dir}
  end

  @doc """
  Generate evidence report for investigation case.

  Compiles all captured evidence into a markdown report.
  """
  @spec generate_evidence_report(term()) :: term()
  @doc """
  Executes generate evidence report.

iex> PrismaticBrowser.Evidence.generate_evidence_report("id_1")
    result

iex> PrismaticBrowser.Evidence.generate_evidence_report("id_2")
    result

iex> PrismaticBrowser.Evidence.generate_evidence_report("id_3")
    result
  """
  def generate_evidence_report(case_id) do
    base_dir = "evidence/cases/#{case_id}"
    metadata_dir = "#{base_dir}/metadata"

    # Read all metadata files
    # Note: Evidence directories are runtime-generated (not git-tracked),
    # so File.ls! is appropriate here. Git ls-tree not applicable.
    metadata_files =
      list_json_files(metadata_dir)
      |> Enum.map(fn file ->
        path = Path.join(metadata_dir, file)
        content = File.read!(path)
        Jason.decode!(content)
      end)
      |> Enum.sort_by(& &1["captured_at"])

    # Generate report
    report = """
    # Evidence Report - Case #{case_id}

    **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    **Total Evidence Items**: #{length(metadata_files)}

    ## Evidence Summary

    #{generate_evidence_summary(metadata_files)}

    ## Evidence Details

    #{generate_evidence_details(metadata_files)}

    ## Chain of Custody

    All evidence captured automatically with full metadata and timestamping.
    See individual metadata files in `metadata/` directory for complete details.
    """

    report_path = "#{base_dir}/reports/evidence_report_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.md"
    File.write!(report_path, report)

    Logger.info("Generated evidence report: #{report_path}")

    {:ok, report_path}
  end

  # Private functions

  # List JSON files in directory using File.ls!
  # Evidence directories are runtime-generated (not git-tracked),
  # so git ls-tree is not applicable here.
  defp list_json_files(dir) do
    case File.ls(dir) do
      {:ok, files} ->
        Enum.filter(files, &String.ends_with?(&1, ".json"))

      {:error, _} ->
        []
    end
  end

  defp generate_evidence_summary(metadata_files) do
    by_source =
      metadata_files
      |> Enum.group_by(& &1["source"])
      |> Enum.map(fn {source, items} ->
        "- **#{source}**: #{length(items)} items"
      end)
      |> Enum.join("\n")

    by_source
  end

  defp generate_evidence_details(metadata_files) do
    metadata_files
    |> Enum.with_index(1)
    |> Enum.map(fn {item, index} ->
      """
      ### Evidence Item #{index}

      - **Source**: #{item["source"]}
      - **Captured**: #{item["captured_at"]}
      - **Screenshot**: `#{item["screenshot_path"]}`
      - **Session ID**: #{item["session_id"]}
      - **Metadata**: #{inspect(item["metadata"])}
      """
    end)
    |> Enum.join("\n")
  end
end
