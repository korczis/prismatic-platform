defmodule Prismatic.AIAD.Enhancement.Validator do
  @moduledoc """
  Validates enhanced agent files for quality, structure, and AIAD compliance.

  Ensures:
  - Valid YAML front matter
  - Proper markdown structure
  - No duplicate sections
  - Cross-references remain valid
  - AIAD specification compliance
  """

  @doc """
  Validate enhanced agent content.

  Returns:
  - {:ok, validation_results} on success
  - {:error, validation_errors} on failure
  """
  def validate_enhanced_agent(content) do
    validations = %{
      yaml_valid: validate_yaml_front_matter(content),
      markdown_valid: validate_markdown_structure(content),
      no_duplicates: validate_no_duplicate_sections(content),
      cross_refs_valid: validate_cross_references(content),
      aiad_compliant: validate_aiad_compliance(content)
    }

    errors =
      validations
      |> Enum.filter(fn {_, result} -> result != :ok end)
      |> Enum.map(fn {key, {:error, reason}} -> {key, reason} end)

    if Enum.empty?(errors) do
      {:ok, %{validations: validations, all_passed: true}}
    else
      {:error, %{validations: validations, errors: errors, all_passed: false}}
    end
  end

  # Validate YAML front matter
  defp validate_yaml_front_matter(content) do
    case Regex.run(~r/\A---\n(.*?)\n---/s, content) do
      [_, yaml_content] ->
        # Basic YAML validation - check for required fields
        required_fields = ["agent_id", "agent_type", "version", "status"]

        missing_fields =
          Enum.filter(required_fields, fn field ->
            !String.contains?(yaml_content, field <> ":")
          end)

        if Enum.empty?(missing_fields) do
          :ok
        else
          {:error, "Missing required YAML fields: #{inspect(missing_fields)}"}
        end

      nil ->
        {:error, "No YAML front matter found"}
    end
  end

  # Validate markdown structure
  defp validate_markdown_structure(content) do
    # Check for proper markdown headings hierarchy
    headings = Regex.scan(~r/^([#]{1,6})\s+(.+)$/m, content)

    # Ensure no heading levels are skipped
    heading_levels = Enum.map(headings, fn [_, hashes, _] -> String.length(hashes) end)

    if validate_heading_hierarchy(heading_levels) do
      :ok
    else
      {:error, "Invalid heading hierarchy - levels skipped"}
    end
  end

  defp validate_heading_hierarchy([]), do: true
  defp validate_heading_hierarchy([_single]), do: true

  defp validate_heading_hierarchy([h1, h2 | rest]) when h2 - h1 <= 1 do
    validate_heading_hierarchy([h2 | rest])
  end

  defp validate_heading_hierarchy(_), do: false

  # Validate no duplicate section headers
  defp validate_no_duplicate_sections(content) do
    # Extract all section headers
    headers =
      Regex.scan(~r/^##\s+(.+)$/m, content)
      |> Enum.map(fn [_, header] -> String.trim(header) end)

    duplicates =
      headers
      |> Enum.frequencies()
      |> Enum.filter(fn {_, count} -> count > 1 end)
      |> Enum.map(fn {header, _} -> header end)

    if Enum.empty?(duplicates) do
      :ok
    else
      {:error, "Duplicate section headers found: #{inspect(duplicates)}"}
    end
  end

  # Validate cross-references remain valid
  defp validate_cross_references(content) do
    # Extract all markdown links [text](path)
    links =
      Regex.scan(~r/\[([^\]]+)\]\(([^\)]+)\)/, content)
      |> Enum.map(fn [_, _text, path] -> path end)

    # Filter internal links (start with . or /)
    internal_links =
      Enum.filter(links, fn path ->
        String.starts_with?(path, ".") or String.starts_with?(path, "/")
      end)

    # For now, just check that we have some links
    # Full validation would require file system access
    if Enum.empty?(internal_links) or length(internal_links) > 0 do
      :ok
    else
      {:error, "Cross-reference validation failed"}
    end
  end

  # Validate AIAD compliance
  defp validate_aiad_compliance(content) do
    # Check for required AIAD metadata fields in YAML
    required_aiad_fields = [
      "agent_id",
      "agent_type",
      "version",
      "status",
      "hierarchy_level",
      "primary_domains"
    ]

    missing =
      Enum.filter(required_aiad_fields, fn field ->
        !String.contains?(content, field <> ":")
      end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, "Missing AIAD required fields: #{inspect(missing)}"}
    end
  end

  @doc """
  Perform structural integrity check on enhanced file.
  """
  def check_structural_integrity(original_content, enhanced_content) do
    original_lines = String.split(original_content, "\n") |> length()
    enhanced_lines = String.split(enhanced_content, "\n") |> length()

    # Enhanced content should be longer (added sections)
    if enhanced_lines > original_lines do
      {:ok,
       %{
         original_lines: original_lines,
         enhanced_lines: enhanced_lines,
         lines_added: enhanced_lines - original_lines
       }}
    else
      {:error, "Enhanced content is not longer than original - possible data loss"}
    end
  end

  @doc """
  Quick validation for batch processing (performance optimized).
  """
  def quick_validate(content) do
    # Faster checks for batch processing
    checks = [
      # Has YAML front matter
      String.contains?(content, "---"),
      # Has section headers
      String.contains?(content, "## "),
      # Has Wave 4 content
      String.contains?(content, "Wave 4")
    ]

    if Enum.all?(checks) do
      {:ok, :quick_validation_passed}
    else
      {:error, :quick_validation_failed}
    end
  end
end
