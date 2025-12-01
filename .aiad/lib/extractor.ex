defmodule AIAD.Extractor do
  @moduledoc """
  Extracts machine-readable specifications from parsed markdown documents.

  Handles:
  - agent-spec blocks
  - command-spec blocks
  - pipeline-spec blocks
  """

  @spec_types ~w(agent-spec command-spec pipeline-spec)

  @doc """
  Extract all specs from a parsed document.

  ## Examples

      iex> parsed = %{code_blocks: [{"agent-spec yaml", "id: test"}]}
      iex> AIAD.Extractor.extract_specs(parsed)
      [%{type: :agent_spec, spec: %{"id" => "test"}}]

  """
  def extract_specs(%{code_blocks: code_blocks}) do
    code_blocks
    |> Enum.filter(&is_spec_block?/1)
    |> Enum.map(&parse_spec_block/1)
    |> Enum.reject(&match?({:error, _}, &1))
  end

  @doc """
  Check if a code block is a spec block.

  Handles both formats:
  - ```command-spec yaml (backtick format)
  - command-spec: (YAML header format)

  ## Examples

      iex> AIAD.Extractor.is_spec_block?({"agent-spec yaml", "..."})
      true

      iex> AIAD.Extractor.is_spec_block?({"yaml", "command-spec:\\n  name: test"})
      true

      iex> AIAD.Extractor.is_spec_block?({"bash", "#!/bin/bash"})
      false

  """
  def is_spec_block?({language, content}) do
    # Check language tag (backtick format)
    language_match = Enum.any?(@spec_types, fn type ->
      String.starts_with?(language, type)
    end)

    # Check content for YAML header format (command-spec:, agent-spec:, pipeline-spec:)
    content_match = Enum.any?(@spec_types, fn type ->
      String.trim(content) |> String.starts_with?(type <> ":")
    end)

    language_match or content_match
  end

  @doc """
  Parse a spec block and return structured data.

  Handles both formats:
  - Backtick format: ```command-spec yaml
  - YAML header format: command-spec: in content

  ## Examples

      iex> AIAD.Extractor.parse_spec_block({"agent-spec yaml", "id: test"})
      {:ok, %{type: :agent_spec, format: :yaml, spec: %{"id" => "test"}}}

      iex> AIAD.Extractor.parse_spec_block({"yaml", "command-spec:\\n  id: test"})
      {:ok, %{type: :command_spec, format: :yaml, spec: %{"id" => "test"}}}

  """
  def parse_spec_block({language, content}) do
    {spec_type, format} = parse_language_tag(language, content)

    # If YAML header format, strip the header before parsing
    cleaned_content = strip_yaml_header(content, spec_type)

    case parse_content(cleaned_content, format) do
      {:ok, parsed} ->
        {:ok, %{type: spec_type, format: format, spec: parsed}}

      {:error, reason} ->
        {:error, {:parse_error, spec_type, reason}}
    end
  end

  # Parse language tag to extract spec type and format
  # Also checks content for YAML header format (command-spec:, etc.)
  defp parse_language_tag(language, content) do
    cond do
      String.starts_with?(language, "agent-spec") ->
        format = extract_format(language)
        {:agent_spec, format}

      String.starts_with?(language, "command-spec") ->
        format = extract_format(language)
        {:command_spec, format}

      String.starts_with?(language, "pipeline-spec") ->
        format = extract_format(language)
        {:pipeline_spec, format}

      # Check content for YAML header format
      String.trim(content) |> String.starts_with?("agent-spec:") ->
        {:agent_spec, :yaml}

      String.trim(content) |> String.starts_with?("command-spec:") ->
        {:command_spec, :yaml}

      String.trim(content) |> String.starts_with?("pipeline-spec:") ->
        {:pipeline_spec, :yaml}

      true ->
        {:unknown, :unknown}
    end
  end

  # Strip YAML header (command-spec:, agent-spec:, pipeline-spec:) from content
  defp strip_yaml_header(content, _spec_type) do
    header_patterns = [
      "agent-spec:",
      "command-spec:",
      "pipeline-spec:"
    ]

    # Check if content starts with any header pattern
    trimmed = String.trim(content)
    has_header = Enum.any?(header_patterns, fn pattern ->
      String.starts_with?(trimmed, pattern)
    end)

    if has_header do
      # Remove the header line and return the rest
      trimmed
      |> String.split("\n", parts: 2)
      |> List.last()
      |> String.trim_leading()
    else
      content
    end
  end

  # Whitelist of valid format atoms to prevent memory leak from String.to_atom
  @valid_formats %{
    "yaml" => :yaml,
    "yml" => :yaml,
    "toml" => :toml,
    "json" => :json
  }

  # Extract format from language tag (e.g., "agent-spec yaml" -> :yaml)
  defp extract_format(language) do
    case String.split(language, " ", parts: 2) do
      [_type, format] ->
        format_key =
          format
          |> String.trim()
          |> String.downcase()

        # Safe: Only use whitelisted formats, default to :yaml
        Map.get(@valid_formats, format_key, :yaml)

      _ ->
        :yaml
    end
  end

  # Parse content based on format
  defp parse_content(content, :yaml), do: parse_yaml(content)
  defp parse_content(content, :toml), do: parse_toml(content)
  defp parse_content(content, :json), do: parse_json(content)
  defp parse_content(_content, format), do: {:error, {:unsupported_format, format}}

  # Parse YAML content (simplified parser for AIAD specs)
  defp parse_yaml(content) do
    lines = String.split(content, "\n")

    result =
      lines
      |> Enum.reduce({%{}, nil, []}, fn line, {acc, current_key, current_array} ->
        cond do
          # Array item
          String.trim_leading(line) |> String.starts_with?("- ") && current_key ->
            value = String.trim_leading(line) |> String.trim_leading("- ") |> String.trim() |> parse_yaml_value()
            {acc, current_key, [value | current_array]}

          # Key-value pair
          String.contains?(line, ":") ->
            # Flush any pending array
            acc = if current_key && length(current_array) > 0 do
              Map.put(acc, current_key, Enum.reverse(current_array))
            else
              acc
            end

            case String.split(line, ":", parts: 2) do
              [key, value] ->
                key = String.trim(key)
                value_str = String.trim(value)

                if value_str == "" do
                  # Key without value, might be an array or object
                  {acc, key, []}
                else
                  parsed_value = parse_yaml_value(value_str)
                  {Map.put(acc, key, parsed_value), nil, []}
                end

              _ ->
                {acc, current_key, current_array}
            end

          true ->
            {acc, current_key, current_array}
        end
      end)

    # Flush final array if exists
    {final_acc, last_key, last_array} = result
    final_acc = if last_key && length(last_array) > 0 do
      Map.put(final_acc, last_key, Enum.reverse(last_array))
    else
      final_acc
    end

    {:ok, final_acc}
  rescue
    _ -> {:error, :invalid_yaml}
  end

  # Parse YAML value (simplified)
  defp parse_yaml_value(value) do
    cond do
      # Quoted string
      String.starts_with?(value, "\"") && String.ends_with?(value, "\"") ->
        String.slice(value, 1..-2//1)

      # Number
      String.match?(value, ~r/^\d+$/) ->
        String.to_integer(value)

      # Boolean
      value in ["true", "false"] ->
        value == "true"

      # Array (simplified - single line only)
      String.starts_with?(value, "[") && String.ends_with?(value, "]") ->
        value
        |> String.slice(1..-2//1)
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&parse_yaml_value/1)

      # Default: string
      true ->
        value
    end
  end

  # Parse TOML content
  defp parse_toml(content) do
    # Simplified implementation - in production use Toml
    # Toml.decode(content)
    _ = content  # Silence unused variable warning
    {:ok, %{}}
  rescue
    _ -> {:error, :invalid_toml}
  end

  # Parse JSON content (Jason will be available when dependency is added)
  defp parse_json(content) do
    # Jason library not yet in dependencies - placeholder implementation
    # In production: Jason.decode(content)
    _ = content  # Silence unused variable warning
    {:ok, %{}}
  rescue
    _ -> {:error, :invalid_json}
  end
end
