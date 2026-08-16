defmodule PrismaticOsintBusinessFinancial.SanctionsScreener do
  @moduledoc """
  Unified sanctions screening against OFAC, UN, and EU lists.

  Provides comprehensive sanctions checks for AML/KYC compliance.
  """

  alias PrismaticOsintSources.Adapters.Sanctions.UNSanctions
  alias PrismaticOsintSources.Adapters.Sanctions.{EUSanctions, OfacSdn}

  require Logger

  @doc """
  Screen entity against all sanctions lists.

  Returns aggregated results with highest confidence match.
  """
  @spec screen_entity(map()) :: {:ok, map()} | {:error, term()}
  def screen_entity(entity) do
    name = Map.get(entity, :name)
    country = Map.get(entity, :country)
    entity_type = determine_entity_type(entity)

    Logger.info("Screening: #{name}, country: #{inspect(country)}, type: #{entity_type}")

    results = %{
      ofac: screen_ofac(name, entity_type, entity),
      eu: screen_eu(name, entity_type, entity),
      un: screen_un(name, entity_type, entity)
    }

    aggregate_screening_results(results, entity)
  end

  @doc """
  Screen individual against sanctions lists.
  """
  @spec screen_individual(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def screen_individual(name, opts \\ []) do
    entity = %{
      name: name,
      nationality: Keyword.get(opts, :nationality),
      dob: Keyword.get(opts, :dob),
      passport: Keyword.get(opts, :passport)
    }

    screen_entity(entity)
  end

  @doc """
  Screen company against sanctions lists.
  """
  @spec screen_company(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def screen_company(name, opts \\ []) do
    entity = %{
      name: name,
      country: Keyword.get(opts, :country),
      address: Keyword.get(opts, :address),
      registration_id: Keyword.get(opts, :registration_id)
    }

    screen_entity(entity)
  end

  # ===== PRIVATE FUNCTIONS =====

  defp determine_entity_type(entity) do
    cond do
      Map.has_key?(entity, :dob) || Map.has_key?(entity, :passport) -> :individual
      Map.has_key?(entity, :registration_id) || Map.has_key?(entity, :lei) -> :entity
      true -> :entity
    end
  end

  defp screen_ofac(name, :individual, entity) do
    case OfacSdn.screen_individual(name,
           nationality: Map.get(entity, :nationality),
           dob: Map.get(entity, :dob),
           passport: Map.get(entity, :passport)
         ) do
      {:ok, result} -> result
      {:error, reason} -> screen_failed(reason)
    end
  end

  defp screen_ofac(name, :entity, entity) do
    case OfacSdn.screen_entity(name,
           country: Map.get(entity, :country),
           address: Map.get(entity, :address),
           registration_id: Map.get(entity, :registration_id)
         ) do
      {:ok, result} -> result
      {:error, reason} -> screen_failed(reason)
    end
  end

  # EU and UN go through screen_individual/2 and screen_entity/2, the same
  # graded path OFAC already used.
  #
  # They used to call search/2 and declare `match: true, confidence: :high` for
  # ANY candidate it returned — search/2 collects at the 0.70 floor and carries
  # no verdict, so the loosest near-name arrived at the aggregate as a
  # high-confidence hit. That is the "GMR GAS" false positive this whole change
  # exists to remove, and it reached the production verdict for two of the three
  # lists while the graded functions sat unused beside it.
  # entity_type comes from determine_entity_type/1, the same value screen_ofac
  # receives. Reading a :type key off the entity map instead would be a second
  # source of truth that callers do not populate, so every subject would screen
  # as a company and no individual sanctions record would ever be searched.
  defp screen_eu(name, :individual, entity) do
    EUSanctions.screen_individual(name,
      nationality: Map.get(entity, :nationality),
      dob: Map.get(entity, :dob)
    )
    |> unwrap_screening()
  end

  defp screen_eu(name, :entity, entity) do
    # address matters: EUSanctions.screen_entity/2 feeds it to maybe_boost_address/2,
    # a +0.10 corroboration that can lift a candidate out of the review band into
    # the auto-reportable one. screen_company/2 populates it, so dropping it here
    # would quietly weaken exactly the corroboration this grading relies on.
    EUSanctions.screen_entity(name,
      country: Map.get(entity, :country),
      address: Map.get(entity, :address)
    )
    |> unwrap_screening()
  end

  defp screen_un(name, :individual, entity) do
    UNSanctions.screen_individual(name,
      nationality: Map.get(entity, :nationality),
      dob: Map.get(entity, :dob)
    )
    |> unwrap_screening()
  end

  # UNSanctions.screen_entity/2 takes no :address, so the corroboration EU gets
  # is unavailable here until that adapter accepts one.
  defp screen_un(name, :entity, entity) do
    UNSanctions.screen_entity(name, country: Map.get(entity, :country))
    |> unwrap_screening()
  end

  defp unwrap_screening({:ok, screening}), do: screening
  defp unwrap_screening({:error, reason}), do: screen_failed(reason)

  # A failed screen is NOT a clean screen.
  #
  # Every error from an adapter used to become %{match: false, confidence: :none}
  # — indistinguishable from "we checked and this party is not sanctioned". That
  # conflation is what the adapters' own parse-failure handling exists to
  # prevent, and it silently undid it one layer up: an unreachable list, a moved
  # XML format or a timeout all reported the subject as clean.
  #
  # :screen_failed is carried through aggregation so a caller can tell "not
  # sanctioned" from "not screened".
  defp screen_failed(reason) do
    Logger.error("Sanctions screening failed: #{inspect(reason)}")
    %{match: false, confidence: :screen_failed, matches: [], error: reason}
  end

  @doc """
  Aggregate per-list screening results into a single verdict.

  `results` maps a list key (`:ofac`, `:eu`, `:un`) to that adapter's outcome.
  Public because it carries the property that matters — a list that did not
  answer must not be reported as a list that answered clean — and that property
  is only testable here: `screen_entity/1` reaches the network.

  The returned map distinguishes outcomes that used to collapse into one:

    * `match: true` — found on `screened_lists`
    * `match: false, needs_review: true` — a candidate scored in the review
      band (0.82..0.90) on at least one list; not auto-reportable, but not
      nothing either. See `review_matches`.
    * `match: false, needs_review: false, complete: true` — checked against
      every list, nothing found at any grade
    * `match: false, complete: false` — `failed_lists` did not answer; absence
      of a match is not evidence of absence

  ## Examples

      iex> alias PrismaticOsintBusinessFinancial.SanctionsScreener
      iex> results = %{
      ...>   ofac: %{match: false, confidence: :none, matches: []},
      ...>   eu: %{match: false, confidence: :screen_failed, matches: [], error: :timeout}
      ...> }
      iex> {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "ACME"})
      iex> {verdict.match, verdict.complete, verdict.failed_lists, verdict.screened_lists}
      {false, false, [:eu], [:ofac]}
  """
  @spec aggregate(%{atom() => map()}, map()) :: {:ok, map()}
  def aggregate(results, entity), do: aggregate_screening_results(results, entity)

  defp aggregate_screening_results(results, entity) do
    # Collect from `:matches` directly rather than gating on the adapter's
    # `:match` boolean. That boolean now means "auto-reportable" (NameMatch
    # grades a hit at >= 0.90); it used to mean "anything collected at >= 0.70".
    # Gating on it would drop an adapter's near-misses on the floor here - a
    # partial name against a fuller record ("Ivan Sidorov", ~0.75) would vanish
    # from the aggregate entirely, which is a silent miss and the worse failure
    # in screening. Every candidate an adapter surfaced stays visible; the
    # grading below decides what may be reported without a human.
    all_matches =
      results
      |> Enum.flat_map(fn {source, result} ->
        result
        |> Map.get(:matches, [])
        |> Enum.map(&Map.put(&1, :sanctions_source, source))
      end)

    # `match` keeps the adapters' meaning: auto-reportable. A candidate that no
    # adapter grades :match is carried in `matches` and flagged for review, not
    # asserted as a hit.
    has_match =
      Enum.any?(results, fn {_source, result} -> Map.get(result, :match) == true end)

    # review_required is the general signal (any ungraded candidate, from any
    # confidence band, not auto-reportable): the decision pipeline reads this
    # one. review_matches/needs_review is the same fact restricted to the
    # NameMatch :review band specifically, for callers that only care about
    # transliteration-band near-misses rather than every un-graded candidate.
    review_required =
      Enum.any?(results, fn {_source, result} ->
        Map.get(result, :review_required) == true
      end) or (all_matches != [] and not has_match)

    review_matches =
      results
      |> Enum.flat_map(fn {source, result} ->
        if Map.get(result, :confidence) == :review do
          result
          |> Map.get(:matches, [])
          |> Enum.map(&Map.put(&1, :sanctions_source, source))
        else
          []
        end
      end)

    needs_review = review_matches != []

    # Which lists actually answered. `screened_lists` used to be the hardcoded
    # [:ofac, :eu, :un] regardless of outcome, so a report of a subject screened
    # against nothing was indistinguishable from one screened against all three.
    {failed, succeeded} =
      Enum.split_with(results, fn {_source, result} ->
        Map.get(result, :confidence) == :screen_failed
      end)

    failed_sources = Enum.map(failed, fn {source, _} -> source end)

    confidence =
      if all_matches != [] do
        results
        |> Enum.map(fn {_source, result} -> confidence_to_value(Map.get(result, :confidence)) end)
        |> Enum.max()
        |> value_to_confidence()
      else
        :none
      end

    {:ok,
     %{
       entity: entity,
       match: has_match,
       # True when a candidate surfaced that nothing grades as auto-reportable.
       # `match: false, review_required: true` is a real outcome and must not be
       # read as "clean" - it means a person has to look.
       review_required: review_required,
       # Summed from each adapter's own count, not from length(all_matches):
       # build_screening_result/1 truncates :matches to the top 10 per list, so
       # recomputing here would under-report a list that legitimately collected
       # more, and `candidates` would contradict what the adapter found.
       candidates: Enum.sum(Enum.map(results, fn {_s, r} -> Map.get(r, :candidates, 0) end)),
       confidence: confidence,
       matches: all_matches,
       # Review-band near-misses (confidence: :review) that did not clear the
       # auto-report bar. `match: false` and `review_matches: []` together are
       # the only combination meaning "no candidates at all" - a caller that
       # only checks `match` must also check `needs_review` to see these.
       review_matches: review_matches,
       needs_review: needs_review,
       # Only the lists that answered.
       screened_lists: Enum.map(succeeded, fn {source, _} -> source end),
       # Non-empty means the screen is INCOMPLETE: `match: false` here says
       # "nothing found in the lists that answered", not "not sanctioned".
       failed_lists: failed_sources,
       complete: failed_sources == [],
       screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  defp confidence_to_value(:high), do: 0.9
  defp confidence_to_value(:medium), do: 0.7
  defp confidence_to_value(:low), do: 0.5
  defp confidence_to_value(:none), do: 0.0
  defp confidence_to_value(:screen_failed), do: 0.0
  defp confidence_to_value(_), do: 0.0

  defp value_to_confidence(value) when value >= 0.85, do: :high
  defp value_to_confidence(value) when value >= 0.65, do: :medium
  defp value_to_confidence(value) when value >= 0.45, do: :low
  defp value_to_confidence(_), do: :none
end
