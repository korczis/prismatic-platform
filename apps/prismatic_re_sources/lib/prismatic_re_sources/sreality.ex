defmodule PrismaticReSources.Sreality do
  @moduledoc """
  Sreality.cz real-estate market-data source (live `/api/v1` endpoint).

  Ported from the Python connector `src/connectors/sreality.py` in the
  REDACTED DD dataroom. The old `/api/cs/v2/estates` endpoint is dead; this
  module uses the working public JSON endpoint:

      https://www.sreality.cz/api/v1/estates/search

  ## Response shape (probed live 2026-06-16)

  Top-level keys: `results` (list), `pagination` (`%{"limit", "offset",
  "total"}`), `status_code`, `status_message`. Page size is **fixed at 100**
  server-side — the `perPage` param is ignored — so we paginate with `page`.

  Each estate in `results`:

      %{
        "hash_id"          => 974356556,            # listing id
        "advert_name"      => "Prodej bytu 2+kk 48 m²",
        "price_czk"        => 4_650_000.0,           # total price; 0.0 == "cena na dotaz"
        "price_czk_m2"     => 96_875,                # SERVER-COMPUTED CZK/m² (0 when price hidden)
        "category_main_cb" => %{"name" => "Byty", "value" => 1},
        "category_type_cb" => %{"name" => "Prodej", "value" => 1},
        "locality" => %{
          "gps_lat" => 48.98699, "gps_lon" => 14.436326,
          "city" => "...", "district" => "...", "region" => "..."
        }
      }

  The key win versus the v2 port: `price_czk_m2` is provided directly, so we
  do **not** need to scrape area out of the advert title. We trust it as the
  primary CZK/m² and drop listings where it is `0`/`nil` (price-on-request).

  ## Locality filtering

  The endpoint has no reliable GPS-radius filter, so — exactly as the Python
  port did — we fetch by category and apply a **client-side haversine filter**
  around the project coordinates.

  ## Categories (`category_main_cb`)

  `1` byty · `2` domy · `3` pozemky · `4` komerční · `5` ostatní.
  `category_type_cb`: `1` prodej · `2` pronájem.

  ## Fail-closed

  Every public function returns `{:ok, _}` or `{:error, reason}`. On HTTP or
  decode failure we return the reason — we never fabricate prices.
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  use Tesla, only: [:get], docs: false

  alias PrismaticOsintCore.Behaviours.Source.RateLimitStatus

  require Logger

  @endpoint "https://www.sreality.cz/api/v1/estates/search"

  # Nový Zeleneč project centroid (village centre, env-overridable upstream;
  # default per cs.wikipedia.org). Used as the haversine filter centre.
  @project_lat 50.1337
  @project_lon 14.6608

  # Default client-side haversine radius (km).
  @default_radius_km 10.0

  # Server page size is fixed at 100 regardless of perPage.
  @page_size 100

  # Default cap on pages fetched per call (100 listings/page).
  @default_max_pages 5

  @timeout 20_000

  # HTTP success status carried inside a 200 JSON body's `status_code` field.
  @api_status_ok 200

  # Earth radius in km (haversine).
  @earth_radius_km 6371.0

  # Browser-like UA — Sreality blocks requests without it.
  @user_agent "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) " <>
                "AppleWebKit/537.36 (KHTML, like Gecko) " <>
                "Chrome/124.0.0.0 Safari/537.36"

  # category_main_cb segment → human label + numeric code.
  @segments %{
    "pozemky" => 3,
    "byty" => 1,
    "domy" => 2,
    "komercni" => 4,
    "ostatni" => 5
  }

  @category_labels %{1 => "byty", 2 => "domy", 3 => "pozemky", 4 => "komercni", 5 => "ostatni"}

  plug(Tesla.Middleware.Timeout, timeout: @timeout)

  plug(Tesla.Middleware.Headers, [
    {"User-Agent", @user_agent},
    {"Accept", "application/json, text/plain, */*"},
    {"Accept-Language", "cs-CZ,cs;q=0.9,en;q=0.8"},
    {"Referer", "https://www.sreality.cz/"}
  ])

  plug(Tesla.Middleware.JSON)

  # Explicit adapter (no global Tesla adapter configured in the umbrella).
  adapter(Tesla.Adapter.Hackney, recv_timeout: @timeout)

  @typedoc """
  A normalized market observation, shaped for the RE `MarketObservation`
  domain. Asking-price source ⇒ `price_kind: :asking`.
  """
  @type market_observation :: %{
          source_id: String.t(),
          price_kind: :asking,
          price_per_m2: non_neg_integer() | nil,
          segment: String.t(),
          lat: float() | nil,
          lon: float() | nil,
          locality: String.t(),
          observed_at: DateTime.t(),
          raw: map()
        }

  @typedoc "Aggregated price-per-m² statistics over a set of observations."
  @type price_stats :: %{
          median: number() | nil,
          mean: number() | nil,
          min: number() | nil,
          max: number() | nil,
          sample_size: non_neg_integer(),
          segment: String.t(),
          radius_km: float(),
          center_lat: float(),
          center_lon: float()
        }

  # ──────────────────────────────────────────────────────────────────────────
  # Source behaviour
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  Search Sreality listings near the project and return standardized OSINT
  `search_result` maps.

  `query` is treated as the segment label (`"pozemky"`, `"byty"`, `"domy"`,
  `"komercni"`, `"ostatni"`); an empty/unknown query defaults to `"pozemky"`.

  ## Options

    * `:lat` / `:lon` — search centre (default project centroid)
    * `:radius_km` — haversine radius (default `#{@default_radius_km}`)
    * `:listing_type` — `"prodej"` (default) | `"pronajem"`
    * `:max_pages` — pages to fetch (default `#{@default_max_pages}`)

  ## Returns

    * `{:ok, [search_result]}` — each result's `:data` is a
      `t:market_observation/0`
    * `{:error, reason}` — fetch/parse failure (fail-closed)
  """
  @impl true
  @spec search(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def search(query, opts \\ []) do
    segment = normalize_segment(query)

    case fetch_observations(segment, opts) do
      {:ok, observations} ->
        {:ok, Enum.map(observations, &to_search_result/1)}

      {:error, reason} = error ->
        Logger.warning("Sreality search failed (segment=#{segment}): #{inspect(reason)}")
        error
    end
  end

  @doc """
  Fetch a single estate's detail by its `hash_id`.

  Sreality's `/api/v1` does not expose a stable per-id detail JSON endpoint in
  the same shape as search, so we resolve the id from a search page and return
  its raw estate map. Returns `{:error, :not_found}` if absent.
  """
  @impl true
  @spec get_details(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_details(source_id, opts \\ []) when is_binary(source_id) do
    segment = normalize_segment(Keyword.get(opts, :segment, "pozemky"))

    case fetch_raw_estates(segment, opts) do
      {:ok, estates} ->
        case Enum.find(estates, &(to_string(&1["hash_id"]) == source_id)) do
          nil -> {:error, :not_found}
          estate -> {:ok, estate}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Health check — a 1-result probe against the live endpoint.

  A *degraded* endpoint (schema moved, soft error) can answer HTTP 200 with an
  empty `results` list while still looking "alive". That is **not** healthy: we
  require positive evidence of usable data before reporting `:ok`. Specifically:

    * any soft error in the body (`status_code` ≠ 200) ⇒ `{:error, _}`
    * `pagination.total > 0` **or** a non-empty `results` list ⇒ `:ok`
    * an otherwise-well-formed-but-empty 200 ⇒ `{:error, :empty_or_degraded}`

  Returns `:ok` only on evidence of a working data path, otherwise
  `{:error, reason}` (fail-closed).
  """
  @impl true
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    case get(base_url(), query: [category_main_cb: 3, page: 1]) do
      {:ok, %Tesla.Env{status: 200, body: %{"results" => results} = body}} when is_list(results) ->
        with :ok <- check_api_status(body) do
          if results != [] or pagination_total(body) > 0 do
            :ok
          else
            {:error, :empty_or_degraded}
          end
        end

      {:ok, %Tesla.Env{status: 200, body: body}} ->
        {:error, {:unexpected_body, summarize_body(body)}}

      {:ok, %Tesla.Env{status: status}} ->
        {:error, {:api_error, status, "unexpected status"}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Rate-limit info. Sreality publishes no quota headers; this returns a
  conservative advisory budget so callers throttle politely.
  """
  @impl true
  @spec rate_limit_info() :: RateLimitStatus.t()
  def rate_limit_info do
    %RateLimitStatus{
      limit: 60,
      remaining: 60,
      reset_at: nil,
      current_usage: 0.0
    }
  end

  # ──────────────────────────────────────────────────────────────────────────
  # Public market-data API
  # ──────────────────────────────────────────────────────────────────────────

  @doc """
  Fetch and normalize listings near a location into `t:market_observation/0`
  maps, client-side filtered to `:radius_km`.

  ## Options

    * `:segment` — `"pozemky"` (default) | `"byty"` | `"domy"` | `"komercni"` | `"ostatni"`
    * `:lat` / `:lon` — centre (default project centroid)
    * `:radius_km` — haversine radius (default `#{@default_radius_km}`)
    * `:listing_type` — `"prodej"` (default) | `"pronajem"`
    * `:max_pages` — pages to fetch (default `#{@default_max_pages}`)

  ## Returns

    * `{:ok, [market_observation]}`
    * `{:error, reason}` — fail-closed on HTTP/decode error
  """
  @spec observations(keyword()) :: {:ok, [market_observation()]} | {:error, term()}
  def observations(opts \\ []) do
    segment = normalize_segment(Keyword.get(opts, :segment, "pozemky"))
    fetch_observations(segment, opts)
  end

  @doc """
  Compute price-per-m² statistics (median / mean / min / max / sample_size)
  over listings within `:radius_km` of the project.

  Only observations with a positive `price_per_m2` (asking CZK/m² provided by
  Sreality) are counted; price-on-request listings are excluded.

  ## Options

  Same as `observations/1`.

  ## Returns

    * `{:ok, t:price_stats/0}` — note `sample_size: 0` and `nil` aggregates
      when the radius yields no priced listings (this is **not** an error;
      it is an honest empty result)
    * `{:error, reason}` — fetch/parse failure (fail-closed)

  ## Examples

      iex> {:ok, stats} = PrismaticReSources.Sreality.price_statistics(radius_km: 10)
      iex> is_integer(stats.sample_size)
      true
  """
  @spec price_statistics(keyword()) :: {:ok, price_stats()} | {:error, term()}
  def price_statistics(opts \\ []) do
    segment = normalize_segment(Keyword.get(opts, :segment, "pozemky"))
    radius_km = radius_km(opts)
    {lat, lon} = center(opts)

    case fetch_observations(segment, opts) do
      {:ok, observations} ->
        prices =
          observations
          |> Enum.map(& &1.price_per_m2)
          |> Enum.filter(&(is_integer(&1) and &1 > 0))

        {:ok,
         %{
           median: median(prices),
           mean: mean(prices),
           min: min_or_nil(prices),
           max: max_or_nil(prices),
           sample_size: length(prices),
           segment: segment,
           radius_km: radius_km,
           center_lat: lat,
           center_lon: lon
         }}

      {:error, reason} = error ->
        Logger.warning("Sreality price_statistics failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  The 7-dimension epistemology profile for Sreality as a market-data source.

  Sreality publishes *asking* prices for *active* listings — not realized
  transactions — so the profile encodes a deliberate bias toward overstatement
  and middling reliability/consistency. Downstream scoring should discount
  accordingly.

  Each dimension is in `[0.0, 1.0]`.
  """
  @spec source_profile() :: %{
          reliability: float(),
          freshness: float(),
          coverage: float(),
          independence: float(),
          bias: float(),
          resolution: float(),
          consistency: float()
        }
  def source_profile do
    %{
      # 0.6 — public listings, no auth, but asking ≠ realized price; trustworthy
      #       as a directional signal, not as a valuation oracle.
      reliability: 0.6,
      # 0.9 — listings reflect the *current* market; refreshed continuously.
      freshness: 0.9,
      # 0.7 — Sreality is the largest CZ portal but misses off-market and
      #       developer-direct deals.
      coverage: 0.7,
      # 0.8 — independent of the seller/BP; one portal though (not a consensus
      #       of independent sources), hence not 1.0.
      independence: 0.8,
      # 0.3 — asking prices skew HIGH vs realized; a non-trivial upward bias
      #       (higher number = more bias). Treat headline CZK/m² as a ceiling.
      bias: 0.3,
      # 0.9 — per-listing GPS + CZK/m², so spatial/price resolution is fine.
      resolution: 0.9,
      # 0.6 — listing quality varies (duplicates, stale adverts, "cena na
      #       dotaz"), so cross-listing consistency is only moderate.
      consistency: 0.6
    }
  end

  # ──────────────────────────────────────────────────────────────────────────
  # Fetch + normalize internals
  # ──────────────────────────────────────────────────────────────────────────

  @spec fetch_observations(String.t(), keyword()) ::
          {:ok, [market_observation()]} | {:error, term()}
  defp fetch_observations(segment, opts) do
    radius_km = radius_km(opts)
    {lat, lon} = center(opts)
    observed_at = observed_at(opts)

    case fetch_raw_estates(segment, opts) do
      {:ok, estates} ->
        observations =
          estates
          |> Enum.map(&parse_estate(&1, segment, observed_at))
          |> Enum.reject(&is_nil/1)
          |> Enum.filter(&within_radius?(&1, lat, lon, radius_km))

        # PERF:STRING_CONCAT_OK single-pass two-literal log message, not loop accumulation
        Logger.info(
          "Sreality #{segment}: #{length(estates)} fetched → " <>
            "#{length(observations)} within #{radius_km}km of (#{lat}, #{lon})"
        )

        {:ok, observations}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec fetch_raw_estates(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_raw_estates(segment, opts) do
    category_main_cb = Map.fetch!(@segments, segment)
    category_type_cb = listing_type_cb(Keyword.get(opts, :listing_type, "prodej"))
    max_pages = Keyword.get(opts, :max_pages, @default_max_pages)

    fetch_pages(category_main_cb, category_type_cb, 1, max_pages, [])
  end

  # Recursive pagination with fail-closed early return. We stop when: page cap
  # reached, a short page (< @page_size) is returned, or an error occurs.
  #
  # `acc` holds page chunks **in reverse fetch order** (prepend, not append) so
  # accumulation is O(1) per page rather than O(n²); the terminal clause flattens
  # the reversed accumulator back into fetch order. See `finalize_pages/1`.
  #
  # Critically (C1): Sreality answers HTTP 200 even on a *soft* error, carrying
  # the real status in the body's `status_code` field (e.g. 500) with
  # `results: []`. An unchecked 200 would read that as a legitimately empty page
  # and downstream as "no competition". We inspect `status_code` first and fail
  # loudly on any non-200 — empty-because-error must never look like
  # empty-because-no-listings.
  @spec fetch_pages(integer(), integer(), pos_integer(), pos_integer(), [[map()]]) ::
          {:ok, [map()]} | {:error, term()}
  defp fetch_pages(_cat_main, _cat_type, page, max_pages, acc) when page > max_pages do
    finalize_pages(acc)
  end

  defp fetch_pages(cat_main, cat_type, page, max_pages, acc) do
    query = [category_main_cb: cat_main, category_type_cb: cat_type, page: page]

    case get(base_url(), query: query) do
      {:ok, %Tesla.Env{status: 200, body: %{"results" => results} = body}}
      when is_list(results) ->
        with :ok <- check_api_status(body) do
          acc = [results | acc]

          if length(results) < @page_size do
            finalize_pages(acc)
          else
            fetch_pages(cat_main, cat_type, page + 1, max_pages, acc)
          end
        end

      {:ok, %Tesla.Env{status: 200, body: body}} ->
        {:error, {:unexpected_body, summarize_body(body)}}

      {:ok, %Tesla.Env{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %Tesla.Env{status: status}} ->
        {:error, {:api_error, status, "sreality returned non-200"}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Flatten the reverse-ordered list of page chunks back into a single list in
  # original fetch order. O(n) total — replaces the old `acc ++ results` O(n²).
  @spec finalize_pages([[map()]]) :: {:ok, [map()]}
  defp finalize_pages(reversed_chunks) do
    {:ok, reversed_chunks |> Enum.reverse() |> Enum.concat()}
  end

  # Inspect a 200-OK JSON body's embedded `status_code`. Sreality returns 200 at
  # the HTTP layer while signalling soft errors (e.g. 500) in the payload. A
  # missing or 200 `status_code` is a genuine success; anything else is a loud
  # error carrying the in-body code + message so callers can distinguish a real
  # empty market from a degraded endpoint.
  @spec check_api_status(map()) :: :ok | {:error, {:api_status, term(), String.t() | nil}}
  defp check_api_status(body) when is_map(body) do
    case Map.get(body, "status_code") do
      nil -> :ok
      @api_status_ok -> :ok
      code -> {:error, {:api_status, code, Map.get(body, "status_message")}}
    end
  end

  # Parse one raw estate map into a market_observation, or nil if unusable
  # (missing id). price_per_m2 is the server-provided asking CZK/m²; we keep
  # nil rather than fabricate when it is 0/missing. `observed_at` is supplied by
  # the caller (injectable for snapshot reproducibility — see `observed_at/1`).
  @spec parse_estate(map(), String.t(), DateTime.t()) :: market_observation() | nil
  defp parse_estate(%{"hash_id" => hash_id} = estate, segment, observed_at) when not is_nil(hash_id) do
    locality = Map.get(estate, "locality", %{}) || %{}

    %{
      source_id: "sreality",
      price_kind: :asking,
      price_per_m2: positive_int_or_nil(estate["price_czk_m2"]),
      segment: estate_segment_label(estate, segment),
      lat: to_float(locality["gps_lat"]),
      lon: to_float(locality["gps_lon"]),
      locality: build_locality(locality),
      observed_at: observed_at,
      raw: %{
        "hash_id" => to_string(hash_id),
        "advert_name" => estate["advert_name"],
        "price_czk" => estate["price_czk"],
        "price_czk_m2" => estate["price_czk_m2"]
      }
    }
  end

  defp parse_estate(_estate, _segment, _observed_at), do: nil

  @spec to_search_result(market_observation()) :: map()
  defp to_search_result(%{} = obs) do
    %{
      source: :sreality,
      source_id: obs.raw["hash_id"],
      title: obs.raw["advert_name"] || "Sreality #{obs.raw["hash_id"]}",
      url: listing_url(obs.raw["hash_id"]),
      data: obs,
      # Confidence mirrors the source's reliability dimension; asking-price
      # listings are directional, not authoritative.
      confidence: 0.6,
      timestamp: obs.observed_at,
      metadata: %{price_kind: :asking, segment: obs.segment}
    }
  end

  # ──────────────────────────────────────────────────────────────────────────
  # Pure helpers
  # ──────────────────────────────────────────────────────────────────────────

  @spec normalize_segment(String.t()) :: String.t()
  defp normalize_segment(query) when is_binary(query) do
    key = query |> String.trim() |> String.downcase()

    cond do
      Map.has_key?(@segments, key) -> key
      key in ["pozemek", "land"] -> "pozemky"
      key in ["byt", "apartment", "flat"] -> "byty"
      key in ["dum", "dům", "house"] -> "domy"
      key in ["komercni", "komerční", "commercial"] -> "komercni"
      true -> "pozemky"
    end
  end

  defp normalize_segment(_), do: "pozemky"

  @spec listing_type_cb(String.t()) :: 1 | 2
  defp listing_type_cb(type) when is_binary(type) do
    case String.downcase(type) do
      "pronajem" -> 2
      "pronájem" -> 2
      _ -> 1
    end
  end

  defp listing_type_cb(_), do: 1

  @spec estate_segment_label(map(), String.t()) :: String.t()
  defp estate_segment_label(estate, fallback) do
    case estate["category_main_cb"] do
      %{"value" => value} -> Map.get(@category_labels, value, fallback)
      _ -> fallback
    end
  end

  @spec build_locality(map()) :: String.t()
  defp build_locality(locality) do
    [locality["city"], locality["district"]]
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> Enum.join(", ")
  end

  @spec listing_url(String.t() | nil) :: String.t() | nil
  defp listing_url(nil), do: nil
  defp listing_url(hash_id), do: "https://www.sreality.cz/detail/x/x/x/x/#{hash_id}"

  @spec within_radius?(market_observation(), float(), float(), float()) :: boolean()
  defp within_radius?(%{lat: lat, lon: lon}, _clat, _clon, _radius) when is_nil(lat) or is_nil(lon), do: false

  defp within_radius?(%{lat: lat, lon: lon}, clat, clon, radius_km) do
    haversine_km(clat, clon, lat, lon) <= radius_km
  end

  @doc false
  @spec haversine_km(float(), float(), float(), float()) :: float()
  def haversine_km(lat1, lon1, lat2, lon2) do
    phi1 = deg_to_rad(lat1)
    phi2 = deg_to_rad(lat2)
    dphi = deg_to_rad(lat2 - lat1)
    dlambda = deg_to_rad(lon2 - lon1)

    a =
      :math.sin(dphi / 2) ** 2 +
        :math.cos(phi1) * :math.cos(phi2) * :math.sin(dlambda / 2) ** 2

    2 * @earth_radius_km * :math.asin(:math.sqrt(a))
  end

  defp deg_to_rad(deg), do: deg * :math.pi() / 180.0

  @spec radius_km(keyword()) :: float()
  defp radius_km(opts) do
    case Keyword.get(opts, :radius_km, @default_radius_km) do
      n when is_integer(n) -> n * 1.0
      n when is_float(n) -> n
      _ -> @default_radius_km
    end
  end

  @spec center(keyword()) :: {float(), float()}
  defp center(opts) do
    {
      Keyword.get(opts, :lat, @project_lat),
      Keyword.get(opts, :lon, @project_lon)
    }
  end

  # Injectable observation timestamp (C6): pure/test callers can pin
  # `:observed_at` for snapshot reproducibility; otherwise it defaults to the
  # current UTC second.
  @spec observed_at(keyword()) :: DateTime.t()
  defp observed_at(opts) do
    case Keyword.get(opts, :observed_at) do
      %DateTime{} = dt -> DateTime.truncate(dt, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  # Runtime-overridable endpoint. Defaults to the live `@endpoint`; tests point
  # it at a bypass server via `Application.put_env(:prismatic_re_sources,
  # :sreality_base_url, "http://localhost:<port>")`. The live path is unchanged.
  @spec base_url() :: String.t()
  defp base_url do
    Application.get_env(:prismatic_re_sources, :sreality_base_url, @endpoint)
  end

  # Server soft errors aside, a price can arrive as int, float, or a numeric
  # STRING ("96875") — Sreality's payload is not type-stable. C2: parse numeric
  # strings rather than silently dropping the listing (which downstream reads as
  # "no price" → fewer comps). We still reject 0 and non-numeric ("cena na
  # dotaz") values.
  @spec positive_int_or_nil(term()) :: non_neg_integer() | nil
  defp positive_int_or_nil(v) when is_integer(v) and v > 0, do: v
  defp positive_int_or_nil(v) when is_float(v) and v > 0, do: round(v)

  defp positive_int_or_nil(v) when is_binary(v) do
    case Integer.parse(String.trim(v)) do
      {n, ""} when n > 0 ->
        n

      _ ->
        case Float.parse(String.trim(v)) do
          {f, ""} when f > 0 -> round(f)
          _ -> nil
        end
    end
  end

  defp positive_int_or_nil(_), do: nil

  @spec pagination_total(map()) :: integer()
  defp pagination_total(%{"pagination" => %{"total" => total}}) when is_integer(total), do: total
  defp pagination_total(_), do: 0

  @spec to_float(term()) :: float() | nil
  defp to_float(v) when is_float(v), do: v
  defp to_float(v) when is_integer(v), do: v * 1.0
  defp to_float(_), do: nil

  @spec median([number()]) :: number() | nil
  defp median([]), do: nil

  defp median(prices) do
    sorted = Enum.sort(prices)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 1 do
      Enum.at(sorted, mid)
    else
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    end
  end

  @spec mean([number()]) :: number() | nil
  defp mean([]), do: nil
  defp mean(prices), do: Float.round(Enum.sum(prices) / length(prices), 2)

  @spec min_or_nil([number()]) :: number() | nil
  defp min_or_nil([]), do: nil
  defp min_or_nil(prices), do: Enum.min(prices)

  @spec max_or_nil([number()]) :: number() | nil
  defp max_or_nil([]), do: nil
  defp max_or_nil(prices), do: Enum.max(prices)

  # Avoid leaking large/raw bodies into error tuples (and logs).
  @spec summarize_body(term()) :: term()
  defp summarize_body(body) when is_map(body), do: {:map, Map.keys(body)}
  defp summarize_body(body) when is_binary(body), do: {:binary, byte_size(body)}
  defp summarize_body(_), do: :unknown
end
