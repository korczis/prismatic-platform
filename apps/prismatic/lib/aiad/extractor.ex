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

  ## Examples

      iex> AIAD.Extractor.is_spec_block?({"agent-spec yaml", "..."})
      true

      iex> AIAD.Extractor.is_spec_block?({"bash", "#!/bin/bash"})
      false

  """
  def is_spec_block?({language, _content}) do
    Enum.any?(@spec_types, fn type ->
      String.starts_with?(language, type)
    end)
  end

  @doc """
  Parse a spec block and return structured data.

  ## Examples

      iex> AIAD.Extractor.parse_spec_block({"agent-spec yaml", "id: test"})
      {:ok, %{type: :agent_spec, format: :yaml, spec: %{"id" => "test"}}}

  """
  def parse_spec_block({language, content}) do
    {spec_type, format} = parse_language_tag(language)

    case parse_content(content, format) do
      {:ok, parsed} ->
        {:ok, %{type: spec_type, format: format, spec: parsed}}

      {:error, reason} ->
        {:error, {:parse_error, spec_type, reason}}
    end
  end

  # Parse language tag to extract spec type and format
  defp parse_language_tag(language) do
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

      true ->
        {:unknown, :unknown}
    end
  end

  # Extract format from language tag (e.g., "agent-spec yaml" -> :yaml)
  defp extract_format(language) do
    case String.split(language, " ", parts: 2) do
      [_type, format] ->
        format
        |> String.trim()
        |> String.downcase()
        |> safe_format_atom()

      _ ->
        :yaml
    end
  end

  # Memory Safety: Safe format atom conversion with whitelist
  defp safe_format_atom(format) when is_binary(format) do
    case format do
      "yaml" -> :yaml
      "yml" -> :yaml
      "toml" -> :toml
      "json" -> :json
      # Default to yaml for unknown formats
      _other -> :yaml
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
            value =
              String.trim_leading(line)
              |> String.trim_leading("- ")
              |> String.trim()
              |> parse_yaml_value()

            {acc, current_key, [value | current_array]}

          # Key-value pair
          String.contains?(line, ":") ->
            # Flush any pending array
            acc =
              if current_key && current_array != [] do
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

    final_acc =
      if last_key && last_array != [] do
        Map.put(final_acc, last_key, Enum.reverse(last_array))
      else
        final_acc
      end

    {:ok, final_acc}
  rescue
    _e in [RuntimeError, ArgumentError, MatchError] -> {:error, :invalid_yaml}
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
    # Silence unused variable warning
    _ = content
    {:ok, %{}}
  rescue
    _e in [RuntimeError, ArgumentError] -> {:error, :invalid_toml}
  end

  # Parse JSON content (Jason will be available when dependency is added)
  defp parse_json(content) do
    # Jason library not yet in dependencies - placeholder implementation
    # In production: Jason.decode(content)
    # Silence unused variable warning
    _ = content
    {:ok, %{}}
  rescue
    _e in [Jason.DecodeError, RuntimeError, ArgumentError] -> {:error, :invalid_json}
  end
end
