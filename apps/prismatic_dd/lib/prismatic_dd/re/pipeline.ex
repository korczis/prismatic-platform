defmodule PrismaticDd.RE.Pipeline do
  @moduledoc """
  Phase 12 — Integration Core: the single end-to-end RE due-diligence pipeline.

  Every upstream engine (`Competition` Ph5, `Price` Ph6, `Absorption` Ph7,
  `Audit` Ph8, `Board` Ph9, `Report` Ph11) is independently pure and tested. This
  module **wires them into one chain** that turns a project's coordinates, BP
  assumptions, market observations, and base velocity into a single canonical
  board pack — markdown + structured — whose numbers are **consistent across
  every section** because they are computed once and threaded through.

  ## The consistency invariant (the whole point of this module)

  The achievable band, asking consensus, sample size, and pricing defensibility
  are **computed exactly once** and reused everywhere:

    * `Competition.analyze_zones/2` runs once over the segment-scoped listings.
    * `Price.price_intelligence/2` runs once → the headline `PriceProfile`.
    * `Price.zone_achievable/2` runs once → the geo-refined achievable band.
    * `Audit.audit_assumption/4` is called **with the project coords**, so the
      band it scores against is the *same* `zone_achievable/2` result (Task B
      wiring) — not a second, independently-recomputed band.
    * `Report.board_pack/1` is handed that one zone result and that one profile.

  The number in the price section == the number the audit used == the number
  printed in the executive verdict. No section recomputes from a different
  fixture. The pipeline test extracts the band from all three places and asserts
  byte-equality.

  ## Pure vs. I/O

    * `run/1` — **pure** orchestration over passed-in data. No DB, no network, no
      clock, no randomness. Identical inputs ⇒ byte-identical markdown. This is
      the engine; it is what the test exercises.
    * `run_live/1` — the **only** function here that does I/O. It fetches asking
      observations from `PrismaticReSources.Sreality.observations/1`, builds the
      `run/1` inputs, and delegates. **Fail-closed**: a connector `{:error, _}`
      aborts with `{:error, reason}` — the pipeline never fabricates listings.

  ## Fail-closed throughout

  Empty observations ⇒ the pricing assumption resolves `:unsupported` (no band,
  no fabricated price) and the pack still renders without crashing. A BP with no
  velocity/absorption assumption ⇒ absorption is computed off an explicit base
  velocity argument, never invented.
  """

  alias PrismaticDd.RE.Absorption
  alias PrismaticDd.RE.Audit
  alias PrismaticDd.RE.Board
  alias PrismaticDd.RE.Competition
  alias PrismaticDd.RE.Price
  alias PrismaticDd.RE.Report
  alias PrismaticDd.RE.Seeds
  alias PrismaticReSources.Sreality

  require Logger

  # Headline price dimension: the geo-refined project zone is the comparable the
  # board reasons against, so it is the dimension whose corridor the report shows.
  @headline_dimension :project_zone

  @typedoc """
  Inputs to the pure `run/1`.

    * `:project` — meta map (`:name`, `:scenario`, `:segment`, `:total_units`,
      `:active_inventory`) plus `:coords` `{lat, lon}` (defaults to the Zeleneč
      anchor).
    * `:assumptions` — list of BP assumption maps/structs (`:category`, `:value`,
      `:unit`, `:label`/`:segment`, `:scenario`). The pricing ones are audited.
    * `:observations` — list of market-observation maps (`:price_kind`,
      `:price_per_m2`, `:lat`, `:lon`, `:segment`, `:source_id`, `:confidence`).
    * `:base_velocity` — base monthly sales rate (units/month) for absorption.
    * `:source_profiles` — optional list of source-profile maps for reliability
      lookup (defaults to the Sreality profile).
  """
  @type inputs :: %{
          optional(:project) => map(),
          required(:assumptions) => [map()],
          required(:observations) => [map()],
          required(:base_velocity) => number(),
          optional(:source_profiles) => [map()]
        }

  @typedoc "The pipeline result: the report pack plus every intermediate engine output."
  @type result :: %{
          markdown: String.t(),
          structured: map(),
          intermediates: map()
        }

  # ===========================================================================
  # Pure orchestration
  # ===========================================================================

  @doc """
  Run the full RE pipeline over passed-in data. Pure and deterministic.

  Chains: `Competition.analyze_zones` → `Price.price_intelligence` +
  `Price.zone_achievable` → `Audit.audit_assumption` (geo-refined band, Task B)
  per pricing assumption → `Absorption.absorb` (six scenarios) →
  `Board.build_matrix` → `Report.board_pack`.

  Returns `%{markdown, structured, intermediates}` where `:intermediates` carries
  the `:zones`, `:price_profile`, `:zone_achievable`, `:defensibility`,
  `:audited` (the assumption×result list), `:board_matrix`, `:board_summary`, and
  `:absorption` so a caller (Phase 10 LiveView / tests) can inspect any stage
  without re-running it. No DB, no network, no clock.
  """
  @spec run(inputs()) :: result()
  def run(%{} = inputs) do
    project = Map.get(inputs, :project, %{})
    coords = project_coords(project)
    segment = Map.get(project, :segment) || pricing_segment(inputs)
    observations = Map.get(inputs, :observations, [])
    assumptions = Map.get(inputs, :assumptions, [])
    source_profiles = Map.get(inputs, :source_profiles) || [default_source_profile()]
    base_velocity = Map.get(inputs, :base_velocity)

    # --- Competition (once) -------------------------------------------------
    listings = Enum.map(observations, &observation_to_listing/1)
    zones = Competition.analyze_zones(coords, listings)

    # --- Price intelligence + geo-refined achievable band (each once) -------
    price_profiles =
      Price.price_intelligence(observations,
        project_coords: coords,
        segment: segment,
        source_profiles: source_profiles
      )

    headline_profile = Map.get(price_profiles, @headline_dimension)
    zone_achievable = Price.zone_achievable(coords, observations)

    # --- Audit EVERY assumption (F6 — no board-ready by omission) ------------
    # The board matrix must see every high-approval-impact category, not just
    # pricing. A non-pricing assumption (absorption/financing/timing) takes the
    # principled fail-closed default path inside audit_assumption/4 (no wired
    # market evidence ⇒ :unsupported), so a whole category that was never audited
    # surfaces as :unsupported in the matrix and downgrades the verdict, rather
    # than being silently dropped and letting summary/1 read :board_ready.
    #
    # Passing :project_coords routes the pricing audit through Task B's
    # zone_achievable path, so the band the audit scores against IS the
    # zone_achievable result computed above (same pure fn, same data). Non-pricing
    # categories ignore the coords and hit default_non_pricing/2.
    audited =
      Enum.map(assumptions, fn assumption ->
        result =
          Audit.audit_assumption(assumption, observations, source_profiles,
            project_coords: coords
          )

        %{assumption: assumption, result: result}
      end)

    # The headline (executive verdict) is still the pricing-driven result: filter
    # to pricing audits for the headline pick so the exec band/value remain the
    # pricing comparable, while the board matrix below covers all categories.
    pricing_audited = Enum.filter(audited, &(fetch(&1.assumption, :category) == :pricing))
    headline = headline_audited(pricing_audited)

    # --- Pricing defensibility (once, off the headline asking corridor) -----
    defensibility = headline_defensibility(headline, headline_profile)

    # --- Absorption (six scenarios off the base velocity) -------------------
    absorption = absorption_profile(base_velocity, project)

    # --- Board challenge matrix ---------------------------------------------
    board_matrix = Board.build_matrix(audited)
    board_summary = Board.summary(board_matrix)
    board_challenges = board_challenge_rows(board_matrix)

    # --- Report (handed the ONE zone result + ONE profile + ONE defensibility)
    report_inputs = %{
      project: report_project_meta(project),
      audit_results: Enum.map(audited, &audit_result_tuple/1),
      price_intel: %{
        value: headline_value(headline),
        defensibility: defensibility,
        profile: headline_profile,
        zone_achievable: zone_achievable
      },
      competition_zones: zones,
      absorption_scenarios: absorption,
      board_challenges: board_challenges,
      source_profiles: source_profiles
    }

    pack = Report.board_pack(report_inputs)

    %{
      markdown: pack.markdown,
      structured: pack.structured,
      intermediates: %{
        coords: coords,
        segment: segment,
        zones: zones,
        price_profile: headline_profile,
        price_profiles: price_profiles,
        zone_achievable: zone_achievable,
        defensibility: defensibility,
        audited: audited,
        headline: headline,
        absorption: absorption,
        board_matrix: board_matrix,
        board_summary: board_summary
      }
    }
  end

  # ===========================================================================
  # Live I/O shell (the only function allowed network access)
  # ===========================================================================

  @doc """
  Fetch live observations and run the pipeline. The only I/O entry point.

  Fetches asking apartment listings via `PrismaticReSources.Sreality.observations/1`
  (segment `"byty"`, around the project coords), builds the `run/1` inputs from
  the BP v3 assumptions + a base velocity, and delegates to the pure `run/1`.

  **Fail-closed:** a connector `{:error, reason}` returns `{:error, reason}` and
  runs nothing — the pipeline never fabricates listings. On success returns the
  `t:result/0` map.

  ## Options

    * `:radius_km` — Sreality fetch radius (default 15.0).
    * `:max_pages` — pages to fetch (passed to the connector).
    * `:base_velocity` — base monthly sales rate (default 8.0 units/month).
    * `:assumptions` — override BP assumptions (default: BP v3 Base pricing).
    * `:coords` — project coords (default Zeleneč anchor).
  """
  @spec run_live(keyword()) :: result() | {:error, term()}
  def run_live(opts \\ []) do
    coords = Keyword.get(opts, :coords, anchor())
    {lat, lon} = coords
    radius_km = Keyword.get(opts, :radius_km, 15.0)
    base_velocity = Keyword.get(opts, :base_velocity, 8.0)

    fetch_opts =
      [segment: "byty", lat: lat, lon: lon, radius_km: radius_km]
      |> maybe_put(:max_pages, Keyword.get(opts, :max_pages))

    case Sreality.observations(fetch_opts) do
      {:ok, observations} ->
        inputs = %{
          project: %{
            name: project_name(),
            scenario: "Base",
            segment: "apartment",
            coords: coords,
            total_units: Keyword.get(opts, :total_units, 240),
            active_inventory: Keyword.get(opts, :active_inventory, 240)
          },
          assumptions: Keyword.get(opts, :assumptions, default_pricing_assumptions()),
          observations: Enum.map(observations, &normalize_live_observation/1),
          base_velocity: base_velocity,
          source_profiles: [default_source_profile()]
        }

        run(inputs)

      {:error, reason} = error ->
        Logger.warning("[Pipeline] run_live fetch failed: #{inspect(reason)} — fail-closed")
        error
    end
  end

  # ===========================================================================
  # Intermediate-stage helpers (pure)
  # ===========================================================================

  # The headline assumption = highest approval-impact audited result, ties broken
  # by list order (deterministic). nil when no pricing assumptions were audited.
  defp headline_audited([]), do: nil

  defp headline_audited(audited) do
    audited
    |> Enum.with_index()
    |> Enum.max_by(fn {%{result: r}, idx} -> {r.approval_impact_score, -idx} end)
    |> elem(0)
  end

  defp headline_value(nil), do: nil
  defp headline_value(%{result: %{evidence_summary: %{value: v}}}) when is_number(v), do: v
  defp headline_value(%{assumption: a}), do: to_float(fetch(a, :value))

  # Pricing defensibility off the headline asking corridor — computed once here
  # and threaded into the report's price_intel so the score the board reads is the
  # one this pipeline computed, never a re-derivation. nil when no asking corridor.
  defp headline_defensibility(nil, _profile), do: nil

  defp headline_defensibility(%{assumption: assumption}, profile) do
    value = to_float(fetch(assumption, :value))
    asking = asking_intel(profile)

    if is_number(value) and is_map(asking) do
      Price.pricing_defensibility_score(value, asking)
    else
      nil
    end
  end

  defp asking_intel(nil), do: nil

  defp asking_intel(profile) do
    profile
    |> fetch(:by_kind)
    |> case do
      %{} = by_kind -> Map.get(by_kind, :asking)
      _ -> nil
    end
  end

  # Absorption off the base velocity. total_units / active_inventory come from the
  # project meta when present so sell-out is real; otherwise months-of-inventory
  # mirrors sell-out (absorb/2's documented behaviour). Always six scenarios.
  defp absorption_profile(base_velocity, project) do
    inputs =
      %{base_monthly_sales_rate: base_velocity}
      |> put_present(:total_units, meta(project, :total_units))
      |> put_present(:active_inventory, meta(project, :active_inventory))

    case Absorption.absorb(inputs) do
      {:ok, profile} -> profile
      {:error, _reason} -> %{}
    end
  end

  # Map Board.Challenge structs into the report's board_challenges row shape.
  defp board_challenge_rows(board_matrix) do
    board_matrix
    |> Enum.flat_map(fn row -> row.challenges end)
    |> Enum.map(fn ch ->
      %{
        persona: ch.persona,
        blocker: ch.approval_blocker,
        severity: ch.severity,
        response: ch.objection
      }
    end)
  end

  defp audit_result_tuple(%{assumption: assumption, result: result}) do
    label = to_string(fetch(assumption, :label) || fetch(assumption, :category) || "assumption")
    scenario = fetch(assumption, :scenario) || :base
    {label, scenario, result}
  end

  # ===========================================================================
  # Input shaping helpers
  # ===========================================================================

  defp project_coords(project) do
    case meta(project, :coords) do
      {lat, lon} when is_number(lat) and is_number(lon) -> {lat, lon}
      _ -> anchor()
    end
  end

  # First pricing assumption's segment/label, used as the price segment filter
  # when the project meta does not state one. nil ⇒ no segment filter.
  defp pricing_segment(inputs) do
    inputs
    |> Map.get(:assumptions, [])
    |> Enum.find(&(fetch(&1, :category) == :pricing))
    |> case do
      nil -> nil
      a -> fetch(a, :segment) || fetch(a, :label)
    end
  end

  defp report_project_meta(project) do
    %{
      name: meta(project, :name) || project_name(),
      scenario: meta(project, :scenario),
      segment: meta(project, :segment),
      total_units: meta(project, :total_units)
    }
  end

  # Map a market observation into a Competition pure-core listing (lat/lon/segment;
  # developer/status nil — Sreality exposes neither, indices degrade gracefully).
  defp observation_to_listing(obs) do
    %{
      lat: to_float(fetch(obs, :lat)),
      lon: to_float(fetch(obs, :lon)),
      price_per_m2: to_float(fetch(obs, :price_per_m2)),
      segment: fetch(obs, :segment),
      developer: nil,
      status: nil
    }
  end

  # Live Sreality observations are already in the right shape; we relabel the
  # segment to the assumption's "apartment" label so the segment filter matches
  # (Sreality labels apartments "byty"). A confidence floor mirrors the source's
  # reliability so reliability lookup never silently defaults to 1.0.
  defp normalize_live_observation(obs) do
    %{
      id: fetch(obs, :source_id) <> ":" <> to_string(get_in_raw(obs, "hash_id")),
      source_id: fetch(obs, :source_id) || "sreality",
      price_kind: fetch(obs, :price_kind) || :asking,
      price_per_m2: fetch(obs, :price_per_m2),
      segment: "apartment",
      lat: fetch(obs, :lat),
      lon: fetch(obs, :lon),
      confidence: 0.6
    }
  end

  defp get_in_raw(obs, key) do
    case fetch(obs, :raw) do
      %{} = raw -> Map.get(raw, key)
      _ -> nil
    end
  end

  # ===========================================================================
  # Defaults (Zeleneč golden case)
  # ===========================================================================

  defp anchor do
    %{lat: lat, lon: lon} = Seeds.project_zelenec()
    {lat, lon}
  end

  defp project_name do
    Seeds.project_zelenec().name
  end

  # BP v3 Base apartment pricing assumption — the canonical golden-case input.
  defp default_pricing_assumptions do
    Seeds.bp_v3_assumptions()
    |> Enum.filter(fn a ->
      a.category == :pricing and a.scenario == :base and a.product == :apartment
    end)
    |> Enum.map(fn a ->
      %{
        id: "bp-v3-#{a.product}-#{a.scenario}",
        category: :pricing,
        label: "apartment",
        segment: "apartment",
        value: a.value,
        unit: a.unit,
        scenario: a.scenario
      }
    end)
  end

  # The Sreality source profile (7 quality dims) for reliability-weighted scoring.
  defp default_source_profile do
    Sreality.source_profile() |> Map.put(:source_id, "sreality")
  end

  # ===========================================================================
  # Small generic helpers
  # ===========================================================================

  defp put_present(map, _key, nil), do: map
  defp put_present(map, key, value), do: Map.put(map, key, value)

  defp maybe_put(opts, _key, nil), do: opts
  defp maybe_put(opts, key, value), do: Keyword.put(opts, key, value)

  defp meta(map, key), do: meta(map, key, nil)

  defp meta(map, key, default) when is_map(map) do
    case Map.get(map, key) || Map.get(map, to_string(key)) do
      nil -> default
      value -> value
    end
  end

  defp meta(_map, _key, default), do: default

  defp fetch(%{__struct__: _} = struct, key), do: Map.get(struct, key)

  defp fetch(map, key) when is_map(map),
    do: Map.get(map, key) || Map.get(map, to_string(key))

  defp fetch(_other, _key), do: nil

  defp to_float(nil), do: nil
  defp to_float(%Decimal{} = d), do: Decimal.to_float(d)
  defp to_float(n) when is_integer(n), do: n * 1.0
  defp to_float(n) when is_float(n), do: n
  defp to_float(_), do: nil
end
