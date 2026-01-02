defmodule PrismaticClaude.SessionContext.Compressor.Formatter do
  @moduledoc """
  Output formatter for compressed session context.

  Formats compressed content as clean, readable markdown with:
  - Compression metadata header
  - Preserved critical facts (100% complete)
  - Summarized actions and context (reduced verbosity)
  - Structured sections for easy reading
  - Statistics and metrics

  ## Examples

      iex> critical = %{
      ...>   decisions: ["Use GenServer"],
      ...>   files: ["apps/foo/lib/foo.ex"],
      ...>   tickets: ["PLAT-101"],
      ...>   metrics: %{quality_score: 95}
      ...> }
      iex> summarized = %{
      ...>   objective: "Implement feature X",
      ...>   actions: ["Created foo.ex"],
      ...>   context: "Required for project Y"
      ...> }
      iex> {:ok, markdown} = Formatter.format(critical, summarized)
      iex> String.contains?(markdown, "## Critical Facts")
      true
  """

  require Logger

  @doc """
  Format critical and summarized content into compressed markdown.

  ## Parameters

  - `critical` - Critical facts from Extractor
  - `summarized` - Summarized content from Summarizer
  - `opts` - Formatting options
    - `:include_metadata` - Include compression metadata (default: true)
    - `:title` - Session title (default: extracted from content)

  ## Returns

  - `{:ok, markdown}` - Formatted markdown
  - `{:error, reason}` - Formatting failure
  """
  @spec format(map(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes format.

    iex> PrismaticClaude.SessionContext.Compressor.Formatter.format(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Formatter.format(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Formatter.format(arg_3, arg_3, arg_3)
    result
  """
  def format(critical, summarized, opts \\ []) do
    try do
      include_metadata = Keyword.get(opts, :include_metadata, true)
      title = Keyword.get(opts, :title, "Compressed Session Context")

      sections = [
        format_header(title, include_metadata),
        format_objective(summarized.objective),
        format_critical_facts(critical),
        format_actions(summarized.actions),
        format_context(summarized.context),
        format_next_steps(summarized.next_steps),
        format_metadata_footer(critical)
      ]

      markdown = sections
      |> Enum.reject(&(&1 == ""))
      |> Enum.join("\n\n")

      {:ok, markdown}
    rescue
      error ->
        Logger.error("Formatting failed: #{inspect(error)}")
        {:error, {:formatting_error, error}}
    end
  end

  # Private Functions

  @spec format_header(String.t(), boolean()) :: String.t()
  defp format_header(title, include_metadata) do
    header = """
    # #{title}

    **Status**: Compressed Session Context
    **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}
    """

    if include_metadata do
      header <> """
      **Compression**: Active (10:1 target ratio)
      **Preservation**: 100% critical facts retained
      """
    else
      header
    end
  end

  @spec format_objective(String.t()) :: String.t()
  defp format_objective(""), do: ""
  defp format_objective(objective) do
    """
    ## Objective

    #{objective}
    """
  end

  @spec format_critical_facts(map()) :: String.t()
  defp format_critical_facts(critical) do
    sections = [
      format_decisions(critical.decisions),
      format_files(critical.files),
      format_tickets(critical.tickets),
      format_deliverables(critical.deliverables),
      format_metrics(critical.metrics)
    ]

    facts_content = sections
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n\n")

    if facts_content != "" do
      """
      ## Critical Facts (100% Preserved)

      #{facts_content}
      """
    else
      ""
    end
  end

  @spec format_decisions([String.t()]) :: String.t()
  defp format_decisions([]), do: ""
  defp format_decisions(decisions) do
    items = Enum.map_join(decisions, "\n", &"- #{&1}")

    """
    ### Decisions (#{length(decisions)})

    #{items}
    """
  end

  @spec format_files([String.t()]) :: String.t()
  defp format_files([]), do: ""
  defp format_files(files) do
    items = Enum.map_join(files, "\n", &"- `#{&1}`")

    """
    ### Files Modified (#{length(files)})

    #{items}
    """
  end

  @spec format_tickets([String.t()]) :: String.t()
  defp format_tickets([]), do: ""
  defp format_tickets(tickets) do
    items = Enum.map_join(tickets, "\n", &"- #{&1}")

    """
    ### Action Items Tickets (#{length(tickets)})

    #{items}
    """
  end

  @spec format_deliverables([String.t()]) :: String.t()
  defp format_deliverables([]), do: ""
  defp format_deliverables(deliverables) do
    items = Enum.map_join(deliverables, "\n", &"- #{&1}")

    """
    ### Deliverables (#{length(deliverables)})

    #{items}
    """
  end

  @spec format_metrics(map()) :: String.t()
  defp format_metrics(metrics) when metrics == %{}, do: ""
  defp format_metrics(metrics) do
    items = metrics
    |> Enum.map(fn {key, value} ->
      format_metric_item(key, value)
    end)
    |> Enum.join("\n")

    """
    ### Quality Metrics

    #{items}
    """
  end

  @spec format_metric_item(atom(), term()) :: String.t()
  defp format_metric_item(key, value) when is_map(value) do
    # Handle delta metrics
    case value do
      %{current: curr, initial: init, delta: delta} ->
        sign = if delta >= 0, do: "+", else: ""
        "- **#{humanize_key(key)}**: #{curr} (#{sign}#{delta} from #{init})"

      _ ->
        "- **#{humanize_key(key)}**: #{inspect(value)}"
    end
  end
  defp format_metric_item(key, value) do
    formatted_value = case key do
      :quality_score -> "#{value}/100"
      :compilation -> format_status(value)
      :tests -> format_status(value)
      _ -> to_string(value)
    end

    "- **#{humanize_key(key)}**: #{formatted_value}"
  end

  @spec format_actions([String.t()]) :: String.t()
  defp format_actions([]), do: ""
  defp format_actions(actions) do
    items = actions
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {action, idx} -> "#{idx}. #{action}" end)

    """
    ## Actions Taken (Summarized)

    #{items}
    """
  end

  @spec format_context(String.t()) :: String.t()
  defp format_context(""), do: ""
  defp format_context(context) do
    """
    ## Context (Summarized)

    #{context}
    """
  end

  @spec format_next_steps([String.t()]) :: String.t()
  defp format_next_steps([]), do: ""
  defp format_next_steps(steps) do
    items = Enum.map_join(steps, "\n", &"- [ ] #{&1}")

    """
    ## Next Steps

    #{items}
    """
  end

  @spec format_metadata_footer(map()) :: String.t()
  defp format_metadata_footer(critical) do
    total_facts = length(critical.decisions) +
                  length(critical.files) +
                  length(critical.tickets) +
                  length(critical.deliverables)

    """
    ---

    **Compression Statistics**
    - Critical Facts Preserved: #{total_facts}
    - Decisions: #{length(critical.decisions)}
    - Files: #{length(critical.files)}
    - Tickets: #{length(critical.tickets)}
    - Deliverables: #{length(critical.deliverables)}

    _This is a compressed session context. All critical facts are preserved verbatim._
    """
  end

  @spec humanize_key(atom()) :: String.t()
  defp humanize_key(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  @spec format_status(atom()) :: String.t()
  defp format_status(:pass), do: "✅ PASS"
  defp format_status(:fail), do: "❌ FAIL"
  defp format_status(_), do: "⚠️ UNKNOWN"
end
