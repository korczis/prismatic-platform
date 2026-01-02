defmodule PrismaticCompliance.Mapping.EvidenceExtractor do
  @moduledoc """
  Extracts and normalizes evidence from IR/PVM investigation results.

  The EvidenceExtractor transforms raw IR results into normalized Evidence
  structs that can be matched against compliance controls.

  ## Extraction Process

  1. Validate IR result structure
  2. Filter by confidence threshold
  3. Extract relevant fields
  4. Normalize evidence types
  5. Build metadata

  ## Options

  - `:confidence_threshold` - Minimum confidence to include (default: 0.7)
  - `:include_low_confidence` - Include all evidence regardless of confidence
  - `:evidence_types` - Filter to specific evidence types
  - `:agent_ids` - Filter to specific agents

  ## Examples

      {:ok, evidence} = EvidenceExtractor.extract(ir_results)

      {:ok, evidence} = EvidenceExtractor.extract(ir_results,
        confidence_threshold: 0.85,
        evidence_types: [:analysis, :risk_score]
      )

  """

  alias PrismaticCompliance.Schema.Evidence

  require Logger

  @default_confidence_threshold 0.7

  @doc """
  Extracts evidence from a list of IR results.

  ## Options

  - `:confidence_threshold` - Minimum confidence (default: 0.7)
  - `:include_low_confidence` - Include all evidence (default: false)
  - `:evidence_types` - Filter by types (default: all)
  - `:agent_ids` - Filter by agents (default: all)

  ## Examples

      {:ok, evidence} = EvidenceExtractor.extract(ir_results)

  """
  @spec extract([map()], keyword()) :: {:ok, [Evidence.t()]} | {:error, term()}
  @doc """
  Executes extract.

iex> PrismaticCompliance.Mapping.EvidenceExtractor.extract(arg_1, arg_1)
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.extract(arg_2, arg_2)
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.extract(arg_3, arg_3)
    result
  """
  def extract(ir_results, opts \\ []) when is_list(ir_results) do
    threshold = Keyword.get(opts, :confidence_threshold, @default_confidence_threshold)
    include_low = Keyword.get(opts, :include_low_confidence, false)
    type_filter = Keyword.get(opts, :evidence_types)
    agent_filter = Keyword.get(opts, :agent_ids)

    evidence =
      ir_results
      |> Enum.filter(&valid_ir_result?/1)
      |> maybe_filter_by_confidence(threshold, include_low)
      |> maybe_filter_by_type(type_filter)
      |> maybe_filter_by_agent(agent_filter)
      |> Enum.map(&extract_evidence/1)
      |> Enum.reject(&is_nil/1)

    Logger.debug("Extracted #{length(evidence)} evidence items from #{length(ir_results)} IR results")

    {:ok, evidence}
  end

  @doc """
  Extracts evidence from a single IR result.

  ## Examples

      evidence = EvidenceExtractor.extract_single(ir_result)

  """
  @spec extract_single(map()) :: Evidence.t() | nil
  @doc """
  Executes extract single.

iex> PrismaticCompliance.Mapping.EvidenceExtractor.extract_single(arg_1)
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.extract_single(arg_2)
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.extract_single(arg_3)
    result
  """
  def extract_single(ir_result) when is_map(ir_result) do
    if valid_ir_result?(ir_result) do
      extract_evidence(ir_result)
    else
      nil
    end
  end

  @doc """
  Groups evidence by type.

  ## Examples

      EvidenceExtractor.group_by_type(evidence_list)
      %{
        osint_data: [%Evidence{...}],
        analysis: [%Evidence{...}]
      }

  """
  @spec group_by_type([Evidence.t()]) :: %{atom() => [Evidence.t()]}
  @doc """
  Executes group by type.

iex> PrismaticCompliance.Mapping.EvidenceExtractor.group_by_type("id_1")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.group_by_type("id_2")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.group_by_type("id_3")
    result
  """
  def group_by_type(evidence) when is_list(evidence) do
    Enum.group_by(evidence, & &1.evidence_type)
  end

  @doc """
  Groups evidence by agent.

  ## Examples

      EvidenceExtractor.group_by_agent(evidence_list)
      %{
        "risk-commander" => [%Evidence{...}],
        "email-specialist" => [%Evidence{...}]
      }

  """
  @spec group_by_agent([Evidence.t()]) :: %{String.t() => [Evidence.t()]}
  @doc """
  Executes group by agent.

iex> PrismaticCompliance.Mapping.EvidenceExtractor.group_by_agent("id_1")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.group_by_agent("id_2")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.group_by_agent("id_3")
    result
  """
  def group_by_agent(evidence) when is_list(evidence) do
    Enum.group_by(evidence, & &1.agent_id)
  end

  @doc """
  Returns the highest confidence evidence for each type.

  ## Examples

      EvidenceExtractor.best_by_type(evidence_list)
      %{
        osint_data: %Evidence{confidence: 0.95, ...},
        analysis: %Evidence{confidence: 0.87, ...}
      }

  """
  @spec best_by_type([Evidence.t()]) :: %{atom() => Evidence.t()}
  @doc """
  Executes best by type.

iex> PrismaticCompliance.Mapping.EvidenceExtractor.best_by_type("id_1")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.best_by_type("id_2")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.best_by_type("id_3")
    result
  """
  def best_by_type(evidence) when is_list(evidence) do
    evidence
    |> group_by_type()
    |> Enum.map(fn {type, items} ->
      best = Enum.max_by(items, & &1.confidence)
      {type, best}
    end)
    |> Map.new()
  end

  @doc """
  Merges evidence from the same source into a combined evidence item.

  ## Examples

      EvidenceExtractor.merge_by_source(evidence_list)
      [%Evidence{data: %{combined: true}, ...}]

  """
  @spec merge_by_source([Evidence.t()]) :: [Evidence.t()]
  @doc """
  Executes merge by source.

iex> PrismaticCompliance.Mapping.EvidenceExtractor.merge_by_source("id_1")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.merge_by_source("id_2")
    result

iex> PrismaticCompliance.Mapping.EvidenceExtractor.merge_by_source("id_3")
    result
  """
  def merge_by_source(evidence) when is_list(evidence) do
    evidence
    |> Enum.group_by(& &1.source_id)
    |> Enum.map(fn {_source_id, items} ->
      merge_evidence_items(items)
    end)
  end

  # Private Functions

  defp valid_ir_result?(result) when is_map(result) do
    has_required_fields?(result) and has_valid_data?(result)
  end

  defp valid_ir_result?(_), do: false

  defp has_required_fields?(result) do
    # Check for either atom or string keys
    has_key?(result, :artifact_type) and has_key?(result, :data)
  end

  defp has_key?(map, key) do
    Map.has_key?(map, key) or Map.has_key?(map, to_string(key))
  end

  defp has_valid_data?(result) do
    data = get_field(result, :data)
    is_map(data)
  end

  defp maybe_filter_by_confidence(results, _threshold, true), do: results

  defp maybe_filter_by_confidence(results, threshold, false) do
    Enum.filter(results, fn result ->
      confidence = get_field(result, :confidence, 0.0)
      confidence >= threshold
    end)
  end

  defp maybe_filter_by_type(results, nil), do: results

  defp maybe_filter_by_type(results, types) when is_list(types) do
    Enum.filter(results, fn result ->
      type = get_field(result, :artifact_type)
      type in types
    end)
  end

  defp maybe_filter_by_agent(results, nil), do: results

  defp maybe_filter_by_agent(results, agent_ids) when is_list(agent_ids) do
    Enum.filter(results, fn result ->
      agent_id = get_field(result, :agent_id)
      agent_id in agent_ids
    end)
  end

  defp extract_evidence(ir_result) do
    Evidence.from_ir_result(ir_result)
  rescue
    e ->
      Logger.warning("Failed to extract evidence: #{inspect(e)}")
      nil
  end

  defp merge_evidence_items([single]), do: single

  defp merge_evidence_items(items) do
    # Take the first item as base and merge data from others
    [base | rest] = Enum.sort_by(items, & &1.confidence, :desc)

    merged_data =
      Enum.reduce(rest, base.data, fn item, acc ->
        Map.merge(acc, item.data)
      end)

    avg_confidence =
      items
      |> Enum.map(& &1.confidence)
      |> then(&(Enum.sum(&1) / length(&1)))

    %{base | data: merged_data, confidence: avg_confidence}
  end

  defp get_field(map, key, default \\ nil) when is_map(map) do
    Map.get(map, key) || Map.get(map, to_string(key)) || default
  end
end
