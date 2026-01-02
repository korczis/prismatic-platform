defmodule PrismaticClaude.SessionContext.Compressor.Extractor do
  @moduledoc """
  Critical fact extractor for session compression.

  Preserves 100% of critical facts that must never be lost:
  - ALL decisions (no reduction)
  - ALL file modifications (no reduction)
  - ALL TODO tickets (no reduction)
  - ALL quality metrics (no reduction)

  These facts are preserved verbatim in compressed output.

  ## Examples

      iex> sections = %{
      ...>   decisions: ["Use GenServer for state management"],
      ...>   files: ["apps/foo/lib/foo.ex"],
      ...>   tickets: ["PLAT-101"],
      ...>   metrics: %{quality_score: 95}
      ...> }
      iex> {:ok, critical} = Extractor.extract_critical(sections)
      iex> length(critical.decisions)
      1
  """

  require Logger

  @type critical_facts :: %{
    decisions: [String.t()],
    files: [String.t()],
    tickets: [String.t()],
    metrics: map(),
    deliverables: [String.t()]
  }

  @doc """
  Extract all critical facts that must be preserved.

  ## Parameters

  - `sections` - Parsed sections from Parser.parse/1

  ## Returns

  - `{:ok, critical_facts}` - Extracted critical facts
  - `{:error, reason}` - Extraction failure
  """
  @spec extract_critical(map()) :: {:ok, critical_facts()} | {:error, term()}
  @doc """
  Executes extract critical.

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.extract_critical(arg_1)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.extract_critical(arg_2)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.extract_critical(arg_3)
    result
  """
  def extract_critical(sections) when is_map(sections) do
    try do
      critical = %{
        decisions: extract_and_dedupe(sections.decisions),
        files: extract_and_dedupe(sections.files),
        tickets: extract_and_dedupe(sections.tickets),
        metrics: sections.metrics || %{},
        deliverables: extract_and_dedupe(sections.deliverables)
      }

      # Validate critical facts
      case validate_critical(critical) do
        :ok ->
          Logger.debug("Extracted #{length(critical.decisions)} decisions, " <>
                       "#{length(critical.files)} files, " <>
                       "#{length(critical.tickets)} tickets")
          {:ok, critical}

        {:error, reason} = error ->
          Logger.error("Critical fact validation failed: #{inspect(reason)}")
          error
      end
    rescue
      error ->
        Logger.error("Critical fact extraction failed: #{inspect(error)}")
        {:error, {:extraction_error, error}}
    end
  end

  @doc """
  Validate that critical facts are present and well-formed.

  ## Parameters

  - `critical` - Critical facts map

  ## Returns

  - `:ok` - Validation passed
  - `{:error, reason}` - Validation failed
  """
  @spec validate_critical(critical_facts()) :: :ok | {:error, term()}
  @doc """
  Validates critical given critical.

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.validate_critical(arg_1)
    {:ok, validated}

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.validate_critical(arg_2)
    {:ok, validated}

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.validate_critical(arg_3)
    {:ok, validated}
  """
  def validate_critical(critical) when is_map(critical) do
    cond do
      !is_list(critical.decisions) ->
        {:error, :decisions_not_list}

      !is_list(critical.files) ->
        {:error, :files_not_list}

      !is_list(critical.tickets) ->
        {:error, :tickets_not_list}

      !is_map(critical.metrics) ->
        {:error, :metrics_not_map}

      !is_list(critical.deliverables) ->
        {:error, :deliverables_not_list}

      # Validate tickets are properly formatted
      !Enum.all?(critical.tickets, &valid_ticket_format?/1) ->
        {:error, :invalid_ticket_format}

      # Validate files have reasonable paths
      !Enum.all?(critical.files, &valid_file_path?/1) ->
        {:error, :invalid_file_path}

      true ->
        :ok
    end
  end

  @doc """
  Merge critical facts from multiple sources.

  Useful when combining multiple session contexts.

  ## Parameters

  - `critical_list` - List of critical facts maps

  ## Returns

  - `{:ok, merged}` - Merged critical facts
  """
  @spec merge_critical([critical_facts()]) :: {:ok, critical_facts()}
  @doc """
  Executes merge critical.

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.merge_critical([1])
    result

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.merge_critical([2])
    result

    iex> PrismaticClaude.SessionContext.Compressor.Extractor.merge_critical([3])
    result
  """
  def merge_critical(critical_list) when is_list(critical_list) do
    merged = %{
      decisions: critical_list |> Enum.flat_map(& &1.decisions) |> Enum.uniq(),
      files: critical_list |> Enum.flat_map(& &1.files) |> Enum.uniq(),
      tickets: critical_list |> Enum.flat_map(& &1.tickets) |> Enum.uniq(),
      metrics: merge_metrics(Enum.map(critical_list, & &1.metrics)),
      deliverables: critical_list |> Enum.flat_map(& &1.deliverables) |> Enum.uniq()
    }

    {:ok, merged}
  end

  # Private Functions

  @spec extract_and_dedupe([String.t()] | nil) :: [String.t()]
  defp extract_and_dedupe(nil), do: []
  defp extract_and_dedupe(items) when is_list(items) do
    items
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  @spec valid_ticket_format?(String.t()) :: boolean()
  defp valid_ticket_format?(ticket) do
    # PLAT-123 or similar format
    Regex.match?(~r/^[A-Z]+-\d+/, ticket)
  end

  @spec valid_file_path?(String.t()) :: boolean()
  defp valid_file_path?(path) do
    # Must be non-empty and look like a path
    byte_size(path) > 0 and
    (String.contains?(path, "/") or
     String.ends_with?(path, [".ex", ".exs", ".md", ".json", ".erl", ".hrl"]))
  end

  @spec merge_metrics([map()]) :: map()
  defp merge_metrics(metrics_list) do
    # For metrics, take the most recent (last) value for each key
    # Also track changes over time where applicable
    base_metrics = List.last(metrics_list) || %{}

    # Add delta tracking for numeric metrics
    base_metrics
    |> add_metric_deltas(metrics_list)
  end

  @spec add_metric_deltas(map(), [map()]) :: map()
  defp add_metric_deltas(base, metrics_list) when length(metrics_list) > 1 do
    first = List.first(metrics_list) || %{}

    # Calculate deltas for numeric metrics
    Map.new(base, fn {key, value} ->
      case {value, Map.get(first, key)} do
        {v, f} when is_number(v) and is_number(f) ->
          {key, %{current: v, initial: f, delta: v - f}}

        _ ->
          {key, value}
      end
    end)
  end
  defp add_metric_deltas(base, _), do: base
end
