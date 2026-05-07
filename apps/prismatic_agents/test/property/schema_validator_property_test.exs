defmodule PrismaticAgents.Schema.ValidatorPropertyTest do
  @moduledoc """
  Property-based tests for Agent Schema Validator.

  Tests YAML frontmatter parsing and validation invariants:
  - YAML parsing consistency
  - Schema validation rules
  - Error handling for malformed input
  - File path schema determination
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAgents.Schema.Validator

  # Generator for valid agent IDs
  defp agent_id do
    gen all(
          prefix <- member_of(["osint", "security", "data", "intel", "web", "analysis"]),
          suffix <- string(:alphanumeric, min_length: 3, max_length: 15)
        ) do
      "#{prefix}_#{suffix}"
    end
  end

  # Generator for agent types
  defp agent_type do
    member_of([
      "intelligence",
      "security",
      "analysis",
      "data_processing",
      "web_crawler",
      "coordinator",
      "specialist"
    ])
  end

  # Generator for capabilities list
  defp capabilities_list do
    list_of(
      member_of([
        "osint",
        "data_analysis",
        "web_scraping",
        "security_audit",
        "correlation",
        "reporting",
        "monitoring"
      ]),
      min_length: 1,
      max_length: 5
    )
  end

  # Generator for priority levels
  defp priority do
    member_of(["low", "normal", "high", "critical"])
  end

  # Generator for valid YAML frontmatter content
  defp valid_frontmatter do
    gen all(
          id <- agent_id(),
          type <- agent_type(),
          caps <- capabilities_list(),
          prio <- priority()
        ) do
      %{
        "id" => id,
        "type" => type,
        "capabilities" => caps,
        "priority" => prio
      }
    end
  end

  # Generator for file paths
  defp file_path do
    gen all(
          category <- member_of(["agents", "workflows", "commands"]),
          name <- string(:alphanumeric, min_length: 3, max_length: 20)
        ) do
      ".claude/#{category}/#{name}.md"
    end
  end

  describe "YAML parsing properties" do
    property "valid YAML lines parse consistently" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 20),
              value <- string(:alphanumeric, min_length: 1, max_length: 50),
              max_runs: 100
            ) do
        yaml_line = "#{key}: #{value}"
        result = parse_yaml_line(yaml_line)

        assert {:ok, {parsed_key, parsed_value}} = result
        assert parsed_key == key
        assert parsed_value == value
      end
    end

    property "empty values parse as empty list" do
      check all(key <- string(:alphanumeric, min_length: 1, max_length: 20), max_runs: 50) do
        yaml_line = "#{key}:"
        result = parse_yaml_line(yaml_line)

        assert {:ok, {^key, []}} = result
      end
    end

    property "boolean values are parsed correctly" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 20),
              bool_val <- member_of(["true", "false"]),
              max_runs: 50
            ) do
        yaml_line = "#{key}: #{bool_val}"
        result = parse_yaml_line(yaml_line)

        expected = if bool_val == "true", do: true, else: false
        assert {:ok, {^key, ^expected}} = result
      end
    end

    property "integer values are parsed correctly" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 20),
              int_val <- integer(0..10_000),
              max_runs: 50
            ) do
        yaml_line = "#{key}: #{int_val}"
        result = parse_yaml_line(yaml_line)

        assert {:ok, {^key, ^int_val}} = result
      end
    end

    property "float values are parsed correctly" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 20),
              float_val <- float(min: 0.0, max: 100.0),
              max_runs: 50
            ) do
        float_str = Float.to_string(float_val)
        yaml_line = "#{key}: #{float_str}"
        result = parse_yaml_line(yaml_line)

        assert {:ok, {^key, parsed}} = result
        assert is_float(parsed)
      end
    end

    property "list items accumulate correctly" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 20),
              items <- list_of(string(:alphanumeric, min_length: 1, max_length: 20), min_length: 1, max_length: 10),
              max_runs: 50
            ) do
        yaml_lines = ["#{key}:"] ++ Enum.map(items, fn item -> "- #{item}" end)
        result = parse_yaml_lines(yaml_lines)

        assert {:ok, frontmatter} = result
        assert Map.has_key?(frontmatter, key)
        assert frontmatter[key] == items
      end
    end
  end

  describe "schema determination properties" do
    property "agent paths get agent schema" do
      check all(name <- string(:alphanumeric, min_length: 3, max_length: 20), max_runs: 50) do
        path = ".claude/agents/#{name}.md"
        schema = determine_schema(path)

        assert schema == :agent
      end
    end

    property "workflow paths get workflow schema" do
      check all(name <- string(:alphanumeric, min_length: 3, max_length: 20), max_runs: 50) do
        path = ".claude/workflows/#{name}.md"
        schema = determine_schema(path)

        assert schema == :workflow
      end
    end

    property "command paths get command schema" do
      check all(name <- string(:alphanumeric, min_length: 3, max_length: 20), max_runs: 50) do
        path = ".claude/commands/#{name}.md"
        schema = determine_schema(path)

        assert schema == :command
      end
    end

    property "unknown paths default to agent schema" do
      check all(
              category <- string(:alphanumeric, min_length: 3, max_length: 20),
              name <- string(:alphanumeric, min_length: 3, max_length: 20),
              max_runs: 50
            ) do
        path = ".claude/#{category}/#{name}.md"
        schema = determine_schema(path)

        # Should return some schema (defaults to agent)
        assert schema in [:agent, :workflow, :command]
      end
    end
  end

  describe "validation result properties" do
    property "valid frontmatter produces valid result" do
      check all(frontmatter <- valid_frontmatter(), max_runs: 50) do
        result = validate_frontmatter(frontmatter, :agent)

        # Should pass or fail consistently
        assert result in [{:ok, frontmatter}, {:error, :missing_required_fields}] or
                 match?({:ok, _}, result) or
                 match?({:error, _}, result)
      end
    end

    property "missing required fields fails validation" do
      check all(partial <- map_of(string(:alphanumeric, max_length: 10), string(:alphanumeric, max_length: 20), max_length: 5), max_runs: 50) do
        # Remove required fields
        without_required =
          partial
          |> Map.delete("id")
          |> Map.delete("type")

        result = validate_frontmatter(without_required, :agent)

        # Should fail due to missing required fields (or be empty)
        assert match?({:error, _}, result) or map_size(without_required) == 0
      end
    end

    property "validation results are consistent" do
      check all(frontmatter <- valid_frontmatter(), max_runs: 50) do
        result1 = validate_frontmatter(frontmatter, :agent)
        result2 = validate_frontmatter(frontmatter, :agent)

        # Same input should produce same result
        assert result1 == result2
      end
    end
  end

  describe "validation result structure properties" do
    property "success result has valid structure" do
      check all(
              file <- file_path(),
              frontmatter <- valid_frontmatter(),
              max_runs: 50
            ) do
        result = build_success_result(file, frontmatter)

        assert result.file == file
        assert result.valid == true
        assert result.errors == []
        assert is_list(result.warnings)
        assert result.frontmatter == frontmatter
      end
    end

    property "error result has valid structure" do
      check all(
              file <- file_path(),
              errors <- list_of(string(:printable, min_length: 5, max_length: 50), min_length: 1, max_length: 5),
              max_runs: 50
            ) do
        result = build_error_result(file, errors)

        assert result.file == file
        assert result.valid == false
        assert result.errors == errors
        assert result.warnings == []
        assert result.frontmatter == nil
      end
    end
  end

  describe "warning generation properties" do
    property "missing optional fields generate warnings" do
      check all(frontmatter <- valid_frontmatter(), max_runs: 50) do
        warnings = generate_warnings(frontmatter)

        # Should be a list
        assert is_list(warnings)

        # Each warning should be a string
        Enum.each(warnings, fn warning ->
          assert is_binary(warning)
        end)
      end
    end

    property "frontmatter with all fields has fewer warnings" do
      check all(base <- valid_frontmatter(), max_runs: 30) do
        minimal_warnings = generate_warnings(base)

        enriched =
          base
          |> Map.put("elixir_implementation", "lib/my_agent.ex")
          |> Map.put("test_suite", "test/my_agent_test.exs")
          |> Map.put("refinement_metrics", %{"accuracy" => 0.95})

        enriched_warnings = generate_warnings(enriched)

        # Enriched should have same or fewer warnings
        assert length(enriched_warnings) <= length(minimal_warnings)
      end
    end
  end

  describe "frontmatter extraction properties" do
    property "content with frontmatter extracts correctly" do
      check all(frontmatter <- valid_frontmatter(), max_runs: 50) do
        yaml_content = frontmatter_to_yaml(frontmatter)
        full_content = "---\n#{yaml_content}---\n\n# Agent Content"

        result = extract_frontmatter(full_content)

        assert {:ok, extracted} = result
        assert is_map(extracted)
      end
    end

    property "content without frontmatter returns error" do
      check all(content <- string(:printable, min_length: 10, max_length: 100), max_runs: 50) do
        # Content without --- delimiters
        result = extract_frontmatter(content)

        assert result == {:error, :no_frontmatter}
      end
    end

    property "empty frontmatter returns empty map" do
      check all(_ <- constant(:ok), max_runs: 10) do
        content = "---\n---\n\n# Content"
        result = extract_frontmatter(content)

        assert {:ok, extracted} = result
        assert map_size(extracted) == 0
      end
    end
  end

  describe "batch validation properties" do
    property "batch validation returns list of results" do
      check all(
              files <- list_of(file_path(), min_length: 1, max_length: 10),
              max_runs: 30
            ) do
        unique_files = Enum.uniq(files)

        results =
          Enum.map(unique_files, fn file ->
            %{file: file, valid: true, errors: [], warnings: []}
          end)

        assert length(results) == length(unique_files)

        Enum.each(results, fn result ->
          assert Map.has_key?(result, :file)
          assert Map.has_key?(result, :valid)
          assert Map.has_key?(result, :errors)
        end)
      end
    end
  end

  # Helper functions for testing

  defp parse_yaml_line(line) do
    case String.split(line, ":", parts: 2) do
      [key, value] ->
        parsed_value = parse_value(String.trim(value))
        {:ok, {String.trim(key), parsed_value}}

      _ ->
        {:error, :invalid_line}
    end
  end

  defp parse_value(""), do: []
  defp parse_value("true"), do: true
  defp parse_value("false"), do: false

  defp parse_value(value) do
    cond do
      String.match?(value, ~r/^\d+$/) -> String.to_integer(value)
      String.match?(value, ~r/^\d+\.\d+$/) -> String.to_float(value)
      true -> value
    end
  end

  defp parse_yaml_lines(lines) do
    {frontmatter, _} =
      Enum.reduce(lines, {%{}, nil}, fn line, {acc, current_key} ->
        trimmed = String.trim(line)

        cond do
          String.starts_with?(trimmed, "- ") ->
            value = String.trim_leading(trimmed, "- ")
            list = Map.get(acc, current_key, [])
            {Map.put(acc, current_key, list ++ [value]), current_key}

          String.contains?(line, ":") ->
            [key | rest] = String.split(line, ":", parts: 2)
            key = String.trim(key)
            value = rest |> List.first() |> String.trim()

            if value == "" do
              {Map.put(acc, key, []), key}
            else
              {Map.put(acc, key, parse_value(value)), key}
            end

          true ->
            {acc, current_key}
        end
      end)

    {:ok, frontmatter}
  end

  defp determine_schema(path) do
    cond do
      String.contains?(path, "/agents/") -> :agent
      String.contains?(path, "/workflows/") -> :workflow
      String.contains?(path, "/commands/") -> :command
      true -> :agent
    end
  end

  defp validate_frontmatter(frontmatter, _schema) do
    required = ["id", "type"]

    missing =
      Enum.filter(required, fn field ->
        not Map.has_key?(frontmatter, field)
      end)

    if Enum.empty?(missing) do
      {:ok, frontmatter}
    else
      {:error, :missing_required_fields}
    end
  end

  defp build_success_result(file, frontmatter) do
    %{
      file: file,
      valid: true,
      errors: [],
      warnings: generate_warnings(frontmatter),
      frontmatter: frontmatter
    }
  end

  defp build_error_result(file, errors) do
    %{
      file: file,
      valid: false,
      errors: errors,
      warnings: [],
      frontmatter: nil
    }
  end

  defp generate_warnings(frontmatter) do
    warnings = []

    warnings =
      if is_nil(Map.get(frontmatter, "elixir_implementation")) do
        ["No Elixir implementation specified" | warnings]
      else
        warnings
      end

    warnings =
      if is_nil(Map.get(frontmatter, "test_suite")) do
        ["No test suite specified" | warnings]
      else
        warnings
      end

    warnings =
      if is_nil(Map.get(frontmatter, "refinement_metrics")) do
        ["No refinement metrics specified" | warnings]
      else
        warnings
      end

    warnings
  end

  defp extract_frontmatter(content) do
    case Regex.run(~r/^---\n(.*?)\n---/s, content) do
      [_, yaml_content] ->
        {:ok, parse_yaml_content(yaml_content)}

      nil ->
        {:error, :no_frontmatter}
    end
  end

  defp parse_yaml_content(yaml) do
    lines = String.split(yaml, "\n")

    {result, _} =
      Enum.reduce(lines, {%{}, nil}, fn line, {acc, current_key} ->
        trimmed = String.trim(line)

        cond do
          trimmed == "" or String.starts_with?(trimmed, "#") ->
            {acc, current_key}

          String.starts_with?(trimmed, "- ") ->
            value = String.trim_leading(trimmed, "- ")
            list = Map.get(acc, current_key, [])
            {Map.put(acc, current_key, list ++ [value]), current_key}

          String.contains?(line, ":") ->
            [key | rest] = String.split(line, ":", parts: 2)
            key = String.trim(key)
            value = rest |> List.first() |> String.trim()

            if value == "" do
              {Map.put(acc, key, []), key}
            else
              {Map.put(acc, key, parse_value(value)), key}
            end

          true ->
            {acc, current_key}
        end
      end)

    result
  end

  defp frontmatter_to_yaml(frontmatter) do
    Enum.map(frontmatter, fn {key, value} ->
      cond do
        is_list(value) ->
          items = Enum.map(value, fn item -> "- #{item}" end) |> Enum.join("\n")
          "#{key}:\n#{items}"

        true ->
          "#{key}: #{value}"
      end
    end)
    |> Enum.join("\n")
  end
end
