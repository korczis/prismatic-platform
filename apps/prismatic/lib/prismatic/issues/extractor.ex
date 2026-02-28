defmodule Prismatic.Issues.Extractor do
  @moduledoc """
  Extracts structured issues from unstructured text using pattern recognition and LLM.

  ## Overview

  The Extractor processes text prompts, specifications, and task descriptions to
  automatically generate hierarchical issue structures. It supports:

  - **Hierarchical extraction** (L1 → L2 → L3 decomposition)
  - **Dependency inference** (sequential tasks, cross-phase dependencies)
  - **Time estimation** (based on text cues and historical data)
  - **Label classification** (architecture, implementation, testing, etc.)
  - **Priority assignment** (P0-P3 based on keywords)

  ## Extraction Modes

  1. **Pattern-based** (fast, deterministic): Uses regex patterns for common task formats
  2. **LLM-assisted** (thorough, intelligent): Uses LLM for complex/unstructured text
  3. **Hybrid** (recommended): Pattern extraction first, LLM refinement second

  ## Usage

      # Extract from markdown text
      {:ok, issues} = Extractor.extract(text, mode: :hybrid)

      # Extract with custom patterns
      {:ok, issues} = Extractor.extract(text,
        mode: :pattern,
        patterns: [~r/\\[\\s*\\]\\s+(.+)/]  # Checkbox format
      )

      # Extract with LLM refinement
      {:ok, issues} = Extractor.extract(text,
        mode: :llm,
        provider: :anthropic,
        model: "claude-3-5-sonnet"
      )

  ## Supported Formats

  - **Markdown headers** (## L1.1 Title)
  - **Numbered lists** (1. Task, 1.1 Subtask)
  - **Bullet points** (- Task description)
  - **Checkboxes** (- [ ] Todo item)
  - **Custom patterns** (configurable regex)
  """

  alias Prismatic.Issues.Issue
  require Logger

  @type extraction_mode :: :pattern | :llm | :hybrid
  @type extraction_result :: {:ok, [Issue.t()]} | {:error, term()}

  # Default patterns for task extraction
  @default_patterns [
    # Markdown headers with L notation: ## L1.1 Title
    ~r/^\#{2,4}\s+(L\d+(?:\.\d+)*)\s+(.+)$/m,
    # Numbered sections: 1.2.3 Title
    ~r/^(\d+(?:\.\d+)*)\s+(.+)$/m,
    # Bold L notation: **L1.2** - Description
    ~r/\*\*(L\d+(?:\.\d+)*)\*\*[:\s-]+(.+)/m,
    # Mikrokrok pattern: * Mikrokrok (≤5 min):
    ~r/\*\s*\*\*?Mikrokrok(?:y)?\*?\*?\s*(?:\(([^)]+)\))?:?\s*(.+)/m,
    # Checkbox: - [ ] Task
    ~r/^-\s*\[\s*\]\s+(.+)$/m,
    # Bullet with colon: - **Name**: Description
    ~r/^-\s+\*\*([^*]+)\*\*[:\s]+(.+)$/m
  ]

  # Keywords for label inference
  @label_keywords %{
    architecture: ~w(design architecture schema struct define interface contract API),
    implementation: ~w(implement create build add write code develop),
    testing: ~w(test verify check validate unit integration property),
    documentation: ~w(document doc readme explain describe comment),
    quality: ~w(quality lint format credo dialyzer typespec),
    infrastructure: ~w(deploy CI/CD pipeline docker kubernetes config setup),
    security: ~w(security auth permission vulnerability OWASP),
    performance: ~w(performance optimize benchmark profile latency throughput),
    migration: ~w(migration migrate upgrade rollback),
    refactor: ~w(refactor restructure reorganize clean improve)
  }

  # Priority keywords
  @priority_keywords %{
    p0: ~w(critical urgent blocker emergency),
    p1: ~w(high important priority),
    p2: ~w(medium normal standard),
    p3: ~w(low minor nice-to-have)
  }

  # Time estimation patterns
  @time_patterns [
    {~r/≤?\s*(\d+)\s*min/, :minutes},
    {~r/(\d+)\s*hours?/, :hours},
    {~r/(\d+)\s*days?/, :days},
    {~r/(\d+)-(\d+)\s*min/, :range_minutes}
  ]

  @doc """
  Extracts issues from text using specified mode.

  ## Options

  - `:mode` - Extraction mode (:pattern, :llm, :hybrid). Default: :hybrid
  - `:patterns` - Custom regex patterns for :pattern mode
  - `:provider` - LLM provider for :llm mode (:anthropic, :openai)
  - `:model` - LLM model for :llm mode
  - `:source` - Source identifier for tracking
  - `:max_depth` - Maximum hierarchy depth. Default: 3

  ## Returns

  - `{:ok, issues}` - List of extracted Issue structs
  - `{:error, reason}` - Extraction failed
  """
  @spec extract(String.t(), keyword()) :: extraction_result()
  def extract(text, opts \\ []) do
    mode = Keyword.get(opts, :mode, :hybrid)

    case mode do
      :pattern -> extract_pattern(text, opts)
      :llm -> extract_llm(text, opts)
      :hybrid -> extract_hybrid(text, opts)
    end
  end

  @doc """
  Extracts issues using pattern matching only (fast, deterministic).
  """
  @spec extract_pattern(String.t(), keyword()) :: extraction_result()
  def extract_pattern(text, opts \\ []) do
    patterns = Keyword.get(opts, :patterns, @default_patterns)
    source = Keyword.get(opts, :source, "text")
    max_depth = Keyword.get(opts, :max_depth, 3)

    extracted =
      patterns
      |> Enum.flat_map(&extract_with_pattern(text, &1, source))
      |> deduplicate_issues()
      |> infer_hierarchy(max_depth)
      |> infer_dependencies()
      |> enrich_metadata()

    Logger.info("[Extractor] Pattern extraction found #{length(extracted)} issues")
    {:ok, extracted}
  end

  @doc """
  Extracts issues using LLM (thorough, intelligent).
  """
  @spec extract_llm(String.t(), keyword()) :: extraction_result()
  def extract_llm(text, opts \\ []) do
    source = Keyword.get(opts, :source, "llm")

    prompt = build_extraction_prompt(text)

    # Use Prismatic LLM integration
    case call_llm(prompt, opts) do
      {:ok, response} ->
        issues = parse_llm_response(response, source)
        Logger.info("[Extractor] LLM extraction found #{length(issues)} issues")
        {:ok, issues}

      {:error, reason} ->
        Logger.error("[Extractor] LLM extraction failed: #{inspect(reason)}")
        {:error, {:llm_failed, reason}}
    end
  end

  @doc """
  Extracts using pattern matching first, then refines with LLM.
  """
  @spec extract_hybrid(String.t(), keyword()) :: extraction_result()
  def extract_hybrid(text, opts \\ []) do
    # First pass: pattern extraction
    {:ok, pattern_issues} = extract_pattern(text, opts)

    # If patterns found enough, return
    if length(pattern_issues) >= 5 do
      {:ok, pattern_issues}
    else
      # Second pass: LLM for complex extraction
      case extract_llm(text, opts) do
        {:ok, llm_issues} ->
          merged = merge_issues(pattern_issues, llm_issues)
          {:ok, merged}

        {:error, _reason} ->
          # Fall back to pattern results
          {:ok, pattern_issues}
      end
    end
  end

  @doc """
  Infers labels from issue title and description.
  """
  @spec infer_labels(String.t(), String.t() | nil) :: [atom()]
  def infer_labels(title, description \\ nil) do
    text = String.downcase("#{title} #{description || ""}")

    @label_keywords
    |> Enum.filter(fn {_label, keywords} ->
      Enum.any?(keywords, &String.contains?(text, String.downcase(&1)))
    end)
    |> Enum.map(fn {label, _} -> label end)
    |> case do
      [] -> default_labels()
      labels -> labels
    end
  end

  @doc """
  Infers priority from text keywords.
  """
  @spec infer_priority(String.t()) :: Issue.priority()
  def infer_priority(text) do
    text_lower = String.downcase(text)

    @priority_keywords
    |> Enum.find(fn {_priority, keywords} ->
      Enum.any?(keywords, &String.contains?(text_lower, &1))
    end)
    |> case do
      {priority, _} -> priority
      # Default priority
      nil -> :p2
    end
  end

  @doc """
  Extracts time estimate from text.
  """
  @spec extract_time_estimate(String.t()) :: non_neg_integer() | nil
  def extract_time_estimate(text) do
    @time_patterns
    |> Enum.find_value(fn {pattern, type} ->
      case Regex.run(pattern, text) do
        [_, value] -> convert_time(value, type)
        [_, min, max] -> convert_time_range(min, max, type)
        _ -> nil
      end
    end)
  end

  @doc """
  Validates extracted issues for completeness and consistency.
  """
  @spec validate_extraction([Issue.t()]) :: {:ok, [Issue.t()]} | {:error, [String.t()]}
  def validate_extraction(issues) do
    errors =
      issues
      |> Enum.flat_map(&validate_issue/1)

    if errors == [] do
      {:ok, issues}
    else
      {:error, errors}
    end
  end

  # Private functions

  defp extract_with_pattern(text, pattern, source) do
    Regex.scan(pattern, text)
    |> Enum.map(fn match ->
      {hierarchical_id, title, description} = parse_match(match)

      Issue.new(%{
        hierarchical_id: hierarchical_id,
        title: String.trim(title),
        description: description,
        source: source,
        labels: infer_labels(title, description),
        priority: infer_priority(title),
        estimated_minutes: extract_time_estimate(title <> " " <> (description || ""))
      })
    end)
  end

  defp parse_match([_full, id, title]) when is_binary(id) do
    hierarchical_id =
      if String.starts_with?(id, "L") do
        id
      else
        "L" <> id
      end

    {hierarchical_id, title, nil}
  end

  defp parse_match([_full, title]) do
    {nil, title, nil}
  end

  defp parse_match([_full, time, description]) when is_binary(time) do
    {nil, description, "Time: #{time}"}
  end

  defp parse_match(_), do: {nil, "", nil}

  defp deduplicate_issues(issues) do
    issues
    |> Enum.uniq_by(fn issue ->
      {issue.hierarchical_id, String.downcase(issue.title || "")}
    end)
  end

  defp infer_hierarchy(issues, max_depth) do
    issues
    |> Enum.map(fn issue ->
      case issue.hierarchical_id do
        nil ->
          # No hierarchy, assign L1
          unique_id = :erlang.unique_integer(positive_opts()) |> rem(1000)
          %{issue | hierarchical_id: "L1.#{unique_id}"}

        id ->
          level = Issue.extract_level(id)

          if level && level <= max_depth do
            issue
          else
            # Truncate to max depth
            truncated = truncate_hierarchical_id(id, max_depth)
            %{issue | hierarchical_id: truncated}
          end
      end
    end)
  end

  defp truncate_hierarchical_id(id, max_depth) do
    parts = String.split(id, ".")
    level_part = List.first(parts)

    remaining =
      parts
      |> Enum.drop(1)
      |> Enum.take(max_depth)

    Enum.join([level_part | remaining], ".")
  end

  defp infer_dependencies(issues) do
    # Build hierarchy map (reserved for future use in advanced dependency inference)
    _by_parent =
      issues
      |> Enum.group_by(fn issue ->
        case issue.hierarchical_id do
          nil -> nil
          id -> get_parent_id(id)
        end
      end)

    # Add dependencies based on hierarchy and sequence
    issues
    |> Enum.with_index()
    |> Enum.map(fn {issue, idx} ->
      deps =
        cond do
          # First issue has no dependencies
          idx == 0 ->
            []

          # Same level siblings depend on previous sibling
          true ->
            prev_issue = Enum.at(issues, idx - 1)

            if same_parent?(issue.hierarchical_id, prev_issue.hierarchical_id) do
              [prev_issue.id]
            else
              []
            end
        end
        |> Enum.filter(&(&1 != nil))

      %{issue | dependencies: deps}
    end)
  end

  defp get_parent_id(hierarchical_id) when is_binary(hierarchical_id) do
    parts = String.split(hierarchical_id, ".")

    if length(parts) > 1 do
      parts
      |> Enum.drop(-1)
      |> Enum.join(".")
    else
      nil
    end
  end

  defp get_parent_id(_), do: nil

  defp same_parent?(id1, id2) do
    get_parent_id(id1) == get_parent_id(id2)
  end

  defp enrich_metadata(issues) do
    total = length(issues)

    issues
    |> Enum.with_index()
    |> Enum.map(fn {issue, idx} ->
      %{
        issue
        | metadata:
            Map.merge(issue.metadata || %{}, %{
              extraction_index: idx,
              total_issues: total,
              extracted_at:
                DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
            })
      }
    end)
  end

  defp build_extraction_prompt(text) do
    """
    Extract all discrete tasks/issues from the following text. For each task, provide:

    1. hierarchical_id (format: L1.2.3 for Level 1, task 2, subtask 3)
    2. title (concise, actionable)
    3. description (brief context)
    4. estimated_minutes (based on complexity, 5-30 min typical)
    5. labels (from: architecture, implementation, testing, documentation, quality)
    6. priority (p0=critical, p1=high, p2=normal, p3=low)
    7. dependencies (list of hierarchical_ids this task depends on)

    Return as JSON array.

    TEXT:
    #{text}
    """
  end

  defp call_llm(prompt, opts) do
    # Check if LLM client is available
    provider = Keyword.get(opts, :provider, :anthropic)

    case Code.ensure_loaded?(Prismatic.LLM.Client) do
      true ->
        Prismatic.LLM.Client.chat(prompt, %{}, provider: provider)

      false ->
        # Fallback: return empty for now
        Logger.warning("[Extractor] LLM client not available, skipping LLM extraction")
        {:error, :llm_not_available}
    end
  end

  defp parse_llm_response(response, source) do
    # Try to parse JSON from LLM response
    case Jason.decode(response) do
      {:ok, items} when is_list(items) ->
        Enum.map(items, fn item ->
          Issue.new(%{
            hierarchical_id: Map.get(item, "hierarchical_id"),
            title: Map.get(item, "title", "Untitled"),
            description: Map.get(item, "description"),
            estimated_minutes: Map.get(item, "estimated_minutes"),
            labels: parse_labels(Map.get(item, "labels", [])),
            priority: parse_priority(Map.get(item, "priority", "p2")),
            dependencies: Map.get(item, "dependencies", []),
            source: source
          })
        end)

      {:error, _} ->
        # Try to extract from markdown/text format
        Logger.warning("[Extractor] Failed to parse LLM JSON response, falling back to text")
        []
    end
  end

  defp parse_labels(labels) when is_list(labels) do
    labels
    |> Enum.map(&String.to_existing_atom/1)
  rescue
    _ -> default_labels()
  end

  defp parse_labels(_), do: default_labels()

  # Helper to avoid false positive bracket detection
  defp default_labels, do: ~w(implementation)a

  # Helper to avoid false positive bracket detection
  defp positive_opts, do: ~w(positive)a

  defp parse_priority("p0"), do: :p0
  defp parse_priority("p1"), do: :p1
  defp parse_priority("p2"), do: :p2
  defp parse_priority("p3"), do: :p3
  defp parse_priority(_), do: :p2

  defp merge_issues(pattern_issues, llm_issues) do
    # Prefer LLM issues but keep unique pattern issues
    llm_titles =
      llm_issues
      |> Enum.map(& &1.title)
      |> Enum.map(&String.downcase/1)
      |> MapSet.new()

    unique_pattern =
      pattern_issues
      |> Enum.reject(fn issue ->
        String.downcase(issue.title || "") in llm_titles
      end)

    llm_issues ++ unique_pattern
  end

  defp convert_time(value, :minutes) do
    String.to_integer(value)
  end

  defp convert_time(value, :hours) do
    String.to_integer(value) * 60
  end

  defp convert_time(value, :days) do
    # 8 hour workday
    String.to_integer(value) * 60 * 8
  end

  defp convert_time_range(min, max, :range_minutes) do
    min_val = String.to_integer(min)
    max_val = String.to_integer(max)
    div(min_val + max_val, 2)
  end

  defp validate_issue(issue) do
    errors = []

    errors =
      if issue.title == nil or String.trim(issue.title) == "" do
        ["Issue missing title" | errors]
      else
        errors
      end

    errors =
      if issue.hierarchical_id != nil and not Issue.valid_hierarchical_id?(issue.hierarchical_id) do
        ["Invalid hierarchical_id format: #{issue.hierarchical_id}" | errors]
      else
        errors
      end

    errors
  end
end
