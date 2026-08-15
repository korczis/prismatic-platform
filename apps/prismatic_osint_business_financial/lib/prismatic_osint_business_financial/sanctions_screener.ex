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
      eu: screen_eu(name, entity),
      un: screen_un(name, entity)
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

  defp screen_eu(name, _entity) do
    case EUSanctions.search(name, limit: 10) do
      {:ok, results} when results != [] ->
        %{
          match: true,
          confidence: :high,
          matches: results,
          source: "EU Consolidated Sanctions"
        }

      {:ok, []} ->
        %{match: false, confidence: :none, matches: []}

      {:error, reason} ->
        screen_failed(reason)
    end
  end

  defp screen_un(name, _entity) do
    case UNSanctions.search(name, limit: 10) do
      {:ok, results} when results != [] ->
        %{
          match: true,
          confidence: :high,
          matches: results,
          source: "UN Consolidated Sanctions"
        }

      {:ok, []} ->
        %{match: false, confidence: :none, matches: []}

      {:error, reason} ->
        screen_failed(reason)
    end
  end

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
    # OFAC/UN now report a review-band near-miss as `match: false,
    # confidence: :review` rather than folding it into `match: true` -
    # grading it separately is the whole point (see NameMatch.classify/1).
    # Filtering this aggregate on `match` alone silently drops those exact
    # candidates from `all_matches`, undoing that fix one layer up: a
    # near-miss that reaches this function correctly graded never reaches
    # the caller at all. review_matches carries them through instead.
    {all_matches, review_matches} =
      results
      |> Enum.reduce({[], []}, fn {source, result}, {matches_acc, review_acc} ->
        tagged =
          Map.get(result, :matches, [])
          |> Enum.map(&Map.put(&1, :sanctions_source, source))

        cond do
          Map.get(result, :match) -> {matches_acc ++ tagged, review_acc}
          Map.get(result, :confidence) == :review -> {matches_acc, review_acc ++ tagged}
          true -> {matches_acc, review_acc}
        end
      end)

    has_match = all_matches != []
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
      if has_match do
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
