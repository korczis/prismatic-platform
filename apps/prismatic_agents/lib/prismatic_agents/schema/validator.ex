defmodule PrismaticAgents.Schema.Validator do
  @moduledoc """
  Validates agent specifications against the frontmatter schema.

  Provides comprehensive validation for all agent specification files,
  workflow documents, and command definitions in the .claude directory.

  ## Usage

      # Validate single file
      {:ok, result} = Validator.validate_file("path/to/agent.md")

      # Validate all agents
      {:ok, results} = Validator.validate_all_agents()

      # Validate with detailed reporting
      Validator.validate_and_report()
  """

  alias PrismaticAgents.Schema.Frontmatter

  require Logger

  @type validation_result :: %{
          file: String.t(),
          valid: boolean(),
          errors: [String.t()],
          warnings: [String.t()],
          frontmatter: map() | nil
        }

  @doc """
  Validates a single markdown file's frontmatter.

  ## Examples

      # Validate a markdown file's frontmatter
      PrismaticAgents.Schema.Validator.validate_file(".claude/agents/meta/consolidation-architect.md")
      # => {:ok, %{valid: true, errors: [], warnings: []}}

  """
  @spec validate_file(String.t()) :: {:ok, validation_result()} | {:error, String.t()}
  def validate_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, frontmatter} <- extract_frontmatter(content),
         schema <- determine_schema(file_path),
         {:ok, validated} <- Frontmatter.validate_frontmatter(schema, frontmatter) do
      warnings = generate_warnings(file_path, validated)

      result = %{
        file: file_path,
        valid: true,
        errors: [],
        warnings: warnings,
        frontmatter: validated
      }

      {:ok, result}
    else
      {:error, :enoent} ->
        {:error, "File not found: #{file_path}"}

      {:error, :no_frontmatter} ->
        {:ok,
         %{
           file: file_path,
           valid: false,
           errors: ["No frontmatter found"],
           warnings: [],
           frontmatter: nil
         }}

      {:error, errors} when is_list(errors) ->
        {:ok,
         %{
           file: file_path,
           valid: false,
           errors: errors,
           warnings: [],
           frontmatter: nil
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Validates all agent specification files.
  """
  @spec validate_all_agents() :: {:ok, [validation_result()]} | {:error, String.t()}
  def validate_all_agents do
    base_path = Path.join([File.cwd!(), ".claude", "agents"])

    case File.ls(base_path) do
      {:ok, _} ->
        files = find_agent_files(base_path)
        results = Enum.map(files, &validate_file_safe/1)
        {:ok, results}

      {:error, reason} ->
        {:error, "Failed to read agents directory: #{inspect(reason)}"}
    end
  end

  @doc """
  Validates all workflow files.
  """
  @spec validate_all_workflows() :: {:ok, [validation_result()]} | {:error, String.t()}
  def validate_all_workflows do
    base_path = Path.join([File.cwd!(), ".claude", "workflows"])

    case File.ls(base_path) do
      {:ok, _} ->
        files = find_markdown_files(base_path)
        results = Enum.map(files, &validate_file_safe/1)
        {:ok, results}

      {:error, reason} ->
        {:error, "Failed to read workflows directory: #{inspect(reason)}"}
    end
  end

  @doc """
  Validates all command files.
  """
  @spec validate_all_commands() :: {:ok, [validation_result()]} | {:error, String.t()}
  def validate_all_commands do
    base_path = Path.join([File.cwd!(), ".claude", "commands"])

    case File.ls(base_path) do
      {:ok, _} ->
        files = find_markdown_files(base_path)
        results = Enum.map(files, &validate_file_safe/1)
        {:ok, results}

      {:error, reason} ->
        {:error, "Failed to read commands directory: #{inspect(reason)}"}
    end
  end

  @doc """
  Validates and generates a comprehensive report.

  ## Output

  Prints colored terminal output with:
  - Summary statistics
  - List of invalid files with errors
  - Warnings for all files
  - Recommendations for improvement
  """
  @spec validate_and_report() :: :ok
  def validate_and_report do
    IO.puts("\n🔍 Validating Prismatic Agent Specifications...\n")

    {:ok, agent_results} = validate_all_agents()
    {:ok, workflow_results} = validate_all_workflows()
    {:ok, command_results} = validate_all_commands()

    all_results = agent_results ++ workflow_results ++ command_results

    print_summary(all_results)
    print_errors(all_results)
    print_warnings(all_results)
    print_recommendations(all_results)

    :ok
  end

  # Private functions

  defp validate_file_safe(file_path) do
    case validate_file(file_path) do
      {:ok, result} -> result
      {:error, reason} -> %{file: file_path, valid: false, errors: [reason], warnings: []}
    end
  end

  defp find_agent_files(base_path) do
    find_files_via_git(base_path, &String.ends_with?(&1, ".md"))
  end

  defp find_markdown_files(base_path) do
    find_files_via_git(base_path, &String.ends_with?(&1, ".md"))
  end

  # O(1) indexed lookup via git ls-tree instead of O(n) filesystem traversal
  defp find_files_via_git(base_path, filter_fn) do
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(filter_fn)

      _ ->
        # Fallback to empty list if git command fails (e.g., not in a git repo)
        []
    end
  end

  defp extract_frontmatter(content) do
    case Regex.run(~r/^---\n(.*?)\n---/s, content) do
      [_, yaml_content] ->
        parse_yaml(yaml_content)

      nil ->
        {:error, :no_frontmatter}
    end
  end

  defp parse_yaml(yaml_content) do
    # Simple YAML parser for our needs
    # For production, consider using a proper YAML library
    lines = String.split(yaml_content, "\n")
    frontmatter = parse_yaml_lines(lines, %{}, nil)
    {:ok, frontmatter}
  rescue
    _ -> {:error, "Failed to parse YAML frontmatter"}
  end

  defp parse_yaml_lines([], acc, _current_key), do: acc

  defp parse_yaml_lines([line | rest], acc, current_key) do
    cond do
      # Comment line
      String.starts_with?(String.trim(line), "#") ->
        parse_yaml_lines(rest, acc, current_key)

      # List item
      String.starts_with?(String.trim(line), "- ") ->
        value = String.trim_leading(line, "- ") |> String.trim()
        list = Map.get(acc, current_key, [])
        parse_yaml_lines(rest, Map.put(acc, current_key, list ++ [value]), current_key)

      # Key-value pair
      String.contains?(line, ":") ->
        [key, value] = String.split(line, ":", parts: 2)
        key = String.trim(key)  # Keep as string to prevent atom table exhaustion
        value = String.trim(value)

        parsed_value =
          cond do
            value == "" -> []
            value == "true" -> true
            value == "false" -> false
            String.match?(value, ~r/^\d+$/) -> String.to_integer(value)
            String.match?(value, ~r/^\d+\.\d+$/) -> String.to_float(value)
            String.starts_with?(value, "[") and String.ends_with?(value, "]") -> parse_list(value)
            String.starts_with?(value, "{") and String.ends_with?(value, "}") -> parse_map(value)
            true -> value
          end

        parse_yaml_lines(rest, Map.put(acc, key, parsed_value), key)

      # Empty line
      String.trim(line) == "" ->
        parse_yaml_lines(rest, acc, current_key)

      # Continuation of previous value
      true ->
        parse_yaml_lines(rest, acc, current_key)
    end
  end

  defp parse_list(str) do
    str
    |> String.trim_leading("[")
    |> String.trim_trailing("]")
    |> String.split(",")
    |> Enum.map(&String.trim/1)
  end

  defp parse_map(str) do
    # Simple map parsing - for complex maps use proper YAML library
    str
    |> String.trim_leading("{")
    |> String.trim_trailing("}")
    |> String.split(",")
    |> Enum.map(fn pair ->
      [k, v] = String.split(pair, ":", parts: 2)
      {String.trim(k), String.trim(v)}
    end)
    |> Enum.into(%{})
  end

  defp determine_schema(file_path) do
    cond do
      String.contains?(file_path, "/agents/") -> Frontmatter.agent_schema()
      String.contains?(file_path, "/workflows/") -> Frontmatter.workflow_schema()
      String.contains?(file_path, "/commands/") -> Frontmatter.command_schema()
      true -> Frontmatter.agent_schema()
    end
  end

  defp generate_warnings(_file_path, frontmatter) do
    warnings = []

    # Check for missing optional but recommended fields
    warnings =
      if is_nil(Map.get(frontmatter, :elixir_implementation)) do
        ["No Elixir implementation specified" | warnings]
      else
        warnings
      end

    warnings =
      if is_nil(Map.get(frontmatter, :test_suite)) do
        ["No test suite specified" | warnings]
      else
        warnings
      end

    warnings =
      if is_nil(Map.get(frontmatter, :refinement_metrics)) do
        ["No refinement metrics specified" | warnings]
      else
        warnings
      end

    # Check if files actually exist
    warnings = check_file_existence(warnings, frontmatter, :elixir_implementation)
    warnings = check_file_existence(warnings, frontmatter, :test_suite)

    warnings
  end

  defp check_file_existence(warnings, frontmatter, key) do
    case Map.get(frontmatter, key) do
      nil ->
        warnings

      path ->
        full_path = Path.join(File.cwd!(), path)

        if File.exists?(full_path) do
          warnings
        else
          ["Referenced file does not exist: #{path}" | warnings]
        end
    end
  end

  defp print_summary(results) do
    total = length(results)
    valid = Enum.count(results, & &1.valid)
    invalid = total - valid

    IO.puts("📊 Summary:")
    IO.puts("  Total files: #{total}")
    IO.puts("  ✅ Valid: #{valid}")
    IO.puts("  ❌ Invalid: #{invalid}")
    IO.puts("")
  end

  defp print_errors(results) do
    invalid = Enum.filter(results, &(not &1.valid))

    if invalid != [] do
      IO.puts("❌ Files with Errors:\n")

      Enum.each(invalid, fn result ->
        IO.puts("  📄 #{Path.relative_to_cwd(result.file)}")

        Enum.each(result.errors, fn error ->
          IO.puts("     • #{error}")
        end)

        IO.puts("")
      end)
    end
  end

  defp print_warnings(results) do
    with_warnings = Enum.filter(results, &(&1.warnings != []))

    if with_warnings != [] do
      IO.puts("⚠️  Warnings:\n")

      Enum.each(with_warnings, fn result ->
        IO.puts("  📄 #{Path.relative_to_cwd(result.file)}")

        Enum.each(result.warnings, fn warning ->
          IO.puts("     • #{warning}")
        end)

        IO.puts("")
      end)
    end
  end

  defp print_recommendations(results) do
    IO.puts("💡 Recommendations:\n")

    # Count agents without Elixir implementations
    no_impl = Enum.count(results, fn r -> "No Elixir implementation" in r.warnings end)

    if no_impl > 0 do
      IO.puts("  • #{no_impl} agents need Elixir implementations")
    end

    # Count agents without test suites
    no_tests = Enum.count(results, fn r -> "No test suite" in r.warnings end)

    if no_tests > 0 do
      IO.puts("  • #{no_tests} agents need test suites")
    end

    # Count agents without refinement metrics
    no_metrics = Enum.count(results, fn r -> "No refinement metrics" in r.warnings end)

    if no_metrics > 0 do
      IO.puts("  • #{no_metrics} agents need refinement metrics")
    end

    IO.puts("")
  end
end
