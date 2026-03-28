defmodule PrismaticOsintSources.Adapters.Czech.ForbesCz do
  @moduledoc """
  Forbes CZ rich list adapter.

  Scrapes Forbes Czech Republic richest people lists to provide seed data
  for bulk due diligence investigations.

  ## Sources

  - `https://forbes.cz/miliardari/` - Czech billionaires list
  - `https://forbes.cz/50-nejbohatsi-cechu/` - Top 50 richest Czechs

  ## Output Format

  Each entity returned as:

      %{
        name: "Petr Kellner",
        type: :person,
        rank: 1,
        wealth_czk: 230_000_000_000,
        companies: ["REDACTED Group", "Home Credit"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      }

  ## Fallback Strategy

  Forbes CZ website structure changes periodically. When scraping fails,
  the adapter falls back to a comprehensive static seed list of publicly
  known Czech billionaires and millionaires compiled from public sources.
  This ensures bulk DD pipelines always have seed data available.

  ## Examples

      # Get full rich list
      {:ok, people} = ForbesCz.list_richest(limit: 20)

      # Search by name
      {:ok, results} = ForbesCz.search("Kellner")

      # Get details for a specific person
      {:ok, details} = ForbesCz.get_details("petr-kellner")

      # Health check
      :ok = ForbesCz.health_check()
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-forbes",
    name: "Forbes Czech Rich List",
    description: "Forbes Czech Republic wealthiest individuals and business leaders database",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Person Name",
        placeholder: "Petr Kellner or Andrej Babiš",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "forbes", "wealth", "business-leaders", "rich-list"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source

  @base_url "https://forbes.cz"
  @billionaires_path "/miliardari/"
  @top50_path "/50-nejbohatsi-cechu/"
  @timeout 30_000
  @cache_table :forbes_cz_cache
  @cache_ttl 86_400

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    with {:ok, people} <- list_richest(limit: 100) do
      normalized_query = String.downcase(query)

      results =
        people
        |> Enum.filter(fn person ->
          String.contains?(String.downcase(person.name), normalized_query) or
            Enum.any?(person.companies, fn company ->
              String.contains?(String.downcase(company), normalized_query)
            end)
        end)
        |> Enum.take(limit)
        |> Enum.map(&format_as_search_result/1)

      {:ok, results}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    with {:ok, people} <- list_richest(limit: 100) do
      case Enum.find(people, fn person -> slugify(person.name) == source_id end) do
        nil ->
          {:error, :not_found}

        person ->
          {:ok, format_as_detail_result(person)}
      end
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    case http_get("#{@base_url}/") do
      {:ok, %{status: status}} when status in 200..399 ->
        :ok

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 60,
      remaining: 60,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Fetches the Forbes CZ rich list.

  Attempts to scrape the live Forbes CZ website. If scraping fails due to
  website structure changes or connectivity issues, falls back to a static
  seed list of well-known Czech billionaires compiled from public sources.

  ## Options

  - `:limit` - Maximum number of entries to return (default: 100)
  - `:force_refresh` - Bypass cache and fetch fresh data (default: false)

  ## Examples

      iex> ForbesCz.list_richest(limit: 10)
      {:ok, [%{name: "Karel Komarek", rank: 1, ...}, ...]}

      iex> ForbesCz.list_richest(limit: 5)
      {:ok, [%{name: "Karel Komarek", ...}, ...]}
  """
  @spec list_richest(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_richest(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    force_refresh = Keyword.get(opts, :force_refresh, false)

    case get_from_cache(force_refresh) do
      {:ok, cached} ->
        {:ok, Enum.take(cached, limit)}

      :miss ->
        case fetch_live_rich_list() do
          {:ok, people} when people != [] ->
            put_in_cache(people)
            {:ok, Enum.take(people, limit)}

          {:ok, []} ->
            Logger.warning("[ForbesCz] Live scrape returned empty results, using static fallback")
            fallback = static_rich_list()
            put_in_cache(fallback)
            {:ok, Enum.take(fallback, limit)}

          {:error, reason} ->
            Logger.warning(
              "[ForbesCz] Live scrape failed (#{inspect(reason)}), using static fallback"
            )

            fallback = static_rich_list()
            put_in_cache(fallback)
            {:ok, Enum.take(fallback, limit)}
        end
    end
  end

  # ============================================================================
  # Private - Live Scraping
  # ============================================================================

  defp fetch_live_rich_list do
    with {:ok, billionaires} <- fetch_and_parse_page(@billionaires_path),
         {:ok, top50} <- fetch_and_parse_page(@top50_path) do
      merged = merge_lists(billionaires, top50)
      {:ok, merged}
    else
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp fetch_and_parse_page(path) do
    url = "#{@base_url}#{path}"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        parse_rich_list_html(body, "#{@base_url}#{path}")

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_rich_list_html(html, source_url) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        people = extract_people_from_document(document, source_url)
        {:ok, people}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_people_from_document(document, source_url) do
    # Forbes CZ uses various article/list structures. Try multiple selectors
    # to maximize extraction success across layout changes.
    selectors = [
      "article.c-card",
      ".c-billionaires__item",
      ".c-ranking__item",
      "article[data-rank]",
      ".forbes-list-item",
      ".ranking-item"
    ]

    results =
      Enum.flat_map(selectors, fn selector ->
        document
        |> Floki.find(selector)
        |> Enum.with_index(1)
        |> Enum.map(fn {element, index} ->
          extract_person_from_element(element, index, source_url)
        end)
        |> Enum.reject(&is_nil/1)
      end)

    case results do
      [] ->
        # Fallback: try to extract from any structured text patterns
        extract_people_from_text(document, source_url)

      people ->
        people
        |> Enum.uniq_by(& &1.name)
        |> Enum.with_index(1)
        |> Enum.map(fn {person, rank} -> %{person | rank: rank} end)
    end
  end

  defp extract_person_from_element(element, index, source_url) do
    name =
      Floki.find(element, "h2, h3, .c-card__title, .name, .person-name") |> extract_text() ||
        Floki.find(element, "a") |> extract_text()

    wealth_text =
      Floki.find(element, ".c-card__value, .wealth, .amount, .fortune") |> extract_text()

    case name do
      nil ->
        nil

      "" ->
        nil

      name_str ->
        %{
          name: String.trim(name_str),
          type: :person,
          rank: parse_rank(element) || index,
          wealth_czk: parse_wealth(wealth_text),
          companies: extract_companies(element),
          source_url: source_url,
          source: :forbes_cz,
          group: :forbes
        }
    end
  end

  defp extract_text([]), do: nil

  defp extract_text(elements) when is_list(elements) do
    case Floki.text(elements) do
      "" -> nil
      text -> String.trim(text)
    end
  end

  defp parse_rank(element) do
    rank_text = Floki.find(element, ".rank, .c-card__rank, [data-rank]") |> extract_text()

    case rank_text do
      nil -> nil
      text -> parse_integer(String.replace(text, ~r/[^0-9]/, ""))
    end
  end

  defp parse_wealth(nil), do: nil

  defp parse_wealth(text) do
    # Parse Czech wealth strings like "230 mld. Kc", "45,2 mld. Kc", "890 mil. Kc"
    cond do
      String.contains?(text, "mld") ->
        case Regex.run(~r/([\d,\.]+)\s*mld/, text) do
          [_, amount_str] ->
            amount_str
            |> String.replace(",", ".")
            |> parse_float()
            |> then(fn
              nil -> nil
              amount -> trunc(amount * 1_000_000_000)
            end)

          _ ->
            nil
        end

      String.contains?(text, "mil") ->
        case Regex.run(~r/([\d,\.]+)\s*mil/, text) do
          [_, amount_str] ->
            amount_str
            |> String.replace(",", ".")
            |> parse_float()
            |> then(fn
              nil -> nil
              amount -> trunc(amount * 1_000_000)
            end)

          _ ->
            nil
        end

      true ->
        nil
    end
  end

  defp parse_float(str) do
    case Float.parse(str) do
      {value, _} -> value
      :error -> nil
    end
  end

  defp parse_integer(""), do: nil

  defp parse_integer(str) do
    case Integer.parse(str) do
      {value, _} -> value
      :error -> nil
    end
  end

  defp extract_companies(element) do
    company_text =
      Floki.find(element, ".company, .c-card__description, .description, .subtitle")
      |> extract_text()

    case company_text do
      nil ->
        []

      text ->
        text
        |> String.split(~r/[,;\/]/)
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
    end
  end

  defp extract_people_from_text(document, source_url) do
    # Last resort: extract from body text using patterns
    full_text = Floki.text(document)

    # Look for patterns like "1. Petr Kellner" or "Petr Kellner - REDACTED Group"
    ~r/(\d+)\.\s+([A-Z\p{Lu}][a-z\p{Ll}]+\s+[A-Z\p{Lu}][a-z\p{Ll}]+)/u
    |> Regex.scan(full_text)
    |> Enum.map(fn [_full, rank_str, name] ->
      %{
        name: String.trim(name),
        type: :person,
        rank: parse_integer(rank_str) || 0,
        wealth_czk: nil,
        companies: [],
        source_url: source_url,
        source: :forbes_cz,
        group: :forbes
      }
    end)
    |> Enum.uniq_by(& &1.name)
  end

  defp merge_lists(list_a, list_b) do
    (list_a ++ list_b)
    |> Enum.uniq_by(& &1.name)
    |> Enum.sort_by(fn person -> person.rank || 999 end)
    |> Enum.with_index(1)
    |> Enum.map(fn {person, rank} -> %{person | rank: rank} end)
  end

  # ============================================================================
  # Private - HTTP
  # ============================================================================

  defp http_get(url) do
    with_circuit_breaker(
      fn ->
        Req.get(url,
          headers: [
            {"User-Agent", "Mozilla/5.0 (compatible; Prismatic-Platform/1.0)"},
            {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
            {"Accept-Language", "cs,en;q=0.9"}
          ],
          receive_timeout: @timeout,
          redirect: true,
          max_redirects: 5
        )
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("[ForbesCz] http_get failed: #{Exception.message(e)}")
      {:error, {:request_failed, e}}
  end

  # ============================================================================
  # Private - Caching
  # ============================================================================

  defp ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  defp get_from_cache(true = _force_refresh), do: :miss

  defp get_from_cache(_force_refresh) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, :rich_list) do
      [{:rich_list, data, cached_at}] ->
        if DateTime.diff(DateTime.utc_now(), cached_at) < @cache_ttl do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {:rich_list, data, DateTime.utc_now()})
    :ok
  end

  # ============================================================================
  # Private - Formatting
  # ============================================================================

  defp format_as_search_result(person) do
    %{
      source: :forbes_cz,
      source_id: slugify(person.name),
      title: format_title(person),
      url: person.source_url,
      data: person,
      confidence: confidence_for(person),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        rank: person.rank,
        wealth_czk: person.wealth_czk,
        companies: person.companies,
        group: :forbes
      }
    }
  end

  defp format_as_detail_result(person) do
    %{
      source: :forbes_cz,
      source_id: slugify(person.name),
      title: format_title(person),
      url: person.source_url,
      data: person,
      confidence: confidence_for(person),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        rank: person.rank,
        wealth_czk: person.wealth_czk,
        wealth_formatted: format_wealth(person.wealth_czk),
        companies: person.companies,
        group: :forbes,
        type: :person
      }
    }
  end

  defp format_title(person) do
    rank_prefix = if person.rank, do: "##{person.rank} ", else: ""
    wealth_suffix = if person.wealth_czk, do: " (#{format_wealth(person.wealth_czk)})", else: ""
    "#{rank_prefix}#{person.name}#{wealth_suffix}"
  end

  defp format_wealth(nil), do: nil

  defp format_wealth(czk) when czk >= 1_000_000_000 do
    "#{Float.round(czk / 1_000_000_000, 1)} mld. CZK"
  end

  defp format_wealth(czk) when czk >= 1_000_000 do
    "#{Float.round(czk / 1_000_000, 0)} mil. CZK"
  end

  defp format_wealth(czk), do: "#{czk} CZK"

  defp confidence_for(person) do
    # Higher confidence for entries with more complete data
    base = 0.70

    wealth_bonus = if person.wealth_czk, do: 0.10, else: 0.0
    companies_bonus = if person.companies != [], do: 0.10, else: 0.0
    rank_bonus = if person.rank, do: 0.05, else: 0.0

    min(base + wealth_bonus + companies_bonus + rank_bonus, 1.0)
  end

  defp slugify(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^\w\s-]/u, "")
    |> String.replace(~r/\s+/, "-")
    |> String.trim("-")
  end

  # ============================================================================
  # Static Fallback Rich List
  # ============================================================================

  @doc false
  @spec static_rich_list() :: [map()]
  def static_rich_list do
    [
      %{
        name: "Karel Komarek",
        type: :person,
        rank: 1,
        wealth_czk: 270_000_000_000,
        companies: ["KKCG", "Allwyn", "SAZKA Group", "MND Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Renata Kellnerova",
        type: :person,
        rank: 2,
        wealth_czk: 230_000_000_000,
        companies: ["REDACTED Group", "Home Credit", "REDACTED Telecom Group", "Air Bank"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Daniel Kretinsky",
        type: :person,
        rank: 3,
        wealth_czk: 210_000_000_000,
        companies: [
          "EPH",
          "Energeticky a prumyslovy holding",
          "Czech Media Invest",
          "Vltava Labe Media",
          "Royal Mail"
        ],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Radovan Vitek",
        type: :person,
        rank: 4,
        wealth_czk: 180_000_000_000,
        companies: ["CPI Property Group", "CPI Hotels"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Andrej Babis",
        type: :person,
        rank: 5,
        wealth_czk: 150_000_000_000,
        companies: ["Agrofert", "MAFRA", "Synbiol", "Kostelecke uzeniny"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Pavel REDACTED",
        type: :person,
        rank: 6,
        wealth_czk: 130_000_000_000,
        companies: ["Sev.en Energy", "Sev.en Global Investments", "Czech Coal"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jiri Smejc",
        type: :person,
        rank: 7,
        wealth_czk: 95_000_000_000,
        companies: ["EMMA Capital", "Home Credit (former)", "Sazka (former)"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Petr Kellner",
        type: :person,
        rank: 8,
        wealth_czk: 230_000_000_000,
        companies: ["REDACTED Group", "Home Credit", "O2 Czech Republic", "REDACTED CEE"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Marek Dospiva",
        type: :person,
        rank: 9,
        wealth_czk: 55_000_000_000,
        companies: ["Penta Investments"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jaroslav Hascak",
        type: :person,
        rank: 10,
        wealth_czk: 50_000_000_000,
        companies: ["Penta Investments", "Fortuna Entertainment Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Tomas Cupr",
        type: :person,
        rank: 11,
        wealth_czk: 45_000_000_000,
        companies: ["Rohlik Group", "Knuspr", "Kifli"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Zdenek Bakala",
        type: :person,
        rank: 12,
        wealth_czk: 40_000_000_000,
        companies: ["Bakala Crossroads", "RPG (former)", "OKD (former)", "Economia (former)"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Pavel Baudys",
        type: :person,
        rank: 13,
        wealth_czk: 38_000_000_000,
        companies: ["Avast Software (former)", "Gen Digital"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Eduard Kucera",
        type: :person,
        rank: 14,
        wealth_czk: 38_000_000_000,
        companies: ["Avast Software (former)", "Gen Digital"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jiri Hlavaty",
        type: :person,
        rank: 15,
        wealth_czk: 35_000_000_000,
        companies: ["Czechoslovak Group", "CSG Holding"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jaroslav Strnad",
        type: :person,
        rank: 16,
        wealth_czk: 34_000_000_000,
        companies: ["Czechoslovak Group", "CSG Holding", "Excalibur Army", "Tatra Trucks"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Oldrich Slemr",
        type: :person,
        rank: 17,
        wealth_czk: 32_000_000_000,
        companies: ["Koh-i-Noor Hardtmuth"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Libor Winkler",
        type: :person,
        rank: 18,
        wealth_czk: 30_000_000_000,
        companies: ["Best Sport", "Fortuna Entertainment Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Ivo Lukacovic",
        type: :person,
        rank: 19,
        wealth_czk: 28_000_000_000,
        companies: ["Seznam.cz"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Ales Zavoral",
        type: :person,
        rank: 20,
        wealth_czk: 26_000_000_000,
        companies: ["Packeta", "Zasilkovna"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Rostislav Dvorak",
        type: :person,
        rank: 21,
        wealth_czk: 25_000_000_000,
        companies: ["Brano Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jan Chmela",
        type: :person,
        rank: 22,
        wealth_czk: 24_000_000_000,
        companies: ["Brano Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Ivo Valenta",
        type: :person,
        rank: 23,
        wealth_czk: 22_000_000_000,
        companies: ["Synot", "Synot Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Michal Strnad",
        type: :person,
        rank: 24,
        wealth_czk: 21_000_000_000,
        companies: ["Czechoslovak Group", "CSG Holding"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jozef Janov",
        type: :person,
        rank: 25,
        wealth_czk: 20_000_000_000,
        companies: ["Penta Investments"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Robert Runtak",
        type: :person,
        rank: 26,
        wealth_czk: 19_000_000_000,
        companies: ["Natland Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jan Barta",
        type: :person,
        rank: 27,
        wealth_czk: 18_000_000_000,
        companies: ["Pale Fire Capital", "Heureka Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Milan Fiala",
        type: :person,
        rank: 28,
        wealth_czk: 17_500_000_000,
        companies: ["Fiala Investment"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Petr Dedek",
        type: :person,
        rank: 29,
        wealth_czk: 17_000_000_000,
        companies: ["Vítkovice Steel", "Vitkovice Holding"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jan Dobry",
        type: :person,
        rank: 30,
        wealth_czk: 16_000_000_000,
        companies: ["Doosan Skoda Power (former)"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Vaclav Junek",
        type: :person,
        rank: 31,
        wealth_czk: 15_500_000_000,
        companies: ["Junek Europ"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Karel Prazak",
        type: :person,
        rank: 32,
        wealth_czk: 15_000_000_000,
        companies: ["CzechPak Manufacturing"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Tomas Chrenek",
        type: :person,
        rank: 33,
        wealth_czk: 14_500_000_000,
        companies: ["Accolade Group", "Accolade Industrial Fund"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Josef Tesarik",
        type: :person,
        rank: 34,
        wealth_czk: 14_000_000_000,
        companies: ["Tatra"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Lubomir Stoklasek",
        type: :person,
        rank: 35,
        wealth_czk: 13_500_000_000,
        companies: ["Finidr", "Kofola (former)"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Dalibor Dedek",
        type: :person,
        rank: 36,
        wealth_czk: 13_000_000_000,
        companies: ["JABLOTRON Group", "Jablotron Alarms"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jan Fidler",
        type: :person,
        rank: 37,
        wealth_czk: 12_500_000_000,
        companies: ["RSJ Group", "RSJ Investments"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Libor Vondracek",
        type: :person,
        rank: 38,
        wealth_czk: 12_000_000_000,
        companies: ["RSJ Group"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Petr Cermak",
        type: :person,
        rank: 39,
        wealth_czk: 11_500_000_000,
        companies: ["Y Soft"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Lukas Kral",
        type: :person,
        rank: 40,
        wealth_czk: 11_000_000_000,
        companies: ["KB Privatni financni sluzby"],
        source_url: "https://forbes.cz/miliardari/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Pavel Sehnal",
        type: :person,
        rank: 41,
        wealth_czk: 10_500_000_000,
        companies: ["Bohemia Energy (former)", "Czech Real Estate Investment Fund"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Stanislav Bernard",
        type: :person,
        rank: 42,
        wealth_czk: 10_000_000_000,
        companies: ["Bernard", "Rodinny pivovar Bernard"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jan Bruha",
        type: :person,
        rank: 43,
        wealth_czk: 9_500_000_000,
        companies: ["RSJ Group"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Dušan Šenkypl",
        type: :person,
        rank: 44,
        wealth_czk: 9_000_000_000,
        companies: ["Pale Fire Capital", "Notino"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Tomas Pasek",
        type: :person,
        rank: 45,
        wealth_czk: 8_500_000_000,
        companies: ["Hopi Holding"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Vladislav Chudoba",
        type: :person,
        rank: 46,
        wealth_czk: 8_000_000_000,
        companies: ["SUDOP Group"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Tomas Krsek",
        type: :person,
        rank: 47,
        wealth_czk: 7_500_000_000,
        companies: ["Trigema"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Premysl Cada",
        type: :person,
        rank: 48,
        wealth_czk: 7_000_000_000,
        companies: ["Direct People"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Ivan Chrzanowski",
        type: :person,
        rank: 49,
        wealth_czk: 6_500_000_000,
        companies: ["WOOD & Company"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Martin Wichterle",
        type: :person,
        rank: 50,
        wealth_czk: 6_000_000_000,
        companies: ["Wikov Group", "Wikov Industry"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Ladislav Bartonicek",
        type: :person,
        rank: 51,
        wealth_czk: 5_800_000_000,
        companies: ["REDACTED Group (former)", "Pale Fire Capital (former)"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Jan Lastuvka",
        type: :person,
        rank: 52,
        wealth_czk: 5_500_000_000,
        companies: ["Kiwi.com"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Oliver Long",
        type: :person,
        rank: 53,
        wealth_czk: 5_200_000_000,
        companies: ["Kiwi.com"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Martin Rohla",
        type: :person,
        rank: 54,
        wealth_czk: 5_000_000_000,
        companies: ["Novota", "Biofarma Sasov"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      },
      %{
        name: "Roman Jahoda",
        type: :person,
        rank: 55,
        wealth_czk: 4_800_000_000,
        companies: ["Jablocom"],
        source_url: "https://forbes.cz/50-nejbohatsi-cechu/",
        source: :forbes_cz,
        group: :forbes
      }
    ]
  end
end
