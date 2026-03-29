defmodule AIAD.MergeStrategy do
  @moduledoc """
  Intelligent merge strategies for AIAD knowledge transfer deployment.

  Provides 4 conflict resolution strategies for handling file conflicts
  during deployment, with special handling for CLAUDE.md section merging.

  ## Merge Strategies

  1. **overwrite** - Replace existing file completely with new content
  2. **preserve** - Keep existing file, skip new content
  3. **merge_sections** - Intelligent CLAUDE.md section-level merging
  4. **interactive** - User-guided conflict resolution (prompts for each conflict)

  ## CLAUDE.md Section Merging

  For CLAUDE.md files, `merge_sections/2` performs intelligent merging:
  - Detects markdown sections by header level
  - Merges sections by header name
  - Preserves existing sections not in new content
  - Adds new sections from incoming content
  - Updates existing sections with new content

  ## Examples

      # Overwrite strategy
      {:ok, content} = AIAD.MergeStrategy.overwrite(existing, incoming)

      # Preserve strategy
      {:ok, content} = AIAD.MergeStrategy.preserve(existing, incoming)

      # Merge CLAUDE.md sections
      {:ok, merged} = AIAD.MergeStrategy.merge_sections(existing_claude_md, incoming_claude_md)

      # Interactive resolution
      {:ok, content} = AIAD.MergeStrategy.interactive(existing, incoming, conflict_resolver_fn)
  """

  require Logger

  @type content :: String.t()
  @type strategy :: :overwrite | :preserve | :merge_sections | :interactive
  @type conflict_resolver :: (content(), content() -> {:ok, content()} | {:error, term()})
  @type section :: %{
          header: String.t(),
          level: non_neg_integer(),
          content: String.t()
        }

  @doc """
  Overwrite strategy: Replace existing content with incoming content.

  ## Parameters

  - `_existing` - Existing file content (ignored)
  - `incoming` - New content to use

  ## Returns

  - `{:ok, content}` - Returns incoming content
  """
  @spec overwrite(content(), content()) :: {:ok, content()}
  def overwrite(_existing, incoming) do
    {:ok, incoming}
  end

  @doc """
  Preserve strategy: Keep existing content, ignore incoming content.

  ## Parameters

  - `existing` - Existing file content (preserved)
  - `_incoming` - New content (ignored)

  ## Returns

  - `{:ok, content}` - Returns existing content
  """
  @spec preserve(content(), content()) :: {:ok, content()}
  def preserve(existing, _incoming) do
    {:ok, existing}
  end

  @doc """
  Merge sections strategy: Intelligent section-level merging for CLAUDE.md.

  Parses both files into markdown sections, merges by header name,
  preserves section order from existing file, appends new sections.

  ## Parameters

  - `existing` - Existing CLAUDE.md content
  - `incoming` - New CLAUDE.md content

  ## Returns

  - `{:ok, merged_content}` - Merged CLAUDE.md content
  - `{:error, reason}` - Merge failed
  """
  @spec merge_sections(content(), content()) :: {:ok, content()} | {:error, term()}
  def merge_sections(existing, incoming) do
    try do
      existing_sections = parse_markdown_sections(existing)
      incoming_sections = parse_markdown_sections(incoming)

      merged = merge_section_maps(existing_sections, incoming_sections)
      merged_content = sections_to_markdown(merged)

      Logger.info(
        "Merged #{length(merged)} sections (#{length(existing_sections)} existing, #{length(incoming_sections)} incoming)"
      )

      {:ok, merged_content}
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError, MatchError] ->
        Logger.error("Section merge failed: #{inspect(e)}")
        {:error, {:merge_failed, e}}
    end
  end

  @doc """
  Interactive strategy: User-guided conflict resolution.

  Calls the provided conflict resolver function to handle conflicts.
  The resolver receives existing and incoming content and returns
  the final content to use.

  ## Parameters

  - `existing` - Existing file content
  - `incoming` - New file content
  - `resolver` - Function to resolve conflict: `(existing, incoming) -> {:ok, content}`

  ## Returns

  - `{:ok, content}` - Resolved content
  - `{:error, reason}` - Resolution failed
  """
  @spec interactive(content(), content(), conflict_resolver()) ::
          {:ok, content()} | {:error, term()}
  def interactive(existing, incoming, resolver) when is_function(resolver, 2) do
    case resolver.(existing, incoming) do
      {:ok, content} = result ->
        Logger.info("Interactive conflict resolved (#{byte_size(content)} bytes)")
        result

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Detects conflicts between existing and incoming content.

  Returns conflict information if content differs.

  ## Parameters

  - `existing` - Existing file content
  - `incoming` - New file content

  ## Returns

  - `{:conflict, details}` - Content differs, conflict detected
  - `:no_conflict` - Content identical
  """
  @spec detect_conflict(content(), content()) ::
          {:conflict, map()} | :no_conflict
  def detect_conflict(existing, incoming) do
    if existing == incoming do
      :no_conflict
    else
      {:conflict,
       %{
         existing_size: byte_size(existing),
         incoming_size: byte_size(incoming),
         existing_lines: count_lines(existing),
         incoming_lines: count_lines(incoming)
       }}
    end
  end

  ## Private Functions - Section Parsing

  # Parses markdown content into sections by headers
  @spec parse_markdown_sections(content()) :: [section()]
  defp parse_markdown_sections(content) do
    lines = String.split(content, "\n")
    {sections, current} = parse_lines(lines, [], nil)

    # Add final section if exists
    sections = if current, do: sections ++ [finalize_section(current)], else: sections

    sections
  end

  # Recursively parses lines into sections
  @spec parse_lines([String.t()], [section()], section() | nil) :: {[section()], section() | nil}
  defp parse_lines([], sections, current_section) do
    {sections, current_section}
  end

  defp parse_lines([line | rest], sections, current_section) do
    case extract_header(line) do
      {:header, level, title} ->
        # Start new section, save previous
        new_section = %{header: title, level: level, content: ""}

        sections =
          if current_section do
            sections ++ [finalize_section(current_section)]
          else
            sections
          end

        parse_lines(rest, sections, new_section)

      :no_header ->
        # Add line to current section content
        updated_section =
          if current_section do
            Map.update!(current_section, :content, &(&1 <> line <> "\n"))
          else
            # Content before first header (preamble)
            %{header: "__preamble__", level: 0, content: line <> "\n"}
          end

        parse_lines(rest, sections, updated_section)
    end
  end

  # Extracts header level and title from markdown line
  @spec extract_header(String.t()) :: {:header, non_neg_integer(), String.t()} | :no_header
  defp extract_header(line) do
    case Regex.run(~r/^([#]{1,6})\s+(.+)$/, line) do
      [_full, hashes, title] ->
        level = String.length(hashes)
        {:header, level, String.trim(title)}

      nil ->
        :no_header
    end
  end

  # Finalizes section by trimming trailing whitespace
  @spec finalize_section(section()) :: section()
  defp finalize_section(section) do
    Map.update!(section, :content, &String.trim_trailing/1)
  end

  ## Private Functions - Section Merging

  # Merges existing and incoming section lists
  @spec merge_section_maps([section()], [section()]) :: [section()]
  defp merge_section_maps(existing_sections, incoming_sections) do
    # Create maps keyed by header for fast lookup
    existing_map = Map.new(existing_sections, fn s -> {s.header, s} end)
    incoming_map = Map.new(incoming_sections, fn s -> {s.header, s} end)

    # Merge: update existing sections, preserve order
    merged_existing =
      Enum.map(existing_sections, fn section ->
        case Map.get(incoming_map, section.header) do
          nil -> section
          incoming_section -> incoming_section
        end
      end)

    # Add new sections from incoming
    new_headers =
      MapSet.difference(MapSet.new(Map.keys(incoming_map)), MapSet.new(Map.keys(existing_map)))

    new_sections =
      new_headers
      |> MapSet.to_list()
      |> Enum.map(&Map.get(incoming_map, &1))
      |> Enum.sort_by(& &1.level)

    merged_existing ++ new_sections
  end

  # Converts sections back to markdown content
  @spec sections_to_markdown([section()]) :: content()
  defp sections_to_markdown(sections) do
    sections
    |> Enum.map(&section_to_markdown/1)
    |> Enum.join("\n\n")
    |> String.trim()
    |> Kernel.<>("\n")
  end

  # Converts single section to markdown
  @spec section_to_markdown(section()) :: String.t()
  defp section_to_markdown(%{header: "__preamble__", content: content}) do
    content
  end

  defp section_to_markdown(%{header: header, level: level, content: content}) do
    hashes = String.duplicate("#", level)
    "#{hashes} #{header}\n\n#{content}"
  end

  ## Private Functions - Utilities

  # Counts lines in content
  @spec count_lines(content()) :: non_neg_integer()
  defp count_lines(content) do
    content
    |> String.split("\n")
    |> length()
  end
end
