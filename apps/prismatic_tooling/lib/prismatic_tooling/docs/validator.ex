defmodule PrismaticTooling.Docs.Validator do
  @moduledoc """
  Documentation validation for individual applications.

  This module performs comprehensive validation of documentation files
  including presence checking, structure validation, and content analysis.
  """

  @required_files ~w(README.md CLAUDE.md)

  # Required sections for README.md
  @readme_required_sections [
    "overview",
    "installation",
    "usage"
  ]

  # Required sections for CLAUDE.md
  @claude_required_sections [
    "overview",
    "architecture",
    "purpose"
  ]

  @type validation_result :: %{
          status: :ok | :error | :warning,
          issues: [map()],
          files_checked: non_neg_integer(),
          files_missing: [String.t()],
          files_present: [String.t()],
          sections_analysis: map()
        }

  @doc """
  Validates documentation for a specific application.

  ## Parameters

  - `app_path` - Path to the application directory
  - `app_name` - Name of the application
  - `opts` - Validation options

  ## Returns

  - `{:ok, validation_result}` - Validation results
  """
  @spec validate(String.t(), String.t(), keyword()) ::
          {:ok, validation_result()} | {:error, term()}
  def validate(app_path, app_name, opts \\ []) do
    check_links = Keyword.get(opts, :check_links, true)
    check_frontmatter = Keyword.get(opts, :check_frontmatter, true)

    # Check file presence
    {present, missing} = check_file_presence(app_path)

    # Analyze each present file
    file_analyses =
      present
      |> Enum.map(fn file ->
        file_path = Path.join(app_path, file)
        {file, analyze_file(file_path, file, app_name, check_links, check_frontmatter)}
      end)
      |> Map.new()

    # Collect all issues
    issues =
      missing
      |> Enum.map(fn file ->
        %{
          type: :missing_file,
          file: file,
          description: "Required file '#{file}' is missing",
          severity: :critical
        }
      end)
      |> Kernel.++(collect_file_issues(file_analyses))

    # Determine overall status
    status = determine_status(issues)

    result = %{
      status: status,
      issues: issues,
      files_checked: length(present),
      files_missing: missing,
      files_present: present,
      sections_analysis: extract_sections_analysis(file_analyses)
    }

    {:ok, result}
  end

  @doc """
  Validates a single documentation file.

  ## Parameters

  - `file_path` - Path to the file
  - `file_name` - Name of the file (README.md, CLAUDE.md, etc.)

  ## Returns

  - `{:ok, analysis}` - File analysis results
  """
  @spec validate_file(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def validate_file(file_path, file_name) do
    if File.exists?(file_path) do
      analysis = analyze_file(file_path, file_name, "unknown", true, true)
      {:ok, analysis}
    else
      {:error, :file_not_found}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp check_file_presence(app_path) do
    @required_files
    |> Enum.reduce({[], []}, fn file, {present, missing} ->
      file_path = Path.join(app_path, file)

      if File.exists?(file_path) do
        {[file | present], missing}
      else
        {present, [file | missing]}
      end
    end)
    |> then(fn {present, missing} -> {Enum.reverse(present), Enum.reverse(missing)} end)
  end

  defp analyze_file(file_path, file_name, app_name, check_links, check_frontmatter) do
    case File.read(file_path) do
      {:ok, content} ->
        %{
          exists: true,
          size: byte_size(content),
          lines: count_lines(content),
          sections: extract_sections(content),
          required_sections_present: check_required_sections(content, file_name),
          missing_sections: find_missing_sections(content, file_name),
          has_frontmatter: check_frontmatter and has_frontmatter?(content),
          frontmatter_valid: check_frontmatter and validate_frontmatter(content),
          internal_links: if(check_links, do: extract_internal_links(content), else: []),
          broken_links: if(check_links, do: check_internal_links(content, file_path), else: []),
          empty_sections: find_empty_sections(content),
          app_reference_valid: check_app_reference(content, app_name),
          issues: collect_content_issues(content, file_name, app_name)
        }

      {:error, reason} ->
        %{
          exists: false,
          error: reason,
          issues: [
            %{
              type: :read_error,
              description: "Failed to read file: #{inspect(reason)}",
              severity: :critical
            }
          ]
        }
    end
  end

  defp count_lines(content) do
    content
    |> String.split("\n")
    |> length()
  end

  defp extract_sections(content) do
    ~r/^##?\s+(.+)$/m
    |> Regex.scan(content)
    |> Enum.map(fn [_, heading] -> String.downcase(String.trim(heading)) end)
  end

  defp check_required_sections(content, "README.md") do
    sections = extract_sections(content) |> Enum.map(&normalize_section_name/1)

    Enum.all?(@readme_required_sections, fn required ->
      Enum.any?(sections, &section_matches?(&1, required))
    end)
  end

  defp check_required_sections(content, "CLAUDE.md") do
    sections = extract_sections(content) |> Enum.map(&normalize_section_name/1)

    Enum.all?(@claude_required_sections, fn required ->
      Enum.any?(sections, &section_matches?(&1, required))
    end)
  end

  defp check_required_sections(_content, _file), do: true

  defp find_missing_sections(content, "README.md") do
    sections = extract_sections(content) |> Enum.map(&normalize_section_name/1)

    @readme_required_sections
    |> Enum.reject(fn required ->
      Enum.any?(sections, &section_matches?(&1, required))
    end)
  end

  defp find_missing_sections(content, "CLAUDE.md") do
    sections = extract_sections(content) |> Enum.map(&normalize_section_name/1)

    @claude_required_sections
    |> Enum.reject(fn required ->
      Enum.any?(sections, &section_matches?(&1, required))
    end)
  end

  defp find_missing_sections(_content, _file), do: []

  defp normalize_section_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, " ")
    |> String.trim()
  end

  defp section_matches?(section, required) do
    String.contains?(section, required) or
      String.starts_with?(section, required) or
      section == required
  end

  defp has_frontmatter?(content) do
    String.starts_with?(content, "---\n")
  end

  defp validate_frontmatter(content) do
    if has_frontmatter?(content) do
      case Regex.run(~r/^---\n(.+?)\n---/s, content) do
        [_, frontmatter] ->
          # Basic YAML validation - check for key: value pairs
          String.contains?(frontmatter, ":")

        _ ->
          false
      end
    else
      true
    end
  end

  defp extract_internal_links(content) do
    ~r/\[([^\]]+)\]\(([^)]+)\)/
    |> Regex.scan(content)
    |> Enum.map(fn [_full, text, link] -> %{text: text, link: link} end)
    |> Enum.filter(fn %{link: link} ->
      not String.starts_with?(link, "http://") and
        not String.starts_with?(link, "https://") and
        not String.starts_with?(link, "#")
    end)
  end

  defp check_internal_links(content, file_path) do
    file_dir = Path.dirname(file_path)

    extract_internal_links(content)
    |> Enum.filter(fn %{link: link} ->
      target_path = Path.expand(link, file_dir)
      not File.exists?(target_path)
    end)
    |> Enum.map(fn link -> Map.put(link, :broken, true) end)
  end

  defp find_empty_sections(content) do
    # Split by headers and check for empty content
    parts = Regex.split(~r/^(##?\s+.+)$/m, content, include_captures: true)

    parts
    |> Enum.chunk_every(2, 2, :discard)
    |> Enum.filter(fn
      [_header, body] ->
        trimmed = String.trim(body)
        trimmed == "" or String.length(trimmed) < 10

      _ ->
        false
    end)
    |> Enum.map(fn [header, _] -> String.trim(header) end)
  end

  defp check_app_reference(content, app_name) do
    # Check if the app name is mentioned in the content
    app_name_readable = app_name |> String.replace("_", " ") |> String.capitalize()

    String.contains?(content, app_name) or
      String.contains?(content, app_name_readable)
  end

  defp collect_content_issues(content, file_name, app_name) do
    issues = []

    # Check minimum content length
    issues =
      if String.length(content) < 200 do
        [
          %{
            type: :insufficient_content,
            description: "File has less than 200 characters",
            severity: :high
          }
          | issues
        ]
      else
        issues
      end

    # Check for missing required sections
    missing = find_missing_sections(content, file_name)

    issues =
      if length(missing) > 0 do
        [
          %{
            type: :missing_sections,
            description: "Missing required sections: #{Enum.join(missing, ", ")}",
            severity: :high
          }
          | issues
        ]
      else
        issues
      end

    # Check for empty sections
    empty = find_empty_sections(content)

    issues =
      if length(empty) > 0 do
        [
          %{
            type: :empty_sections,
            description: "Empty sections: #{Enum.join(empty, ", ")}",
            severity: :medium
          }
          | issues
        ]
      else
        issues
      end

    # Check for app reference
    issues =
      if not check_app_reference(content, app_name) do
        [
          %{
            type: :missing_app_reference,
            description: "File does not reference the app name '#{app_name}'",
            severity: :low
          }
          | issues
        ]
      else
        issues
      end

    # Check for broken links
    broken = check_internal_links(content, file_name)

    issues =
      if length(broken) > 0 do
        links = Enum.map(broken, & &1.link) |> Enum.join(", ")

        [
          %{
            type: :broken_links,
            description: "Broken internal links: #{links}",
            severity: :medium
          }
          | issues
        ]
      else
        issues
      end

    Enum.reverse(issues)
  end

  defp collect_file_issues(file_analyses) do
    file_analyses
    |> Enum.flat_map(fn {file, analysis} ->
      (Map.get(analysis, :issues, []) || [])
      |> Enum.map(fn issue -> Map.put(issue, :file, file) end)
    end)
  end

  defp extract_sections_analysis(file_analyses) do
    file_analyses
    |> Enum.map(fn {file, analysis} ->
      {file,
       %{
         sections: Map.get(analysis, :sections, []),
         missing_sections: Map.get(analysis, :missing_sections, []),
         empty_sections: Map.get(analysis, :empty_sections, [])
       }}
    end)
    |> Map.new()
  end

  defp determine_status(issues) do
    cond do
      Enum.any?(issues, fn i -> i.severity == :critical end) -> :error
      Enum.any?(issues, fn i -> i.severity == :high end) -> :error
      Enum.any?(issues, fn i -> i.severity == :medium end) -> :warning
      true -> :ok
    end
  end
end
