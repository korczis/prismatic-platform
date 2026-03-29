defmodule AIAD.Parser do
  @moduledoc """
  Markdown parser for AIAD specification files.

  Extracts:
  - Front-matter (YAML/TOML)
  - Code blocks with language tags
  - Document content
  """

  @doc """
  Parse a markdown file and extract structured data.

  ## Examples

      iex> AIAD.Parser.parse_file(".aiad/agents/estimator.agent.md")
      {:ok, %{
        front_matter: %{},
        code_blocks: [{lang, content}, ...],
        content: "..."
      }}

  """
  def parse_file(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, parse(content)}
      {:error, reason} -> {:error, {:file_error, path, reason}}
    end
  end

  @doc """
  Parse markdown content and extract structured data.

  ## Examples

      iex> content = "# Title\\n\\n\`\`\`yaml\\nkey: value\\n\`\`\`"
      iex> AIAD.Parser.parse(content)
      %{
        front_matter: %{},
        code_blocks: [{"yaml", "key: value"}],
        content: "# Title\\n\\n\`\`\`yaml\\nkey: value\\n\`\`\`"
      }

  """
  def parse(content) when is_binary(content) do
    lines = String.split(content, "\n")

    {front_matter, remaining_lines} = extract_front_matter(lines)
    code_blocks = extract_code_blocks(remaining_lines)

    %{
      front_matter: front_matter,
      code_blocks: code_blocks,
      content: content
    }
  end

  # Extract YAML/TOML front-matter from beginning of document
  defp extract_front_matter(["---" | rest] = _lines) do
    case Enum.find_index(rest, &(&1 == "---")) do
      nil ->
        # No closing ---, treat as regular content
        {%{}, ["---" | rest]}

      index ->
        front_matter_lines = Enum.slice(rest, 0, index)
        remaining = Enum.drop(rest, index + 1)

        case parse_yaml(Enum.join(front_matter_lines, "\n")) do
          {:ok, data} -> {data, remaining}
          {:error, _} -> {%{}, ["---" | rest]}
        end
    end
  end

  defp extract_front_matter(["+++" | rest] = _lines) do
    case Enum.find_index(rest, &(&1 == "+++")) do
      nil ->
        # No closing +++, treat as regular content
        {%{}, ["+++" | rest]}

      index ->
        front_matter_lines = Enum.slice(rest, 0, index)
        remaining = Enum.drop(rest, index + 1)

        case parse_toml(Enum.join(front_matter_lines, "\n")) do
          {:ok, data} -> {data, remaining}
          {:error, _} -> {%{}, ["+++" | rest]}
        end
    end
  end

  defp extract_front_matter(lines), do: {%{}, lines}

  # Extract code blocks with language tags
  defp extract_code_blocks(lines) do
    extract_code_blocks(lines, [], nil, [])
  end

  defp extract_code_blocks([], blocks, nil, _acc), do: Enum.reverse(blocks)

  defp extract_code_blocks([], blocks, {lang, _start_line}, acc) do
    # Unclosed code block, include what we have
    content = acc |> Enum.reverse() |> Enum.join("\n")
    Enum.reverse([{lang, content} | blocks])
  end

  defp extract_code_blocks([line | rest], blocks, nil, _acc) do
    case parse_code_fence(line) do
      {:start, lang} ->
        extract_code_blocks(rest, blocks, {lang, length(blocks)}, [])

      :end ->
        # Closing fence without opening - ignore and continue
        extract_code_blocks(rest, blocks, nil, [])

      :none ->
        extract_code_blocks(rest, blocks, nil, [])
    end
  end

  defp extract_code_blocks([line | rest], blocks, {lang, _start} = state, acc) do
    case parse_code_fence(line) do
      :end ->
        content = acc |> Enum.reverse() |> Enum.join("\n")
        extract_code_blocks(rest, [{lang, content} | blocks], nil, [])

      :none ->
        extract_code_blocks(rest, blocks, state, [line | acc])

      {:start, _new_lang} ->
        # Nested code block? Treat as content
        extract_code_blocks(rest, blocks, state, [line | acc])
    end
  end

  # Parse code fence opening/closing
  defp parse_code_fence(line) do
    cond do
      String.starts_with?(line, "```") ->
        lang = String.trim_leading(line, "`") |> String.trim()

        if lang == "" do
          :end
        else
          {:start, lang}
        end

      String.starts_with?(line, "~~~") ->
        lang = String.trim_leading(line, "~") |> String.trim()

        if lang == "" do
          :end
        else
          {:start, lang}
        end

      true ->
        :none
    end
  end

  # Parse YAML (simplified - requires yaml_elixir in production)
  defp parse_yaml(content) do
    # For now, return empty map
    # In production: YamlElixir.read_from_string(content)
    # Silence unused variable warning
    _ = content
    {:ok, %{}}
  rescue
    _e in [RuntimeError, ArgumentError] -> {:error, :invalid_yaml}
  end

  # Parse TOML (simplified - requires toml-elixir in production)
  defp parse_toml(content) do
    # For now, return empty map
    # In production: Toml.decode(content)
    # Silence unused variable warning
    _ = content
    {:ok, %{}}
  rescue
    _e in [RuntimeError, ArgumentError] -> {:error, :invalid_toml}
  end
end
