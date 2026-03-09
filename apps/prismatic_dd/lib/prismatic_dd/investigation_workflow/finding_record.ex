defmodule PrismaticDd.InvestigationWorkflow.FindingRecord do
  @moduledoc """
  Structured finding record from an OSINT investigation source.

  Captures the result of querying a single source with metadata about
  the query, result status, and extracted data points.

  Designed from lessons learned in the REDACTED investigation (2026-03):
  - Each source produces a finding record with structured data
  - Records can be CLEAN (no results), HIT (results found), or BLOCKED (CAPTCHA/auth)
  - Entity references extracted from findings enable network expansion
  - Risk indicators are explicitly tagged for aggregation
  """

  @type t :: %__MODULE__{
          source_id: String.t(),
          source_name: String.t(),
          category: String.t(),
          query: String.t(),
          query_params: map(),
          status: :clean | :hit | :blocked | :error | :pending,
          result_count: non_neg_integer(),
          results: [map()],
          entities_found: [map()],
          risk_indicators: [map()],
          risk_level: :clean | :low | :medium | :high | :critical | :unknown,
          notes: String.t() | nil,
          queried_at: DateTime.t(),
          duration_ms: non_neg_integer()
        }

  defstruct [
    :source_id,
    :source_name,
    :category,
    :query,
    :query_params,
    :status,
    :result_count,
    :results,
    :entities_found,
    :risk_indicators,
    :risk_level,
    :notes,
    :queried_at,
    :duration_ms
  ]

  @doc """
  Creates a CLEAN finding (no results found).
  """
  @spec clean(String.t(), String.t(), String.t(), String.t()) :: t()
  def clean(source_id, source_name, category, query) do
    %__MODULE__{
      source_id: source_id,
      source_name: source_name,
      category: category,
      query: query,
      query_params: %{},
      status: :clean,
      result_count: 0,
      results: [],
      entities_found: [],
      risk_indicators: [],
      risk_level: :clean,
      notes: nil,
      queried_at: DateTime.utc_now(),
      duration_ms: 0
    }
  end

  @doc """
  Creates a HIT finding (results found).
  """
  @spec hit(String.t(), String.t(), String.t(), String.t(), [map()]) :: t()
  def hit(source_id, source_name, category, query, results) do
    %__MODULE__{
      source_id: source_id,
      source_name: source_name,
      category: category,
      query: query,
      query_params: %{},
      status: :hit,
      result_count: length(results),
      results: results,
      entities_found: [],
      risk_indicators: [],
      risk_level: :low,
      notes: nil,
      queried_at: DateTime.utc_now(),
      duration_ms: 0
    }
  end

  @doc """
  Creates a BLOCKED finding (CAPTCHA, authentication required, etc.).
  """
  @spec blocked(String.t(), String.t(), String.t(), String.t(), String.t()) :: t()
  def blocked(source_id, source_name, category, query, reason) do
    %__MODULE__{
      source_id: source_id,
      source_name: source_name,
      category: category,
      query: query,
      query_params: %{},
      status: :blocked,
      result_count: 0,
      results: [],
      entities_found: [],
      risk_indicators: [],
      risk_level: :unknown,
      notes: "Blocked: #{reason}",
      queried_at: DateTime.utc_now(),
      duration_ms: 0
    }
  end

  @doc """
  Creates an ERROR finding (query failed).
  """
  @spec error(String.t(), String.t(), String.t(), String.t(), term()) :: t()
  def error(source_id, source_name, category, query, reason) do
    %__MODULE__{
      source_id: source_id,
      source_name: source_name,
      category: category,
      query: query,
      query_params: %{},
      status: :error,
      result_count: 0,
      results: [],
      entities_found: [],
      risk_indicators: [],
      risk_level: :unknown,
      notes: "Error: #{inspect(reason)}",
      queried_at: DateTime.utc_now(),
      duration_ms: 0
    }
  end

  @doc """
  Converts a finding record to a map for JSON serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = finding) do
    %{
      source_id: finding.source_id,
      source_name: finding.source_name,
      category: finding.category,
      query: finding.query,
      query_params: finding.query_params,
      status: Atom.to_string(finding.status),
      result_count: finding.result_count,
      results: finding.results,
      entities_found: finding.entities_found,
      risk_indicators: finding.risk_indicators,
      risk_level: Atom.to_string(finding.risk_level),
      notes: finding.notes,
      queried_at: DateTime.to_iso8601(finding.queried_at),
      duration_ms: finding.duration_ms
    }
  end

  @doc """
  Calculates aggregate risk level from a list of findings.
  """
  @spec aggregate_risk([t()]) :: atom()
  def aggregate_risk([]), do: :unknown

  def aggregate_risk(findings) do
    risk_order = %{clean: 0, low: 1, medium: 2, high: 3, critical: 4, unknown: -1}

    findings
    |> Enum.map(& &1.risk_level)
    |> Enum.reject(&(&1 == :unknown))
    |> Enum.max_by(&Map.get(risk_order, &1, -1), fn -> :unknown end)
  end
end
