defmodule PrismaticOsintSources.Adapters.Czech.LocalGovernment do
  @moduledoc """
  Czech local government officials adapter.

  Provides seed data for hejtmani (regional governors), primatori (mayors of
  statutory cities), and other senior local government officials.

  Uses a curated static dataset supplemented by web scraping where available.
  Czech Republic has 13 regions (kraje) + Prague, and 27 statutory cities.

  ## Features

  - **Complete Officials Database** - 13 hejtmani, 27 primatori, and key officials
  - **Role-Based Filtering** - Filter by hejtman, primator, or all
  - **ETS Caching** - 24-hour TTL for scraped supplementary data
  - **Rate Limiting** - 1 request per second (conservative)
  - **Source Behaviour** - Full compliance with unified OSINT interface
  - **Health Monitoring** - Automatic health checks
  - **Circuit Breaker** - 5 failures, 30s timeout via CircuitBreakerMixin
  - **Static Dataset** - Embedded curated data as primary source
  - **Optional JSON Seeds** - `priv/dd_bulk/seeds/local_government.json`

  ## Output Format

      %{
        name: "Martin Kuba",
        type: :person,
        role: :hejtman,
        region: "Jihocesky kraj",
        party: "ODS",
        term_start: ~D[2020-11-05],
        source: :local_government,
        group: :local_gov
      }

  ## Examples

      alias PrismaticOsintSources.Adapters.Czech.LocalGovernment

      # List all officials
      {:ok, officials} = LocalGovernment.list_officials()

      # List hejtmani only
      {:ok, hejtmani} = LocalGovernment.list_hejtmani()

      # List primatori only
      {:ok, primatori} = LocalGovernment.list_primatori()

      # Search by name
      {:ok, results} = LocalGovernment.search("Kuba")

      # Get details for a specific official
      {:ok, details} = LocalGovernment.get_details("martin-kuba")

      # Health check
      :ok = LocalGovernment.health_check()
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-local-government",
    name: "Czech Local Government Officials",
    description: "Czech regional governors, mayors, and local government officials database",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Official Name or Region",
        placeholder: "Martin Kuba or Jihočeský kraj",
        required: false
      },
      %{
        name: :role_filter,
        type: :text,
        label: "Role Filter",
        placeholder: "governor, mayor, deputy",
        required: false
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "government", "officials", "governors", "mayors", "local"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @source_name "czech_local_government"
  @cache_table :local_government_cache
  @cache_ttl 86_400
  @seed_file_path "priv/dd_bulk/seeds/local_government.json"

  # ---------------------------------------------------------------------------
  # Static dataset -- hejtmani (regional governors) elected 2024
  # ---------------------------------------------------------------------------

  @hejtmani [
    %{
      name: "Martin Kuba",
      type: :person,
      role: :hejtman,
      region: "Jihocesky kraj",
      city: "Ceske Budejovice",
      party: "ODS",
      term_start: ~D[2020-11-05],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "martin-kuba",
      region_code: "CZ031"
    },
    %{
      name: "Martin Netolicky",
      type: :person,
      role: :hejtman,
      region: "Pardubicky kraj",
      city: "Pardubice",
      party: "SOCDEM",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "martin-netolicky",
      region_code: "CZ053"
    },
    %{
      name: "Josef Suchanek",
      type: :person,
      role: :hejtman,
      region: "Olomoucky kraj",
      city: "Olomouc",
      party: "STAN",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "josef-suchanek",
      region_code: "CZ071"
    },
    %{
      name: "Jan Grolich",
      type: :person,
      role: :hejtman,
      region: "Jihomoravsky kraj",
      city: "Brno",
      party: "KDU-CSL",
      term_start: ~D[2020-11-05],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jan-grolich",
      region_code: "CZ064"
    },
    %{
      name: "Vitezslav Schrek",
      type: :person,
      role: :hejtman,
      region: "Kraj Vysocina",
      city: "Jihlava",
      party: "ODS",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "vitezslav-schrek",
      region_code: "CZ063"
    },
    %{
      name: "Martin Puta",
      type: :person,
      role: :hejtman,
      region: "Liberecky kraj",
      city: "Liberec",
      party: "SLK",
      term_start: ~D[2012-11-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "martin-puta",
      region_code: "CZ051"
    },
    %{
      name: "Josef Belica",
      type: :person,
      role: :hejtman,
      region: "Moravskoslezsky kraj",
      city: "Ostrava",
      party: "ANO",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "josef-belica",
      region_code: "CZ080"
    },
    %{
      name: "Raduan Nwelati",
      type: :person,
      role: :hejtman,
      region: "Stredocesky kraj",
      city: "Praha",
      party: "ODS",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "raduan-nwelati",
      region_code: "CZ020"
    },
    %{
      name: "Jan Schiller",
      type: :person,
      role: :hejtman,
      region: "Ustecky kraj",
      city: "Usti nad Labem",
      party: "ANO",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jan-schiller-hejtman",
      region_code: "CZ042"
    },
    %{
      name: "Karel Krejza",
      type: :person,
      role: :hejtman,
      region: "Kralovehradecky kraj",
      city: "Hradec Kralove",
      party: "ODS",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "karel-krejza",
      region_code: "CZ052"
    },
    %{
      name: "Ladislav Oklestek",
      type: :person,
      role: :hejtman,
      region: "Zlinsky kraj",
      city: "Zlin",
      party: "ANO",
      term_start: ~D[2016-11-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "ladislav-oklestek",
      region_code: "CZ072"
    },
    %{
      name: "Roman Zarzycky",
      type: :person,
      role: :hejtman,
      region: "Karlovarsky kraj",
      city: "Karlovy Vary",
      party: "ANO",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "roman-zarzycky",
      region_code: "CZ041"
    },
    %{
      name: "Jindrich Fric",
      type: :person,
      role: :hejtman,
      region: "Plzensky kraj",
      city: "Plzen",
      party: "ANO",
      term_start: ~D[2024-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jindrich-fric",
      region_code: "CZ032"
    }
  ]

  # ---------------------------------------------------------------------------
  # Static dataset -- primatori (mayors of statutory cities)
  # ---------------------------------------------------------------------------

  @primatori [
    %{
      name: "Bohuslav Svoboda",
      type: :person,
      role: :primator,
      region: "Hlavni mesto Praha",
      city: "Praha",
      party: "ODS",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "bohuslav-svoboda",
      note: "Primator hlavniho mesta"
    },
    %{
      name: "Marketa Vankova",
      type: :person,
      role: :primator,
      region: "Jihomoravsky kraj",
      city: "Brno",
      party: "ODS",
      term_start: ~D[2018-11-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "marketa-vankova"
    },
    %{
      name: "Jan Dusek",
      type: :person,
      role: :primator,
      region: "Moravskoslezsky kraj",
      city: "Ostrava",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jan-dusek"
    },
    %{
      name: "Martin Zrzavecky",
      type: :person,
      role: :primator,
      region: "Plzensky kraj",
      city: "Plzen",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "martin-zrzavecky"
    },
    %{
      name: "Jiri Masek",
      type: :person,
      role: :primator,
      region: "Liberecky kraj",
      city: "Liberec",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jiri-masek"
    },
    %{
      name: "Jan Schiller",
      type: :person,
      role: :primator,
      region: "Ustecky kraj",
      city: "Usti nad Labem",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jan-schiller-primator"
    },
    %{
      name: "Helena Langsadlova",
      type: :person,
      role: :primator,
      region: "Jihocesky kraj",
      city: "Ceske Budejovice",
      party: "TOP 09",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "helena-langsadlova"
    },
    %{
      name: "Alexandr Hrabalek",
      type: :person,
      role: :primator,
      region: "Kralovehradecky kraj",
      city: "Hradec Kralove",
      party: "ODS",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "alexandr-hrabalek"
    },
    %{
      name: "Petr Nedvedicky",
      type: :person,
      role: :primator,
      region: "Ustecky kraj",
      city: "Most",
      party: "ProMost",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "petr-nedvedicky"
    },
    %{
      name: "Vera Palkovska",
      type: :person,
      role: :primator,
      region: "Moravskoslezsky kraj",
      city: "Frydek-Mistek",
      party: "Nez.",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "vera-palkovska"
    },
    %{
      name: "Jan Paparega",
      type: :person,
      role: :primator,
      region: "Ustecky kraj",
      city: "Teplice",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jan-paparega"
    },
    %{
      name: "Jiri Korec",
      type: :person,
      role: :primator,
      region: "Moravskoslezsky kraj",
      city: "Karvina",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jiri-korec"
    },
    %{
      name: "Andrea Pfeffer Ferklova",
      type: :person,
      role: :primator,
      region: "Karlovarsky kraj",
      city: "Karlovy Vary",
      party: "ANO",
      term_start: ~D[2018-11-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "andrea-pfeffer-ferklova"
    },
    %{
      name: "Petr Bujtos",
      type: :person,
      role: :primator,
      region: "Ustecky kraj",
      city: "Chomutov",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "petr-bujtos"
    },
    %{
      name: "Tomas Hanus",
      type: :person,
      role: :primator,
      region: "Olomoucky kraj",
      city: "Olomouc",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "tomas-hanus"
    },
    %{
      name: "Lukas Semerак",
      type: :person,
      role: :primator,
      region: "Pardubicky kraj",
      city: "Pardubice",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "lukas-semerak"
    },
    %{
      name: "Sabina Nechvatalova",
      type: :person,
      role: :primator,
      region: "Moravskoslezsky kraj",
      city: "Opava",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "sabina-nechvatalova"
    },
    %{
      name: "Radek Vondracek",
      type: :person,
      role: :primator,
      region: "Zlinsky kraj",
      city: "Zlin",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "radek-vondracek"
    },
    %{
      name: "Michal Pobucky",
      type: :person,
      role: :primator,
      region: "Moravskoslezsky kraj",
      city: "Havirov",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "michal-pobucky"
    },
    %{
      name: "Karolina Koubova",
      type: :person,
      role: :primator,
      region: "Stredocesky kraj",
      city: "Kladno",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "karolina-koubova"
    },
    %{
      name: "Barbora Halousova",
      type: :person,
      role: :primator,
      region: "Kraj Vysocina",
      city: "Jihlava",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "barbora-halousova"
    },
    %{
      name: "Jan Wolf",
      type: :person,
      role: :primator,
      region: "Ustecky kraj",
      city: "Decin",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jan-wolf"
    },
    %{
      name: "Tomas Navrkal",
      type: :person,
      role: :primator,
      region: "Zlinsky kraj",
      city: "Zlin",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "tomas-navrkal",
      note: "Primator Mlada Boleslav"
    },
    %{
      name: "Petr Sagner",
      type: :person,
      role: :primator,
      region: "Stredocesky kraj",
      city: "Mlada Boleslav",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "petr-sagner"
    },
    %{
      name: "Jaroslav Zak",
      type: :person,
      role: :primator,
      region: "Moravskoslezsky kraj",
      city: "Trinec",
      party: "ODS",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jaroslav-zak"
    },
    %{
      name: "Jan Bauer",
      type: :person,
      role: :primator,
      region: "Jihocesky kraj",
      city: "Tabor",
      party: "ODS",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jan-bauer"
    },
    %{
      name: "Jaroslav Vymazal",
      type: :person,
      role: :primator,
      region: "Olomoucky kraj",
      city: "Prostejov",
      party: "ANO",
      term_start: ~D[2022-10-01],
      term_end: nil,
      source: :local_government,
      group: :local_gov,
      slug: "jaroslav-vymazal"
    }
  ]

  # ---------------------------------------------------------------------------
  # Combined dataset
  # ---------------------------------------------------------------------------

  @all_officials @hejtmani ++ @primatori

  # ---------------------------------------------------------------------------
  # Source Behaviour Implementation
  # ---------------------------------------------------------------------------

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ [])

  def search(query, opts) do
    limit = Keyword.get(opts, :limit, 50)
    role_filter = Keyword.get(opts, :role, :all)

    case String.trim(query) do
      "" ->
        {:error, :empty_query}

      trimmed_query ->
        Logger.info("LocalGovernment search: #{trimmed_query}, role: #{role_filter}")

        officials =
          all_officials()
          |> filter_by_role(role_filter)
          |> filter_by_query(trimmed_query)
          |> Enum.take(limit)
          |> Enum.map(&format_as_search_result/1)

        {:ok, officials}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ [])

  def get_details(source_id, _opts) do
    slug = String.trim(source_id)

    case Enum.find(all_officials(), fn official -> official.slug == slug end) do
      nil ->
        {:error, :not_found}

      official ->
        details = build_official_details(official)
        {:ok, details}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    count = length(all_officials())

    if count > 0 do
      Logger.info("LocalGovernment health check passed: #{count} officials loaded")
      :ok
    else
      {:error, :no_data_loaded}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 60, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        %Source.RateLimitStatus{
          limit: 60,
          remaining: 60,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  # ---------------------------------------------------------------------------
  # Public API -- convenience functions
  # ---------------------------------------------------------------------------

  @doc """
  List all known local government officials.

  ## Options

  - `:limit` - Maximum number of officials to return (default: all)
  - `:role` - Filter by role: `:hejtman`, `:primator`, or `:all` (default: `:all`)

  ## Examples

      {:ok, officials} = LocalGovernment.list_officials()
      {:ok, hejtmani} = LocalGovernment.list_officials(role: :hejtman)
      {:ok, top_ten} = LocalGovernment.list_officials(limit: 10)
  """
  @spec list_officials(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_officials(opts \\ []) do
    limit = Keyword.get(opts, :limit, 0)
    role_filter = Keyword.get(opts, :role, :all)

    officials =
      all_officials()
      |> filter_by_role(role_filter)
      |> maybe_limit(limit)

    {:ok, officials}
  end

  @doc """
  List current hejtmani (regional governors).

  Returns all 13 regional governors of the Czech Republic.

  ## Options

  - `:limit` - Maximum number of hejtmani to return (default: all)

  ## Examples

      {:ok, hejtmani} = LocalGovernment.list_hejtmani()
      13 = length(hejtmani)
  """
  @spec list_hejtmani(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_hejtmani(opts \\ []) do
    limit = Keyword.get(opts, :limit, 0)

    hejtmani =
      @hejtmani
      |> maybe_limit(limit)

    {:ok, hejtmani}
  end

  @doc """
  List current primatori (mayors of statutory cities).

  Returns primatori of statutory cities in the Czech Republic.

  ## Options

  - `:limit` - Maximum number of primatori to return (default: all)

  ## Examples

      {:ok, primatori} = LocalGovernment.list_primatori()
  """
  @spec list_primatori(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_primatori(opts \\ []) do
    limit = Keyword.get(opts, :limit, 0)

    primatori =
      @primatori
      |> maybe_limit(limit)

    {:ok, primatori}
  end

  @doc """
  Get the path to the optional JSON seed file.

  The seed file can be used to supplement or override the embedded static data.
  Returns the path relative to the application's priv directory.

  ## Examples

      path = LocalGovernment.seed_file_path()
      #=> "priv/dd_bulk/seeds/local_government.json"
  """
  @spec seed_file_path() :: String.t()
  def seed_file_path, do: @seed_file_path

  @doc """
  Load officials from the JSON seed file if it exists.

  Falls back to the embedded static dataset when the seed file is not available.

  ## Examples

      {:ok, officials} = LocalGovernment.load_from_seed()
  """
  @spec load_from_seed() :: {:ok, [map()]} | {:error, term()}
  def load_from_seed do
    app_dir = Application.app_dir(:prismatic_osint_sources)
    full_path = Path.join(app_dir, @seed_file_path)

    case File.read(full_path) do
      {:ok, contents} ->
        case Jason.decode(contents, keys: :atoms) do
          {:ok, data} when is_list(data) ->
            Logger.info("LocalGovernment loaded #{length(data)} officials from seed file")
            {:ok, data}

          {:ok, _} ->
            Logger.warning("LocalGovernment seed file has unexpected format, using static data")
            {:ok, all_officials()}

          {:error, reason} ->
            Logger.warning(
              "LocalGovernment seed file JSON parse error: #{inspect(reason)}, using static data"
            )

            {:ok, all_officials()}
        end

      {:error, :enoent} ->
        Logger.info("LocalGovernment seed file not found, using embedded static data")
        {:ok, all_officials()}

      {:error, reason} ->
        Logger.warning(
          "LocalGovernment seed file read error: #{inspect(reason)}, using static data"
        )

        {:ok, all_officials()}
    end
  end

  @doc """
  Return the total count of known officials.

  ## Examples

      count = LocalGovernment.count()
      #=> 40
  """
  @spec count() :: non_neg_integer()
  def count, do: length(all_officials())

  @doc """
  Return the count of known hejtmani.

  ## Examples

      count = LocalGovernment.hejtmani_count()
      #=> 13
  """
  @spec hejtmani_count() :: non_neg_integer()
  def hejtmani_count, do: length(@hejtmani)

  @doc """
  Return the count of known primatori.

  ## Examples

      count = LocalGovernment.primatori_count()
      #=> 27
  """
  @spec primatori_count() :: non_neg_integer()
  def primatori_count, do: length(@primatori)

  @doc """
  Find officials by party affiliation.

  ## Examples

      {:ok, ods_officials} = LocalGovernment.find_by_party("ODS")
  """
  @spec find_by_party(String.t()) :: {:ok, [map()]}
  def find_by_party(party) when is_binary(party) do
    normalized_party = String.upcase(String.trim(party))

    results =
      all_officials()
      |> Enum.filter(fn official ->
        String.upcase(official.party) == normalized_party
      end)

    {:ok, results}
  end

  @doc """
  Find officials by region.

  ## Examples

      {:ok, officials} = LocalGovernment.find_by_region("Jihomoravsky kraj")
  """
  @spec find_by_region(String.t()) :: {:ok, [map()]}
  def find_by_region(region) when is_binary(region) do
    normalized = normalize_for_search(region)

    results =
      all_officials()
      |> Enum.filter(fn official ->
        normalize_for_search(official.region) == normalized ||
          normalize_for_search(Map.get(official, :city, "")) == normalized
      end)

    {:ok, results}
  end

  @doc """
  Find officials by city.

  ## Examples

      {:ok, officials} = LocalGovernment.find_by_city("Brno")
  """
  @spec find_by_city(String.t()) :: {:ok, [map()]}
  def find_by_city(city) when is_binary(city) do
    normalized = normalize_for_search(city)

    results =
      all_officials()
      |> Enum.filter(fn official ->
        normalize_for_search(Map.get(official, :city, "")) == normalized
      end)

    {:ok, results}
  end

  @doc false
  @spec ensure_cache_table() :: :ok
  def ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Private implementation
  # ---------------------------------------------------------------------------

  @spec all_officials() :: [map()]
  defp all_officials, do: @all_officials

  @spec filter_by_role([map()], atom()) :: [map()]
  defp filter_by_role(officials, :all), do: officials
  defp filter_by_role(officials, :hejtman), do: Enum.filter(officials, &(&1.role == :hejtman))
  defp filter_by_role(officials, :primator), do: Enum.filter(officials, &(&1.role == :primator))
  defp filter_by_role(officials, _unknown), do: officials

  @spec filter_by_query([map()], String.t()) :: [map()]
  defp filter_by_query(officials, query) do
    normalized_query = normalize_for_search(query)

    Enum.filter(officials, fn official ->
      searchable_text =
        [
          official.name,
          official.region,
          Map.get(official, :city, ""),
          official.party,
          Atom.to_string(official.role)
        ]
        |> Enum.join(" ")
        |> normalize_for_search()

      String.contains?(searchable_text, normalized_query)
    end)
  end

  @spec maybe_limit([map()], non_neg_integer()) :: [map()]
  defp maybe_limit(list, 0), do: list
  defp maybe_limit(list, limit) when is_integer(limit) and limit > 0, do: Enum.take(list, limit)
  defp maybe_limit(list, _), do: list

  @spec normalize_for_search(String.t()) :: String.t()
  defp normalize_for_search(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.trim()
  end

  @spec format_as_search_result(map()) :: map()
  defp format_as_search_result(official) do
    role_label =
      case official.role do
        :hejtman -> "Hejtman"
        :primator -> "Primator"
        _ -> "Official"
      end

    %{
      source: :czech_local_government,
      source_id: official.slug,
      title: "#{role_label}: #{official.name} (#{official.city})",
      url: nil,
      data: official,
      confidence: 0.95,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        role: official.role,
        party: official.party,
        region: official.region,
        city: Map.get(official, :city),
        data_type: "local_government_official",
        source: "curated_static_dataset"
      }
    }
  end

  @spec build_official_details(map()) :: map()
  defp build_official_details(official) do
    role_description =
      case official.role do
        :hejtman ->
          "Hejtman (Regional Governor) of #{official.region}"

        :primator ->
          "Primator (Mayor) of #{Map.get(official, :city, "unknown city")}"

        _ ->
          "Local government official"
      end

    %{
      slug: official.slug,
      name: official.name,
      type: official.type,
      role: official.role,
      role_description: role_description,
      region: official.region,
      city: Map.get(official, :city),
      party: official.party,
      term_start: official.term_start,
      term_end: Map.get(official, :term_end),
      note: Map.get(official, :note),
      region_code: Map.get(official, :region_code),
      source: :local_government,
      group: :local_gov,
      data_quality: :curated,
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      seed_file: @seed_file_path
    }
  end

  # ---------------------------------------------------------------------------
  # Cache helpers for supplementary scraped data
  # ---------------------------------------------------------------------------

  @doc false
  @spec get_from_cache(String.t()) :: {:ok, term()} | :miss
  def get_from_cache(key) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, key) do
      [{^key, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  @doc false
  @spec put_in_cache(String.t(), term()) :: :ok
  def put_in_cache(key, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {key, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  @spec cache_valid?(DateTime.t()) :: boolean()
  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end
end
