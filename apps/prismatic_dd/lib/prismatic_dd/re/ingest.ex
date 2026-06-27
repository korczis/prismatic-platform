defmodule PrismaticDd.RE.Ingest do
  @moduledoc """
  Phase 3b data-loading layer for the residential RE due-diligence domain.

  Turns the static BP v3 reference values (`PrismaticDd.RE.Seeds`) and live
  Sreality observations (`PrismaticReSources.Sreality`) into persisted domain
  rows via the `PrismaticDd.RE` context facade and the underlying Ecto repo.

  Two entry points:

    * `load_zelenec_business_plan/0` — persists the Nový Zeleneč project anchor
      and its full BP v3 assumption set across the base/bear/bull scenarios.
    * `ingest_sreality_observations/1` — fetches and persists live Sreality
      market observations near the project, plus the Sreality source profile.

  ## Fail-closed (anti-hallucination)

  Observations whose `price_per_m2` is `nil` are skipped, never fabricated. On a
  connector `{:error, reason}` the whole ingest returns that error and inserts
  no partial garbage. This mirrors the connector's own fail-closed contract.

  ## The `:product` mapping note (Wave-1 critical)

  `Seeds.bp_v3_assumptions/0` rows carry a `:product` key (e.g. `:apartment`)
  and a synthetic `:parking_per_unit` product label that are **not**
  `BusinessPlanAssumption` schema fields. `assumption_attrs/2` drops `:product`
  before casting and maps the remaining keys onto the real schema fields
  (`category`/`label`/`value`/`unit`/`scenario`/`source_cell` plus the
  per-scenario `business_plan_version_id` FK supplied by the loader).
  """

  alias PrismaticDd.RE
  alias PrismaticDd.RE.Schemas.BusinessPlan
  alias PrismaticDd.RE.Schemas.BusinessPlanVersion
  alias PrismaticDd.RE.Schemas.ProjectLocation
  alias PrismaticDd.RE.Schemas.SourceProfile
  alias PrismaticDd.RE.Seeds
  alias PrismaticReSources.Sreality

  require Logger

  @scenarios [:base, :bear, :bull]

  @typedoc "Counts returned by `load_zelenec_business_plan/0`."
  @type bp_summary :: %{
          project_id: Ecto.UUID.t(),
          business_plan_id: Ecto.UUID.t(),
          location_id: Ecto.UUID.t(),
          versions: non_neg_integer(),
          assumptions: non_neg_integer()
        }

  @typedoc "Counts returned by `ingest_sreality_observations/1`."
  @type obs_summary :: %{
          fetched: non_neg_integer(),
          inserted: non_neg_integer(),
          skipped_no_price: non_neg_integer(),
          source_profile_id: Ecto.UUID.t(),
          segment: String.t(),
          radius_km: number()
        }

  # ──────────────────────────────────────────────────────────────────────────
  # Business plan loader
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  Builds and persists the Nový Zeleneč BP v3 reference dataset.

  Persists, in order: `Project` → `ProjectLocation` → `BusinessPlan` → three
  `BusinessPlanVersion` rows (base/bear/bull) → all `BusinessPlanAssumption`
  rows from `Seeds.bp_v3_assumptions/0`, each cast onto the matching version.

  Idempotency is **not** assumed — this creates fresh rows each call. Re-running
  is the caller's concern (the Zeleneč golden case truncates first).

  Returns `{:ok, t:bp_summary/0}` with the persisted ids and counts, or
  `{:error, Ecto.Changeset.t()}` on the first failed insert (fail-closed).
  """
  @spec load_zelenec_business_plan() :: {:ok, bp_summary()} | {:error, Ecto.Changeset.t()}
  def load_zelenec_business_plan do
    anchor = Seeds.project_zelenec()

    with {:ok, project} <- RE.create_project(%{name: anchor.name, status: :planning}),
         {:ok, location} <- create_location(project.id, anchor),
         {:ok, business_plan} <- create_business_plan(project.id),
         {:ok, versions_by_scenario} <- create_versions(business_plan.id),
         {:ok, assumption_count} <- create_assumptions(versions_by_scenario) do
      summary = %{
        project_id: project.id,
        business_plan_id: business_plan.id,
        location_id: location.id,
        versions: map_size(versions_by_scenario),
        assumptions: assumption_count
      }

      Logger.info(
        "RE.Ingest: loaded Nový Zeleneč BP — #{summary.versions} versions, #{summary.assumptions} assumptions"
      )

      {:ok, summary}
    end
  end

  @spec create_location(Ecto.UUID.t(), map()) ::
          {:ok, ProjectLocation.t()} | {:error, Ecto.Changeset.t()}
  defp create_location(project_id, anchor) do
    %ProjectLocation{}
    |> ProjectLocation.changeset(%{
      project_id: project_id,
      lat: anchor.lat,
      lon: anchor.lon,
      district: anchor.district
    })
    |> RE.repo().insert()
  end

  @spec create_business_plan(Ecto.UUID.t()) ::
          {:ok, BusinessPlan.t()} | {:error, Ecto.Changeset.t()}
  defp create_business_plan(project_id) do
    %BusinessPlan{}
    |> BusinessPlan.changeset(%{
      project_id: project_id,
      source_doc_ref: "BP_04-2026 v1 Novy Zelenec.xlsx"
    })
    |> RE.repo().insert()
  end

  # Persists one BusinessPlanVersion per scenario, returning a
  # %{scenario => version_id} map. Short-circuits on the first error.
  @spec create_versions(Ecto.UUID.t()) ::
          {:ok, %{atom() => Ecto.UUID.t()}} | {:error, Ecto.Changeset.t()}
  defp create_versions(business_plan_id) do
    ingested_at = DateTime.utc_now() |> DateTime.truncate(:second)

    Enum.reduce_while(@scenarios, {:ok, %{}}, fn scenario, {:ok, acc} ->
      attrs = %{
        business_plan_id: business_plan_id,
        scenario: scenario,
        version: "v3",
        ingested_at: ingested_at
      }

      %BusinessPlanVersion{}
      |> BusinessPlanVersion.changeset(attrs)
      |> RE.repo().insert()
      |> case do
        {:ok, version} -> {:cont, {:ok, Map.put(acc, scenario, version.id)}}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
  end

  # Casts every seed row onto its scenario's version and persists it. Returns
  # the inserted count, or the first error changeset.
  @spec create_assumptions(%{atom() => Ecto.UUID.t()}) ::
          {:ok, non_neg_integer()} | {:error, Ecto.Changeset.t()}
  defp create_assumptions(versions_by_scenario) do
    Seeds.bp_v3_assumptions()
    |> Enum.reduce_while({:ok, 0}, fn seed_row, {:ok, count} ->
      version_id = Map.fetch!(versions_by_scenario, seed_row.scenario)
      attrs = assumption_attrs(seed_row, version_id)

      case RE.create_assumption(attrs) do
        {:ok, _assumption} -> {:cont, {:ok, count + 1}}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
  end

  @doc """
  Pure mapping: one `Seeds.bp_v3_assumptions/0` row + a version id → a
  `BusinessPlanAssumption`-ready attrs map.

  Drops the synthetic `:product` key (and any `:business_plan_version_id`
  already present) and keeps only real schema fields. Exposed (not private) so
  the mapping is unit-testable without a database — see `ingest_test.exs`.

  The seed already supplies the correct `:unit` per row (`"CZK/m2"` for area
  pricing, `"CZK/unit"` for the parking-per-unit product, `"fraction_pa"` for
  growth), so this function is a faithful field projection, not a re-derivation.
  """
  @spec assumption_attrs(map(), Ecto.UUID.t()) :: map()
  def assumption_attrs(seed_row, business_plan_version_id) when is_map(seed_row) do
    seed_row
    |> Map.take([:category, :label, :value, :unit, :scenario, :source_cell])
    |> Map.put(:business_plan_version_id, business_plan_version_id)
  end

  # ──────────────────────────────────────────────────────────────────────────
  # Sreality observation ingest
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  Fetches live Sreality observations near Nový Zeleneč and persists them.

  Calls `PrismaticReSources.Sreality.observations/1` with the given `opts`
  (`:radius_km`, `:segment`, …), maps each into a `MarketObservation` changeset
  (`price_kind: :asking` already set by the connector), and persists via the RE
  context. Also upserts the Sreality `SourceProfile` row (keyed by
  `source_id: "sreality"`).

  ## Fail-closed

    * Observations with `nil` `price_per_m2` are **skipped** and counted in
      `:skipped_no_price` — never fabricated.
    * On connector `{:error, reason}` the whole call returns `{:error, reason}`
      and persists no observations (the source profile is also not touched).
    * **Total parse failure (C3):** when `fetched > 0` but `inserted == 0` and
      every fetched listing was skipped for a missing price, this is the
      signature of an upstream schema change (the price field moved/renamed) —
      *not* a genuinely price-hidden market. Returning a quiet
      `{:ok, %{inserted: 0}}` would be indistinguishable from a healthy empty
      result and would read downstream as "no competition". We instead return
      `{:error, :all_observations_unpriced}` after a loud `Logger.warning`, so
      the failure is surfaced rather than hidden.

  Returns `{:ok, t:obs_summary/0}` with counts, or `{:error, reason}`.
  """
  @spec ingest_sreality_observations(keyword()) :: {:ok, obs_summary()} | {:error, term()}
  def ingest_sreality_observations(opts \\ []) do
    segment = Keyword.get(opts, :segment, "byty")
    radius_km = Keyword.get(opts, :radius_km, 10)

    with {:ok, observations} <- Sreality.observations(opts),
         {:ok, profile} <- upsert_source_profile() do
      {inserted, skipped} = persist_observations(observations)
      fetched = length(observations)

      summary = %{
        fetched: fetched,
        inserted: inserted,
        skipped_no_price: skipped,
        source_profile_id: profile.id,
        segment: segment,
        radius_km: radius_km
      }

      Logger.info(
        "RE.Ingest: Sreality #{segment} r=#{radius_km}km — #{summary.fetched} fetched, #{summary.inserted} inserted, #{summary.skipped_no_price} skipped (no price)"
      )

      if all_unpriced?(fetched, inserted, skipped) do
        Logger.warning(
          "RE.Ingest: Sreality #{segment} r=#{radius_km}km — ALL #{fetched} fetched listings were unpriced (inserted=0). This is the signature of an upstream schema change, NOT a genuinely price-hidden market. Surfacing as {:error, :all_observations_unpriced} (fail-closed)."
        )

        {:error, :all_observations_unpriced}
      else
        {:ok, summary}
      end
    end
  end

  @doc """
  C3 loud-error predicate. True only when something was fetched, nothing was
  inserted, and every single fetched listing was skipped — the signature of a
  suspected upstream schema change, **not** a genuinely price-hidden market.

  A genuinely empty fetch (`fetched == 0`) is an honest empty result, never an
  error. Exposed (not private) so the surfacing decision is unit-testable
  without a database — see `ingest_test.exs`.
  """
  @spec all_unpriced?(non_neg_integer(), non_neg_integer(), non_neg_integer()) :: boolean()
  def all_unpriced?(fetched, inserted, skipped) do
    fetched > 0 and inserted == 0 and skipped == fetched
  end

  # Returns {inserted_count, skipped_no_price_count}. Rows with nil price are
  # skipped before any insert. An insert failure is logged and counted as a
  # skip rather than aborting the batch — but a nil price is never inserted.
  @spec persist_observations([Sreality.market_observation()]) ::
          {non_neg_integer(), non_neg_integer()}
  defp persist_observations(observations) do
    Enum.reduce(observations, {0, 0}, fn obs, {inserted, skipped} ->
      if is_nil(obs.price_per_m2) do
        {inserted, skipped + 1}
      else
        case RE.create_market_observation(observation_attrs(obs)) do
          {:ok, _row} ->
            {inserted + 1, skipped}

          {:error, changeset} ->
            Logger.warning(
              "RE.Ingest: skipped Sreality observation (#{obs.raw["hash_id"]}): #{inspect(changeset.errors)}"
            )

            {inserted, skipped + 1}
        end
      end
    end)
  end

  @doc """
  Pure mapping: a Sreality `market_observation` map → `MarketObservation` attrs.

  Exposed for unit testing. Assumes a non-nil `:price_per_m2` (the caller
  filters nil prices first, per the fail-closed contract).
  """
  @spec observation_attrs(Sreality.market_observation()) :: map()
  def observation_attrs(%{} = obs) do
    %{
      source_id: obs.source_id,
      price_kind: obs.price_kind,
      price_per_m2: obs.price_per_m2,
      segment: obs.segment,
      lat: obs.lat,
      lon: obs.lon,
      observed_at: obs.observed_at,
      confidence: source_reliability()
    }
  end

  # Upserts the Sreality source profile keyed by source_id. Uses an explicit
  # get-or-update so we don't depend on a DB-level on_conflict clause.
  @spec upsert_source_profile() :: {:ok, SourceProfile.t()} | {:error, Ecto.Changeset.t()}
  defp upsert_source_profile do
    attrs = source_profile_attrs()

    case RE.repo().get_by(SourceProfile, source_id: "sreality") do
      nil ->
        %SourceProfile{}
        |> SourceProfile.changeset(attrs)
        |> RE.repo().insert()

      %SourceProfile{} = existing ->
        existing
        |> SourceProfile.changeset(attrs)
        |> RE.repo().update()
    end
  end

  @doc """
  Pure mapping: `PrismaticReSources.Sreality.source_profile/0` → `SourceProfile`
  attrs (adds `source_id: "sreality"`). Exposed for unit testing.
  """
  @spec source_profile_attrs() :: map()
  def source_profile_attrs do
    Sreality.source_profile()
    |> Map.put(:source_id, "sreality")
  end

  @spec source_reliability() :: float()
  defp source_reliability, do: Map.fetch!(Sreality.source_profile(), :reliability)
end
