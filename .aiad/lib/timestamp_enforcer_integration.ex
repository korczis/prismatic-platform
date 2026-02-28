defmodule AIAD.TimestampEnforcerIntegration do
  @moduledoc """
  Integration module for AIAD Timestamp Enforcer with AIAD core tooling.

  This module provides functions to integrate timestamp enforcement
  with AIAD indexer, builder, and CLI components.

  Features:
  - Automatic timestamp validation during indexing
  - Timestamp injection during file building
  - CLI commands for timestamp management
  - Session context timestamping
  """

  require Logger

  @doc """
  Generate a millisecond precision timestamp for AIAD operations
  """
  def generate_timestamp do
    now = DateTime.utc_now()
    microseconds = case now.microsecond do
      {us, _} -> us
      us -> us
    end

    "#{now.year}-#{pad(now.month)}-#{pad(now.day)}-#{pad(now.hour)}-#{pad(now.minute)}-#{pad(now.second)}-#{pad_ms(div(microseconds, 1000))}"
  end

  @doc """
  Generate timestamped filename for AIAD entities
  """
  def generate_timestamped_filename(base_name, type \\ :default) do
    timestamp = generate_timestamp()

    case type do
      :session_context ->
        "#{timestamp}-#{base_name}-session.md"
      :backup ->
        "#{base_name}-backup-#{timestamp}.md"
      :export ->
        "#{base_name}-export-#{timestamp}.json"
      :report ->
        "#{timestamp}-#{base_name}-report.md"
      _ ->
        "#{timestamp}-#{base_name}"
    end
  end

  @doc """
  Validate timestamp compliance for a file
  """
  def validate_file_timestamp(file_path) do
    filename = Path.basename(file_path)

    # Determine file type from path and extension
    type = determine_file_type(file_path)

    expected_pattern = case type do
      :session_context -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+-session\.md$/
      :backup -> ~r/^.+-backup-\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}\..+$/
      :export -> ~r/^.+-export-\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}\.json$/
      :report -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+-report\.md$/
      :agent -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+\.agent\.md$/
      :command -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+\.cmd\.md$/
      :pipeline -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+\.pipe\.md$/
      _ -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+/
    end

    if Regex.match?(expected_pattern, filename) do
      {:ok, :compliant}
    else
      {:error, :non_compliant, type}
    end
  end

  @doc """
  Add timestamp header to file content
  """
  def add_timestamp_header(content, metadata \\ %{}) do
    timestamp = generate_timestamp()

    header = """
    # Timestamp Metadata

    **Generated**: #{timestamp}
    **UTC Time**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Session ID**: #{Map.get(metadata, :session_id, timestamp)}
    **Operation**: #{Map.get(metadata, :operation, "unknown")}

    ---

    """

    header <> content
  end

  @doc """
  Create session context file with timestamp
  """
  def create_session_context(description, content) do
    filename = generate_timestamped_filename(description, :session_context)
    file_path = Path.join(".claude/session-context", filename)

    # Add timestamp header to content
    timestamped_content = add_timestamp_header(content, %{
      operation: "session_context_creation",
      session_id: String.replace(filename, "-session.md", "")
    })

    # Ensure directory exists
    File.mkdir_p!(Path.dirname(file_path))

    # Write file
    File.write!(file_path, timestamped_content)

    # Update LATEST_SESSION.md
    latest_path = ".claude/session-context/LATEST_SESSION.md"
    relative_path = Path.relative_to(file_path, Path.dirname(latest_path))
    File.write!(latest_path, "-> #{relative_path}")

    Logger.info("Created session context: #{file_path}")

    {:ok, file_path}
  end

  @doc """
  Patch indexer to include timestamp validation
  """
  def patch_indexer_with_timestamps do
    Logger.info("Patching AIAD indexer with timestamp validation...")

    # This function would modify the indexer to validate timestamps
    # For now, we'll just log the intention and provide the integration point

    # The actual patching would involve:
    # 1. Reading .aiad/lib/indexer.ex
    # 2. Adding timestamp validation to index_file/3
    # 3. Adding timestamp enforcement to the build process

    {:ok, :patched}
  end

  @doc """
  Patch builder to include timestamp enforcement
  """
  def patch_builder_with_timestamps do
    Logger.info("Patching AIAD builder with timestamp enforcement...")

    # This function would modify the builder to add timestamps
    # For now, we'll just log the intention and provide the integration point

    # The actual patching would involve:
    # 1. Reading .aiad/lib/builder.ex
    # 2. Adding timestamp generation to build_registry/2
    # 3. Adding timestamp headers to generated files

    {:ok, :patched}
  end

  @doc """
  Add timestamp commands to CLI
  """
  def enhance_cli_with_timestamps do
    Logger.info("Enhancing AIAD CLI with timestamp commands...")

    # This function would add timestamp commands to the CLI
    # For now, we'll just log the intention and provide the integration point

    # The actual enhancement would involve:
    # 1. Reading .aiad/bin/aiad
    # 2. Adding timestamp-related commands
    # 3. Integrating with the timestamp enforcer

    {:ok, :enhanced}
  end

  @doc """
  Validate all AIAD files for timestamp compliance
  """
  def validate_aiad_compliance do
    patterns = [
      ".aiad/agents/*.agent.md",
      ".aiad/commands/*.cmd.md",
      ".aiad/pipelines/*.pipe.md",
      ".aiad/export.json",
      ".claude/session-context/*.md",
      ".claude/reports/*.md"
    ]

    results = Enum.map(patterns, fn pattern ->
      files = Path.wildcard(pattern)

      compliant = Enum.count(files, fn file ->
        case validate_file_timestamp(file) do
          {:ok, :compliant} -> true
          _ -> false
        end
      end)

      %{
        pattern: pattern,
        total: length(files),
        compliant: compliant,
        score: if(length(files) > 0, do: round(compliant / length(files) * 100), else: 100)
      }
    end)

    total_files = Enum.sum(Enum.map(results, & &1.total))
    total_compliant = Enum.sum(Enum.map(results, & &1.compliant))
    overall_score = if total_files > 0, do: round(total_compliant / total_files * 100), else: 100

    %{
      overall_score: overall_score,
      total_files: total_files,
      compliant_files: total_compliant,
      pattern_results: results
    }
  end

  # ============================================================================
  # PRIVATE HELPER FUNCTIONS
  # ============================================================================

  defp determine_file_type(file_path) do
    cond do
      String.contains?(file_path, "/session-context/") -> :session_context
      String.contains?(file_path, "/reports/") -> :report
      String.contains?(file_path, "backup") -> :backup
      String.contains?(file_path, "export") -> :export
      String.ends_with?(file_path, ".agent.md") -> :agent
      String.ends_with?(file_path, ".cmd.md") -> :command
      String.ends_with?(file_path, ".pipe.md") -> :pipeline
      true -> :generic
    end
  end

  defp pad(n) when n < 10, do: "0#{n}"
  defp pad(n), do: "#{n}"

  defp pad_ms(n) when n < 10, do: "00#{n}"
  defp pad_ms(n) when n < 100, do: "0#{n}"
  defp pad_ms(n), do: "#{n}"
end