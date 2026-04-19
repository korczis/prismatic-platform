defmodule PrismaticDd.DDLevel.Gate do
  @moduledoc """
  Filters OSINT findings against a DD level's criteria.

  A "claim" is the tuple `{category, entity_id}` — multiple findings
  about the same category for the same entity (from different sources)
  corroborate each other. The gate groups findings into claims and
  then accepts only those claims that satisfy the level's criteria.

  For L5+ (`flag_contradictions: true`), claims where sources disagree
  on `risk_level` are surfaced separately in the `:contradictions` list
  rather than being silently averaged into the passing set.

  Source independence is keyed by `source_type`. Two findings from
  `:registry` count as one source; a `:registry` finding plus a
  `:court` finding count as two.
  """

  alias PrismaticDd.DDLevel
  alias PrismaticOsintCore.Schemas.Finding

  @type claim_key :: {category :: atom(), entity_id :: String.t() | nil}

  @type claim :: %{
          key: claim_key(),
          findings: [Finding.t()],
          source_types: [atom()],
          max_confidence: float(),
          min_confidence: float(),
          risk_levels: [atom()],
          worst_risk: atom()
        }

  @type result :: %{
          level: DDLevel.level(),
          passing: [claim()],
          failing: [claim()],
          contradictions: [claim()]
        }

  @doc """
  Filter findings against a DD level's criteria.

  `opts`:
    - `:entity_id` (String.t(), optional) — tag all findings with this
      entity; if omitted, findings are grouped by category only.

  ## Examples

      iex> findings = []
      iex> PrismaticDd.DDLevel.Gate.filter(5, findings).passing
      []
  """
  @spec filter(DDLevel.level(), [Finding.t()], keyword()) :: result()
  def filter(level, findings, opts \\ []) when is_list(findings) do
    criteria = DDLevel.criteria(level) || raise ArgumentError, "invalid DD level: #{inspect(level)}"
    entity_id = Keyword.get(opts, :entity_id)

    claims =
      findings
      |> Enum.group_by(fn f -> {f.category, entity_id} end)
      |> Enum.map(fn {key, fs} -> build_claim(key, fs) end)

    contradictions =
      if criteria.flag_contradictions do
        Enum.filter(claims, &contradictory?/1)
      else
        []
      end

    contradiction_keys = MapSet.new(contradictions, & &1.key)

    {passing, failing} =
      claims
      |> Enum.reject(&MapSet.member?(contradiction_keys, &1.key))
      |> Enum.split_with(&passes?(&1, criteria))

    %{
      level: level,
      passing: passing,
      failing: failing,
      contradictions: contradictions
    }
  end

  @doc """
  Apply the gate to a `PrismaticDd.Investigation` result map
  (entity_id => investigation_result).

  Returns a per-entity map of gate results plus an aggregate.

  ## Examples

      iex> results = %{}
      iex> out = PrismaticDd.DDLevel.Gate.filter_investigation(5, results)
      iex> out.level
      5
  """
  @spec filter_investigation(DDLevel.level(), map()) :: map()
  def filter_investigation(level, results) when is_map(results) do
    per_entity =
      results
      |> Map.new(fn {entity_id, r} ->
        findings = Map.get(r, :findings, [])
        {entity_id, filter(level, findings, entity_id: entity_id)}
      end)

    aggregate = %{
      passing_count: per_entity |> Enum.map(fn {_, g} -> length(g.passing) end) |> Enum.sum(),
      failing_count: per_entity |> Enum.map(fn {_, g} -> length(g.failing) end) |> Enum.sum(),
      contradiction_count: per_entity |> Enum.map(fn {_, g} -> length(g.contradictions) end) |> Enum.sum()
    }

    %{level: level, per_entity: per_entity, aggregate: aggregate}
  end

  # ── Private ────────────────────────────────────────────────────────────────

  @risk_order [:low, :medium, :high, :critical]

  @spec build_claim(claim_key(), [Finding.t()]) :: claim()
  defp build_claim(key, findings) do
    source_types = findings |> Enum.map(& &1.source_type) |> Enum.reject(&is_nil/1) |> Enum.uniq()
    confidences = Enum.map(findings, & &1.confidence)
    risk_levels = findings |> Enum.map(& &1.risk_level) |> Enum.uniq()

    %{
      key: key,
      findings: findings,
      source_types: source_types,
      max_confidence: Enum.max(confidences, fn -> 0.0 end),
      min_confidence: Enum.min(confidences, fn -> 0.0 end),
      risk_levels: risk_levels,
      worst_risk: worst_risk(risk_levels)
    }
  end

  @spec passes?(claim(), DDLevel.criteria()) :: boolean()
  defp passes?(claim, criteria) do
    length(claim.source_types) >= criteria.min_sources and
      claim.max_confidence >= criteria.min_confidence
  end

  @spec contradictory?(claim()) :: boolean()
  defp contradictory?(%{risk_levels: [_, _ | _] = levels}) do
    not single_risk_family?(levels)
  end

  defp contradictory?(_), do: false

  # :low and :medium together are not a "contradiction" — same family.
  # :low/:medium vs :high/:critical IS a contradiction.
  @spec single_risk_family?([atom()]) :: boolean()
  defp single_risk_family?(levels) do
    low_family = Enum.any?(levels, &(&1 in [:low, :medium]))
    high_family = Enum.any?(levels, &(&1 in [:high, :critical]))
    not (low_family and high_family)
  end

  @spec worst_risk([atom()]) :: atom()
  defp worst_risk([]), do: :unknown

  defp worst_risk(levels) do
    Enum.max_by(levels, fn l -> Enum.find_index(@risk_order, &(&1 == l)) || -1 end, fn -> :unknown end)
  end
end
