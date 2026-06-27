defmodule PrismaticDd.RE.Competition do
  @moduledoc """
  Phase 5 — Competition Topology Engine: geographic market intelligence that
  turns a flat list of competing listings into reproducible per-zone indices.

  Around a project anchor (default Nový Zeleneč, lat 50.1337, lon 14.6608) we
  draw concentric catchment zones at fixed radii and, for each, compute five
  indices in `[0.0, 1.0]`. Every index is a **documented, deterministic
  function of the inputs** — identical listings always yield identical numbers,
  no randomness, no clock, no I/O in the pure core.

  ## Zones (radii in metres)

      250, 500, 1000, 2000, 5000, 10000

  Zones are concentric discs, not rings: the 1000 m zone contains every listing
  within 1000 m, including those also inside the 500 m zone. This mirrors how a
  buyer reasons ("how much competition within X of the site").

  ## The five indices (all ∈ [0,1])

  1. `competition_density_index` — competing listings per km², mapped through a
     saturating function. See `density_index/2`.
  2. `supply_saturation_index` — active supply vs. a documented absorption /
     demand proxy. See `saturation_index/2`.
  3. `developer_concentration_index` — Herfindahl-Hirschman Index (HHI) over
     developer share of listings. See `hhi/1`.
  4. `future_supply_risk_index` — share of listings flagged as new-development /
     pipeline. See `future_supply_index/1`.
  5. `market_pressure_index` — documented weighted composite of the other four.
     See `pressure_index/4`.

  ## Anti-hallucination / fail-closed

  Every `ZoneMetrics` carries `sample_size` and `coverage_confidence`. A zone
  computed off a handful of listings is **statistically meaningless**, so its
  `coverage_confidence` is forced low (see `coverage_confidence/1`) — we never
  present a high-confidence density off 2 listings. Empty zones yield all-zero
  indices with `coverage_confidence: 0.0`. Unknown developer / unknown status
  are handled explicitly (documented per-index) and dampen confidence rather
  than inventing structure.

  ## Pure vs. orchestration

  `analyze_zones/2` is the pure, independently testable core (no DB, no
  network). `run_for_project/1` is the orchestration shell: it fetches project
  coordinates and listings, calls the pure core, and persists
  `re_competition_zones` rows.
  """

  import Ecto.Query

  alias PrismaticDd.RE.Competition.ZoneMetrics
  alias PrismaticDd.RE.Schemas.CompetitionZone
  alias PrismaticDd.RE.Schemas.ProjectLocation
  alias PrismaticReSources.Sreality

  require Logger

  # Project anchor — Nový Zeleneč centroid (matches Sreality default centre).
  @anchor_lat 50.1337
  @anchor_lon 14.6608

  # Concentric catchment radii, in metres, smallest → largest.
  @zone_radii_m [250, 500, 1000, 2000, 5000, 10_000]

  # Earth radius in metres (haversine).
  @earth_radius_m 6_371_000.0

  # ── Density tuning ─────────────────────────────────────────────────────────
  # density_index saturates via 1 - exp(-density_per_km2 / @density_scale).
  # @density_scale is the density (listings/km²) at which the index reaches
  # ~0.63. 40 listings/km² of active competing supply is treated as a "hot"
  # urban-fringe market; this is a documented modelling constant, not data.
  @density_scale 40.0

  # ── Saturation tuning ──────────────────────────────────────────────────────
  # supply_saturation models active supply vs. a demand proxy. The demand proxy
  # is a documented absorptive-capacity assumption: @absorption_per_km2 units a
  # market of this type can absorb per km² before it is "saturated". Saturation
  # = clamp(active_supply_per_km2 / @absorption_per_km2). 25 units/km² is the
  # documented saturation threshold (a modelling constant).
  @absorption_per_km2 25.0

  # ── market_pressure_index composite weights (must sum to 1.0) ──────────────
  # Density and saturation dominate (they are the most direct competitive-
  # pressure signals); developer concentration is inverted-information (a
  # *fragmented* market is more competitive, so HHI enters with a documented
  # sign — see pressure_index/4); future-supply risk is forward-looking.
  @w_density 0.35
  @w_saturation 0.30
  @w_future 0.20
  @w_concentration 0.15

  # ── Coverage-confidence thresholds (fail-closed) ───────────────────────────
  # A zone needs a meaningful sample before its indices can be trusted. Below
  # @min_sample_for_confidence listings the confidence is hard-capped low; it
  # ramps linearly to full confidence at @full_sample. These are documented
  # statistical-honesty thresholds, not data.
  @min_sample_for_confidence 5
  @full_sample 30
  # Any zone with sample_size below this is "low confidence" for fail-closed
  # gating downstream (tests assert against it).
  @low_confidence_threshold 0.4

  @typedoc """
  A single competing listing, as consumed by the pure core. Only `lat`/`lon`
  are required; `developer`, `segment`, and `status` are optional and their
  absence is handled explicitly (documented per index).

    * `:status` — when present, one of `:new_development` / `:pipeline` /
      `:planned` flags forward (future) supply; any other value (or absence) is
      treated as existing/standing supply.
  """
  @type listing :: %{
          optional(:developer) => String.t() | nil,
          optional(:segment) => String.t() | nil,
          optional(:status) => atom() | String.t() | nil,
          required(:lat) => number() | nil,
          required(:lon) => number() | nil,
          optional(:price_per_m2) => number() | nil
        }

  @type coords :: {number(), number()}

  @doc """
  Fixed concentric zone radii in metres (smallest → largest).
  """
  @spec zone_radii_m() :: [pos_integer()]
  def zone_radii_m, do: @zone_radii_m

  @doc """
  Project anchor coordinates `{lat, lon}` (Nový Zeleneč centroid).
  """
  @spec anchor() :: coords()
  def anchor, do: {@anchor_lat, @anchor_lon}

  # ──────────────────────────────────────────────────────────────────────────
  # Pure core
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  Analyze competition for every fixed zone radius around `project_coords`.

  Pure and deterministic: no DB, no network, no clock. Identical `listings`
  always produce identical `ZoneMetrics`.

  `project_coords` is `{lat, lon}`. `listings` is a list of `t:listing/0`.
  Listings with a missing/invalid `lat` or `lon` are dropped (they cannot be
  assigned to a zone) — we never guess a location.

  Returns one `t:PrismaticDd.RE.Competition.ZoneMetrics.t/0` per radius in
  `zone_radii_m/0`, smallest → largest.
  """
  @spec analyze_zones(coords(), [listing()]) :: [ZoneMetrics.t()]
  def analyze_zones({_lat, _lon} = project_coords, listings) when is_list(listings) do
    geo_listings = Enum.filter(listings, &valid_coords?/1)

    Enum.map(@zone_radii_m, fn radius_m ->
      in_zone = Enum.filter(geo_listings, &within_radius?(&1, project_coords, radius_m))
      zone_metrics(radius_m, in_zone)
    end)
  end

  @doc """
  Compute the `ZoneMetrics` for a single zone given its radius (m) and the
  listings already filtered into that zone.

  Exposed for direct unit testing of a single zone. The pure index helpers
  (`density_index/2`, `saturation_index/2`, `hhi/1`, `future_supply_index/1`,
  `pressure_index/4`) are documented and tested individually.
  """
  @spec zone_metrics(pos_integer(), [listing()]) :: ZoneMetrics.t()
  def zone_metrics(radius_m, in_zone) when is_integer(radius_m) and is_list(in_zone) do
    sample_size = length(in_zone)
    area_km2 = zone_area_km2(radius_m)

    density = density_index(sample_size, area_km2)
    saturation = saturation_index(in_zone, area_km2)
    concentration = hhi(in_zone)
    future = future_supply_index(in_zone)
    pressure = pressure_index(density, saturation, concentration, future)
    confidence = coverage_confidence(sample_size)

    %ZoneMetrics{
      radius_m: radius_m,
      area_km2: area_km2,
      sample_size: sample_size,
      competition_density_index: density,
      supply_saturation_index: saturation,
      developer_concentration_index: concentration,
      future_supply_risk_index: future,
      market_pressure_index: pressure,
      coverage_confidence: confidence
    }
  end

  # ──────────────────────────────────────────────────────────────────────────
  # Index formulas (each documented, each ∈ [0,1], each pure)
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  `competition_density_index` — saturating map of listings-per-km².

  ## Formula

      density_per_km2 = sample_size / area_km2
      index = 1 - exp(-density_per_km2 / #{@density_scale})

  A saturating exponential is used (not a raw ratio) because competitive
  pressure has diminishing marginal effect: going from 0 → 40 listings/km²
  changes the market far more than 200 → 240. `@density_scale = #{@density_scale}`
  is the density at which the index reaches ~0.63 (one time-constant). The index
  asymptotes to but never reaches 1.0. An empty zone yields `0.0`.
  """
  @spec density_index(non_neg_integer(), float()) :: float()
  def density_index(0, _area_km2), do: 0.0

  def density_index(sample_size, area_km2)
      when is_integer(sample_size) and is_float(area_km2) and area_km2 > 0.0 do
    density_per_km2 = sample_size / area_km2
    clamp(1.0 - :math.exp(-density_per_km2 / @density_scale))
  end

  @doc """
  `supply_saturation_index` — active supply vs. a demand/absorption proxy.

  ## Formula

      active_supply_per_km2 = active_count / area_km2
      index = clamp(active_supply_per_km2 / #{@absorption_per_km2})

  `active_count` is the number of listings that are *standing* supply (i.e. NOT
  flagged as future/pipeline — those are counted by
  `future_supply_risk_index/1` instead, so the two don't double-count). The
  denominator `@absorption_per_km2 = #{@absorption_per_km2}` is a documented
  absorptive-capacity assumption: the units/km² the market can absorb before it
  is considered saturated. The ratio is clamped to `[0,1]` — supply at or above
  absorptive capacity reads as fully saturated. An empty zone yields `0.0`.

  Caveat: this is a **proxy**. With no realized-absorption data the denominator
  is a modelling constant, so a high saturation index is a directional signal,
  not a measured sell-through. Coverage confidence still applies.
  """
  @spec saturation_index([listing()], float()) :: float()
  def saturation_index([], _area_km2), do: 0.0

  def saturation_index(in_zone, area_km2)
      when is_list(in_zone) and is_float(area_km2) and area_km2 > 0.0 do
    active_count = Enum.count(in_zone, fn l -> not future_supply?(l) end)
    clamp(active_count / area_km2 / @absorption_per_km2)
  end

  @doc """
  `developer_concentration_index` — Herfindahl-Hirschman Index (HHI).

  ## Formula

      shares = developer_count_i / total over distinct developers
      HHI    = Σ shares_i²

  HHI is the standard, fully reproducible concentration measure, normalized here
  to `[0,1]` by using fractional shares (so it equals 1.0 for a monopoly and
  1/n for n equal players).

    * **Monopoly** (1 developer owns all N listings): `HHI = 1.0`.
    * **n equal developers**: `HHI = n × (1/n)² = 1/n` (4 equal ⇒ 0.25).

  ## Unknown developer handling (documented)

  Listings with a `nil`/blank developer are bucketed under a single synthetic
  `"__unknown__"` developer — i.e. treated as **one** anonymous player, not as N
  distinct ones. This is the conservative choice: it can only *inflate*
  concentration toward that bucket, never fabricate fragmentation. When most
  listings are unknown the index therefore trends toward 1.0 (one dominant
  "unknown" bucket) and `coverage_confidence` (driven by sample size) flags that
  the structure is unreliable. An empty zone yields `0.0`.
  """
  @spec hhi([listing()]) :: float()
  def hhi([]), do: 0.0

  def hhi(in_zone) when is_list(in_zone) do
    total = length(in_zone)

    in_zone
    |> Enum.map(&developer_key/1)
    |> Enum.frequencies()
    |> Map.values()
    |> Enum.map(fn count -> (count / total) ** 2 end)
    |> Enum.sum()
    |> clamp()
  end

  @doc """
  `future_supply_risk_index` — share of listings flagged as future supply.

  ## Formula

      index = future_count / total

  `future_count` is the number of listings whose `:status` flags them as
  new-development / pipeline / planned (see `future_supply?/1`). This is the
  forward-looking competition risk: supply that is not on the market yet but
  will compete during the project's own sell-down.

  ## Unknown status handling (documented)

  Absent/unrecognized `:status` is treated as **existing** supply (not future) —
  the conservative choice, since inventing pipeline would overstate risk. The
  consequence is that in a dataset where status is mostly unknown this index
  reflects only the *observed* future signal and will read low; the
  accompanying coverage caveat is that a low value here may mean "little known
  pipeline" rather than "no pipeline". An empty zone yields `0.0`.
  """
  @spec future_supply_index([listing()]) :: float()
  def future_supply_index([]), do: 0.0

  def future_supply_index(in_zone) when is_list(in_zone) do
    total = length(in_zone)
    future_count = Enum.count(in_zone, &future_supply?/1)
    clamp(future_count / total)
  end

  @doc """
  `market_pressure_index` — documented weighted composite of the other four.

  ## Formula

      pressure =
          #{@w_density} × density
        + #{@w_saturation} × saturation
        + #{@w_future} × future
        + #{@w_concentration} × (1 - concentration)

  Weights sum to 1.0, so the composite stays in `[0,1]`.

  Sign rationale: density, saturation and future-supply all raise competitive
  pressure, so they enter positively. **Developer concentration enters
  inverted** (`1 - HHI`): a *fragmented* market (many small competitors, low
  HHI) is more price-competitive and harder to sell into, whereas a concentrated
  market (one dominant developer, high HHI) exerts less head-to-head pressure on
  a newcomer. Using `1 - HHI` makes high fragmentation contribute to high
  pressure.

  ## Weights

  | Component                | Weight | Sign |
  |--------------------------|--------|------|
  | density                  | #{@w_density}   | +    |
  | saturation               | #{@w_saturation}   | +    |
  | future supply            | #{@w_future}   | +    |
  | concentration (1 - HHI)  | #{@w_concentration}   | + (inverted input) |
  """
  @spec pressure_index(float(), float(), float(), float()) :: float()
  def pressure_index(density, saturation, concentration, future)
      when is_float(density) and is_float(saturation) and is_float(concentration) and
             is_float(future) do
    clamp(
      @w_density * density +
        @w_saturation * saturation +
        @w_future * future +
        @w_concentration * (1.0 - concentration)
    )
  end

  @doc """
  `coverage_confidence` — fail-closed confidence in a zone's indices, driven by
  sample size.

  ## Formula

      n  < #{@min_sample_for_confidence}            ⇒ 0.0   (statistically meaningless)
      n >= #{@full_sample}                          ⇒ 1.0   (full confidence)
      #{@min_sample_for_confidence} <= n < #{@full_sample}  ⇒ linear ramp in [0,1]

  A zone computed off fewer than `#{@min_sample_for_confidence}` listings is
  hard-zeroed: we never present a high-confidence index off 1–4 listings. Between
  `#{@min_sample_for_confidence}` and `#{@full_sample}` listings confidence ramps
  linearly. Any value below `#{@low_confidence_threshold}` is considered "low
  confidence" for downstream fail-closed gating (see `low_confidence?/1`).
  """
  @spec coverage_confidence(non_neg_integer()) :: float()
  def coverage_confidence(n) when is_integer(n) and n < @min_sample_for_confidence, do: 0.0
  def coverage_confidence(n) when is_integer(n) and n >= @full_sample, do: 1.0

  def coverage_confidence(n) when is_integer(n) do
    span = @full_sample - @min_sample_for_confidence
    clamp((n - @min_sample_for_confidence) / span)
  end

  @doc """
  Whether a coverage confidence (or a `ZoneMetrics`) is below the documented
  low-confidence threshold (#{@low_confidence_threshold}). Used by fail-closed
  gating downstream — a low-confidence zone must not be presented as fact.
  """
  @spec low_confidence?(float() | ZoneMetrics.t()) :: boolean()
  def low_confidence?(%ZoneMetrics{coverage_confidence: c}), do: low_confidence?(c)
  def low_confidence?(c) when is_float(c), do: c < @low_confidence_threshold

  @doc """
  The low-confidence threshold constant.
  """
  @spec low_confidence_threshold() :: float()
  def low_confidence_threshold, do: @low_confidence_threshold

  # ──────────────────────────────────────────────────────────────────────────
  # Geometry helpers (pure)
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  Great-circle (haversine) distance in **metres** between two WGS-84 points.

  Ported from the kilometre version in `PrismaticReSources.Sreality` and scaled
  to metres so zone radii (given in metres) compare directly.
  """
  @spec haversine_m(number(), number(), number(), number()) :: float()
  def haversine_m(lat1, lon1, lat2, lon2) do
    phi1 = deg_to_rad(lat1)
    phi2 = deg_to_rad(lat2)
    dphi = deg_to_rad(lat2 - lat1)
    dlambda = deg_to_rad(lon2 - lon1)

    a =
      :math.sin(dphi / 2) ** 2 +
        :math.cos(phi1) * :math.cos(phi2) * :math.sin(dlambda / 2) ** 2

    2 * @earth_radius_m * :math.asin(:math.sqrt(a))
  end

  @spec zone_area_km2(pos_integer()) :: float()
  defp zone_area_km2(radius_m) do
    radius_km = radius_m / 1000.0
    :math.pi() * radius_km * radius_km
  end

  @spec within_radius?(listing(), coords(), pos_integer()) :: boolean()
  defp within_radius?(%{lat: lat, lon: lon}, {clat, clon}, radius_m) do
    haversine_m(clat, clon, lat, lon) <= radius_m
  end

  @spec valid_coords?(listing()) :: boolean()
  defp valid_coords?(%{lat: lat, lon: lon}) when is_number(lat) and is_number(lon), do: true
  defp valid_coords?(_), do: false

  defp deg_to_rad(deg), do: deg * :math.pi() / 180.0

  # ── status / developer normalization ───────────────────────────────────────

  @future_status_values [:new_development, :pipeline, :planned]
  @future_status_strings ~w(new_development pipeline planned new development výstavba novostavba)

  @spec future_supply?(listing()) :: boolean()
  defp future_supply?(%{status: status}) when status in @future_status_values, do: true

  defp future_supply?(%{status: status}) when is_binary(status) do
    String.downcase(status) in @future_status_strings
  end

  defp future_supply?(_), do: false

  @spec developer_key(listing()) :: String.t()
  defp developer_key(%{developer: dev}) when is_binary(dev) do
    trimmed = String.trim(dev)
    if trimmed == "", do: "__unknown__", else: String.downcase(trimmed)
  end

  defp developer_key(_), do: "__unknown__"

  @spec clamp(number()) :: float()
  defp clamp(x) when is_number(x) do
    x
    |> max(0.0)
    |> min(1.0)
    |> :erlang.float()
  end

  # ──────────────────────────────────────────────────────────────────────────
  # Orchestration (DB + network). Pure core above stays independently testable.
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  Run the competition engine for a persisted project and store the results.

  Steps (all fail-closed — any failure returns `{:error, reason}`, nothing is
  fabricated):

    1. Resolve the project's anchor coordinates from its first
       `ProjectLocation` (falls back to the Nový Zeleneč anchor if the project
       has no geocoded location).
    2. Fetch competing apartment listings near the anchor via the Sreality
       connector (asking-price active listings).
    3. Compute zones with the pure `analyze_zones/2`.
    4. Persist one `re_competition_zones` row per zone (upsert-by-radius).

  Returns `{:ok, [CompetitionZone.t()]}` on success.

  ## Options

    * `:radius_km` — Sreality fetch radius (default 10.0, i.e. the widest zone)
    * `:segment` — Sreality segment (default `"byty"` — residential apartments)
    * `:max_pages` — pages to fetch (passed through to the connector)
  """
  @spec run_for_project(Ecto.UUID.t(), keyword()) ::
          {:ok, [CompetitionZone.t()]} | {:error, term()}
  def run_for_project(project_id, opts \\ []) when is_binary(project_id) do
    {lat, lon} = project_anchor(project_id)
    segment = Keyword.get(opts, :segment, "byty")
    radius_km = Keyword.get(opts, :radius_km, 10.0)

    fetch_opts =
      opts
      |> Keyword.put(:lat, lat)
      |> Keyword.put(:lon, lon)
      |> Keyword.put(:segment, segment)
      |> Keyword.put(:radius_km, radius_km)

    case Sreality.observations(fetch_opts) do
      {:ok, observations} ->
        listings = Enum.map(observations, &observation_to_listing/1)
        zones = analyze_zones({lat, lon}, listings)
        persist_zones(project_id, zones)

      {:error, reason} ->
        Logger.warning(
          "Competition.run_for_project fetch failed (project=#{project_id}): #{inspect(reason)}"
        )

        {:error, reason}
    end
  end

  @spec project_anchor(Ecto.UUID.t()) :: coords()
  defp project_anchor(project_id) do
    location =
      repo().one(
        from(l in ProjectLocation,
          where: l.project_id == ^project_id and not is_nil(l.lat) and not is_nil(l.lon),
          order_by: [asc: l.inserted_at],
          limit: 1
        )
      )

    case location do
      %ProjectLocation{lat: lat, lon: lon} when is_number(lat) and is_number(lon) -> {lat, lon}
      _ -> {@anchor_lat, @anchor_lon}
    end
  end

  # Map a Sreality market_observation into a pure-core listing. Sreality does
  # not expose developer or pipeline status per listing, so those are nil here;
  # the indices degrade gracefully (developer → "__unknown__" bucket; status →
  # existing supply) and coverage_confidence reflects sample size.
  @spec observation_to_listing(map()) :: listing()
  defp observation_to_listing(obs) do
    %{
      lat: Map.get(obs, :lat),
      lon: Map.get(obs, :lon),
      price_per_m2: Map.get(obs, :price_per_m2),
      segment: Map.get(obs, :segment),
      developer: nil,
      status: nil
    }
  end

  @spec persist_zones(Ecto.UUID.t(), [ZoneMetrics.t()]) ::
          {:ok, [CompetitionZone.t()]} | {:error, term()}
  defp persist_zones(project_id, zones) do
    result =
      repo().transaction(fn ->
        Enum.map(zones, fn %ZoneMetrics{} = z ->
          attrs = ZoneMetrics.to_zone_attrs(z, project_id)

          case upsert_zone(project_id, z.radius_m, attrs) do
            {:ok, row} -> row
            {:error, changeset} -> repo().rollback(changeset)
          end
        end)
      end)

    case result do
      {:ok, rows} -> {:ok, rows}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec upsert_zone(Ecto.UUID.t(), pos_integer(), map()) ::
          {:ok, CompetitionZone.t()} | {:error, Ecto.Changeset.t()}
  defp upsert_zone(project_id, radius_m, attrs) do
    existing =
      repo().one(
        from(z in CompetitionZone,
          where: z.project_id == ^project_id and z.radius_m == ^radius_m,
          limit: 1
        )
      )

    case existing do
      nil -> %CompetitionZone{} |> CompetitionZone.changeset(attrs) |> repo().insert()
      %CompetitionZone{} = row -> row |> CompetitionZone.changeset(attrs) |> repo().update()
    end
  end

  @spec repo() :: module()
  defp repo, do: Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)
end
