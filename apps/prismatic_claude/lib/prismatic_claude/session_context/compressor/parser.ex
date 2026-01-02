defmodule PrismaticClaude.SessionContext.Compressor.Parser do
  @moduledoc """
  Markdown parser for session context files.

  Extracts structured sections from session markdown:
  - Objective/Mission
  - Actions/Steps
  - Decisions
  - Files Modified
  - TODO Tickets
  - Quality Metrics
  - Deliverables
  - Next Steps

  ## Examples

      iex> markdown = \"""
      ...> # Session: Feature X
      ...>
      ...> ## Objective
      ...> Implement feature X
      ...>
      ...> ## Actions
      ...> - Created foo.ex
      ...> \"""
      iex> {:ok, sections} = Parser.parse(markdown)
      iex> sections.objective
      "Implement feature X"
  """

  require Logger

  @type parsed_sections :: %{
    title: String.t(),
    objective: String.t(),
    actions: [String.t()],
    decisions: [String.t()],
    files: [String.t()],
    tickets: [String.t()],
    metrics: map(),
    deliverables: [String.t()],
    next_steps: [String.t()],
    raw_sections: %{String.t() => String.t()}
  }

  @doc """
  Parse markdown into structured sections.

  ## Parameters

  - `markdown` - Raw markdown content

  ## Returns

  - `{:ok, sections}` - Parsed sections map
  - `{:error, reason}` - Parse failure
  """
  @spec parse(String.t()) :: {:ok, parsed_sections()} | {:error, term()}
  @doc """
  Executes parse.

    iex> PrismaticClaude.SessionContext.Compressor.Parser.parse(arg_1)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Parser.parse(arg_2)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Parser.parse(arg_3)
    result
  """
  def parse(markdown) when is_binary(markdown) do
    try do
      sections = %{
        title: extract_title(markdown),
        objective: extract_section(markdown, ~r/##\s*(Objective|Mission|Goal)/i),
        actions: extract_list_items(markdown, ~r/##\s*Actions/i),
        decisions: extract_decisions(markdown),
        files: extract_files(markdown),
        tickets: extract_tickets(markdown),
        metrics: extract_metrics(markdown),
        deliverables: extract_list_items(markdown, ~r/##\s*(Deliverables|Key Deliverables)/i),
        next_steps: extract_list_items(markdown, ~r/##\s*(Next Steps|TODO|Remaining Work)/i),
        raw_sections: extract_all_sections(markdown)
      }

      {:ok, sections}
    rescue
      error ->
        Logger.error("Parse failed: #{inspect(error)}")
        {:error, {:parse_error, error}}
    end
  end

  # Private Functions

  @spec extract_title(String.t()) :: String.t()
  defp extract_title(markdown) do
    case Regex.run(~r/^#\s+(.+)$/m, markdown) do
      [_, title] -> String.trim(title)
      _ -> "Untitled Session"
    end
  end

  @spec extract_section(String.t(), Regex.t()) :: String.t()
  defp extract_section(markdown, header_pattern) do
    # Find section header and extract content until next header
    case Regex.run(header_pattern, markdown) do
      nil ->
        ""

      [full_match | _] ->
        # Find position of this header
        case :binary.match(markdown, full_match) do
          {start_pos, _len} ->
            # Get everything after this header
            rest_start = start_pos + byte_size(full_match)
            rest_length = byte_size(markdown) - start_pos - byte_size(full_match)
            rest = binary_part(markdown, rest_start, rest_length)

            # Extract until next ## header
            case Regex.run(~r/^##\s+/m, rest) do
              nil ->
                String.trim(rest)

              [next_header | _] ->
                case :binary.match(rest, next_header) do
                  {next_pos, _} ->
                    binary_part(rest, 0, next_pos)
                    |> String.trim()

                  :nomatch ->
                    String.trim(rest)
                end
            end

          :nomatch ->
            ""
        end
    end
  end

  @spec extract_list_items(String.t(), Regex.t()) :: [String.t()]
  defp extract_list_items(markdown, header_pattern) do
    section = extract_section(markdown, header_pattern)

    # Extract bullet points and numbered lists
    Regex.scan(~r/^[\s]*[-*+][\s]+(.+)$/m, section)
    |> Enum.map(fn [_, item] -> String.trim(item) end)
    |> Kernel.++(
      Regex.scan(~r/^[\s]*\d+\.[\s]+(.+)$/m, section)
      |> Enum.map(fn [_, item] -> String.trim(item) end)
    )
  end

  @spec extract_decisions(String.t()) :: [String.t()]
  defp extract_decisions(markdown) do
    # Look for decisions section first
    decisions = extract_list_items(markdown, ~r/##\s*(Decisions|Key Decisions)/i)

    # Also look for decision patterns in text
    inline_decisions = Regex.scan(~r/\*\*Decision\*\*:?\s*(.+)$/im, markdown)
    |> Enum.map(fn [_, decision] -> String.trim(decision) end)

    # Deduplicate by normalizing (removing **Decision**: prefix if present)
    all_decisions = (decisions ++ inline_decisions)
    |> Enum.map(fn d ->
      d
      |> String.replace(~r/^\*\*Decision\*\*:?\s*/i, "")
      |> String.trim()
    end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()

    all_decisions
  end

  @spec extract_files(String.t()) :: [String.t()]
  defp extract_files(markdown) do
    # Look for files section - this is the primary source
    files_section = extract_list_items(markdown, ~r/##\s*(Files?\s+(Modified|Changed|Created)|Modified Files|Changed Files)/i)

    # Normalize file paths from section (remove backticks if present)
    normalized_section = Enum.map(files_section, fn f ->
      f
      |> String.replace(~r/^`|`$/, "")
      |> String.trim()
    end)

    # Only look for inline files if no files section found
    inline_files = if Enum.empty?(normalized_section) do
      file_patterns = [
        ~r/`([a-zA-Z0-9_\-\/\.]+\.exs?)`/,
        ~r/`([a-zA-Z0-9_\-\/\.]+\.md)`/,
        ~r/`([a-zA-Z0-9_\-\/\.]+\.json)`/,
        ~r/(?:Created|Modified|Updated|Changed):\s*`?([a-zA-Z0-9_\-\/\.]+\.exs?)`?/i,
        ~r/(?:apps\/[a-zA-Z0-9_\-\/]+\.exs?)/
      ]

      Enum.flat_map(file_patterns, fn pattern ->
        Regex.scan(pattern, markdown)
        |> Enum.map(fn
          [_, file] -> String.trim(file)
          [file] -> String.trim(file)
        end)
      end)
    else
      []
    end

    (normalized_section ++ inline_files)
    |> Enum.uniq()
    |> Enum.filter(&valid_file_path?/1)
  end

  @spec extract_tickets(String.t()) :: [String.t()]
  defp extract_tickets(markdown) do
    # Look for TODO tickets section
    tickets_section = extract_list_items(markdown, ~r/##\s*(TODO\s*Tickets|Tickets Created|Outstanding\s*TODOs)/i)

    # Look for ticket references in text
    ticket_patterns = [
      ~r/PLAT-\d+/,
      ~r/TODO\(([A-Z]+-\d+)\)/,
      ~r/\[([A-Z]+-\d+)\]/
    ]

    inline_tickets = Enum.flat_map(ticket_patterns, fn pattern ->
      Regex.scan(pattern, markdown)
      |> Enum.map(fn
        [_, ticket] -> String.trim(ticket)
        [ticket] -> String.trim(ticket)
      end)
    end)

    (tickets_section ++ inline_tickets)
    |> Enum.uniq()
    |> Enum.filter(&valid_ticket?/1)
  end

  @spec extract_metrics(String.t()) :: map()
  defp extract_metrics(markdown) do
    metrics = %{}

    # Extract quality score
    metrics = case Regex.run(~r/Quality\s*Score:?\s*(\d+)\/100/i, markdown) do
      [_, score] -> Map.put(metrics, :quality_score, String.to_integer(score))
      _ -> metrics
    end

    # Extract compilation status
    metrics = case Regex.run(~r/Compilation:?\s*(✅|❌|PASS|FAIL|0\s*warnings)/i, markdown) do
      [_, status] -> Map.put(metrics, :compilation, normalize_status(status))
      _ -> metrics
    end

    # Extract test status
    metrics = case Regex.run(~r/Tests:?\s*(✅|❌|PASS|FAIL|\d+\/\d+\s*passing)/i, markdown) do
      [_, status] -> Map.put(metrics, :tests, normalize_status(status))
      _ -> metrics
    end

    # Extract TODO count (various formats: "TODO Count: 13", "TODOs: 13", "TODO: 13")
    metrics = case Regex.run(~r/TODO\s*Count:?\s*(\d+)/i, markdown) do
      [_, count] -> Map.put(metrics, :todo_count, String.to_integer(count))
      _ ->
        case Regex.run(~r/TODOs?:?\s*(\d+)/i, markdown) do
          [_, count] -> Map.put(metrics, :todo_count, String.to_integer(count))
          _ -> metrics
        end
    end

    # Extract Credo violations
    metrics = case Regex.run(~r/Credo:?\s*(\d+)\s*violations?/i, markdown) do
      [_, count] -> Map.put(metrics, :credo_violations, String.to_integer(count))
      _ -> metrics
    end

    # Extract compression ratio if this is already compressed
    metrics = case Regex.run(~r/Compression\s*Ratio:?\s*([\d\.]+):1/i, markdown) do
      [_, ratio] -> Map.put(metrics, :compression_ratio, String.to_float(ratio))
      _ -> metrics
    end

    metrics
  end

  @spec extract_all_sections(String.t()) :: %{String.t() => String.t()}
  defp extract_all_sections(markdown) do
    # Split by ## headers and create map
    Regex.scan(~r/##\s+([^\n]+)\n(.*?)(?=\n##\s+|\z)/s, markdown)
    |> Enum.map(fn [_, header, content] ->
      {String.trim(header), String.trim(content)}
    end)
    |> Enum.into(%{})
  end

  @spec valid_file_path?(String.t()) :: boolean()
  defp valid_file_path?(path) do
    String.contains?(path, "/") or String.ends_with?(path, [".ex", ".exs", ".md", ".json"])
  end

  @spec valid_ticket?(String.t()) :: boolean()
  defp valid_ticket?(ticket) do
    Regex.match?(~r/^[A-Z]+-\d+$/, ticket)
  end

  @spec normalize_status(String.t()) :: atom()
  defp normalize_status(status) do
    cond do
      String.match?(status, ~r/✅|PASS|0\s*warnings|passing/i) -> :pass
      String.match?(status, ~r/❌|FAIL/i) -> :fail
      true -> :unknown
    end
  end
end
