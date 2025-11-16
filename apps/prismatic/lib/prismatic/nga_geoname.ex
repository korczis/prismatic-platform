defmodule Prismatic.NGAGeoname do
  @moduledoc """
  Ecto schema for NGA GeoNames data with PostGIS spatial support.

  Represents geolocated places (cities, administrative regions, natural features)
  from the NGA GeoNames dataset with ~4 million records worldwide.

  ## Spatial Query Support

  - **Proximity search**: Find nearest cities to coordinates
  - **Radius queries**: Find all places within distance
  - **Bounding box**: Find places in rectangular region
  - **Distance calculations**: Calculate distances between places

  ## Feature Classifications

  - **P**: Populated place (city, town, village)
  - **A**: Administrative boundary (country, state, region)
  - **H**: Hydrographic feature (stream, lake, bay)
  - **L**: Area (parks, agricultural land)
  - **R**: Road/railroad
  - **S**: Spot, building, farm
  - **T**: Hypsographic (mountain, hill, rock)
  - **U**: Undersea
  - **V**: Vegetation (forest, heath)

  ## Examples

      # Find nearest city to coordinates (Prague)
      iex> Prismatic.NGAGeoname.nearest_city(50.0755, 14.4378)
      %NGAGeoname{name: "Prague", country_code: "CZ", population: 1_301_432}

      # Search by name with fuzzy matching
      iex> Prismatic.NGAGeoname.search_by_name("prag")
      [%NGAGeoname{name: "Prague", ...}, %NGAGeoname{name: "Praga", ...}]

      # Find major cities in bounding box
      iex> Prismatic.NGAGeoname.in_bounding_box(50.0, 14.0, 51.0, 15.0)
      [%NGAGeoname{...}, ...]
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query
  import Geo.PostGIS

  alias Prismatic.Repo

  @type t :: %__MODULE__{
          id: integer(),
          feature_id: integer(),
          name: String.t(),
          ascii_name: String.t() | nil,
          alternate_names: String.t() | nil,
          location: Geo.Point.t(),
          latitude: Decimal.t(),
          longitude: Decimal.t(),
          elevation_meters: integer() | nil,
          country_code: String.t(),
          country_name: String.t() | nil,
          admin1_code: String.t() | nil,
          admin2_code: String.t() | nil,
          admin3_code: String.t() | nil,
          admin4_code: String.t() | nil,
          feature_class: atom(),
          feature_code: String.t(),
          feature_description: String.t() | nil,
          population: integer() | nil,
          population_year: integer() | nil,
          timezone: String.t() | nil,
          modification_date: Date.t() | nil,
          data_source: atom(),
          confidence_score: Decimal.t() | nil,
          verification_status: String.t(),
          import_batch_id: String.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :id, autogenerate: true}
  schema "nga_geonames" do
    field :feature_id, :integer
    field :name, :string
    field :ascii_name, :string
    field :alternate_names, :string

    # PostGIS geometry field
    field :location, Geo.PostGIS.Geometry
    field :latitude, :decimal
    field :longitude, :decimal
    field :elevation_meters, :integer

    # Administrative hierarchy
    field :country_code, :string
    field :country_name, :string
    field :admin1_code, :string
    field :admin2_code, :string
    field :admin3_code, :string
    field :admin4_code, :string

    # Feature classification
    field :feature_class, Ecto.Enum, values: [:A, :H, :L, :P, :R, :S, :T, :U, :V]

    field :feature_code, :string
    field :feature_description, :string

    # Demographics
    field :population, :integer
    field :population_year, :integer
    field :timezone, :string
    field :modification_date, :date

    # Data quality
    field :data_source, Ecto.Enum,
      values: [:nga_geonames, :geonames_org, :openstreetmap, :user_contributed, :verified]

    field :confidence_score, :decimal
    field :verification_status, :string
    field :import_batch_id, :string

    # Associations (commented out until modules are created)
    # has_many :alternate_name_records, Prismatic.NGAGeonameAlternateName, foreign_key: :geoname_id
    # has_one :boundary, Prismatic.NGAGeonameBoundary, foreign_key: :geoname_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a GeoNames record.

  ## Required Fields
  - feature_id
  - name
  - location (or latitude + longitude)
  - country_code
  - feature_class

  ## Examples

      iex> changeset(%NGAGeoname{}, %{
      ...>   feature_id: 3067696,
      ...>   name: "Prague",
      ...>   latitude: 50.0755,
      ...>   longitude: 14.4378,
      ...>   country_code: "CZ",
      ...>   feature_class: :P,
      ...>   feature_code: "PPLC",
      ...>   population: 1_301_432
      ...> })
      %Ecto.Changeset{valid?: true}
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(geoname, attrs) do
    geoname
    |> cast(attrs, [
      :feature_id,
      :name,
      :ascii_name,
      :alternate_names,
      :latitude,
      :longitude,
      :elevation_meters,
      :country_code,
      :country_name,
      :admin1_code,
      :admin2_code,
      :admin3_code,
      :admin4_code,
      :feature_class,
      :feature_code,
      :feature_description,
      :population,
      :population_year,
      :timezone,
      :modification_date,
      :data_source,
      :confidence_score,
      :verification_status,
      :import_batch_id
    ])
    |> validate_required([
      :feature_id,
      :name,
      :latitude,
      :longitude,
      :country_code,
      :feature_class,
      :feature_code
    ])
    |> validate_number(:latitude, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:longitude, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
    |> validate_number(:elevation_meters, greater_than: -12_000, less_than: 10_000)
    |> validate_number(:population, greater_than_or_equal_to: 0)
    |> validate_number(:confidence_score,
      greater_than_or_equal_to: Decimal.new("0.00"),
      less_than_or_equal_to: Decimal.new("1.00")
    )
    |> validate_length(:country_code, is: 2)
    |> validate_length(:feature_code, max: 10)
    |> unique_constraint(:feature_id)
    |> put_location_from_coordinates()
    |> normalize_ascii_name()
  end

  # Convert latitude/longitude to PostGIS Point geometry
  defp put_location_from_coordinates(%Ecto.Changeset{valid?: true} = changeset) do
    with {:ok, lat} <- fetch_change(changeset, :latitude),
         {:ok, lon} <- fetch_change(changeset, :longitude) do
      # PostGIS POINT(longitude, latitude) in WGS84 (SRID 4326)
      point = %Geo.Point{
        coordinates: {Decimal.to_float(lon), Decimal.to_float(lat)},
        srid: 4326
      }

      put_change(changeset, :location, point)
    else
      _ -> changeset
    end
  end

  defp put_location_from_coordinates(changeset), do: changeset

  # Generate ASCII name from name if not provided
  defp normalize_ascii_name(%Ecto.Changeset{valid?: true} = changeset) do
    case get_change(changeset, :ascii_name) do
      nil ->
        case get_change(changeset, :name) do
          nil -> changeset
          name -> put_change(changeset, :ascii_name, normalize_to_ascii(name))
        end

      _ascii_name ->
        changeset
    end
  end

  defp normalize_ascii_name(changeset), do: changeset

  # Simple ASCII normalization (enhance with String.normalize/2 for production)
  defp normalize_to_ascii(text) do
    text
    |> String.normalize(:nfd)
    |> String.replace(~r/[^\x00-\x7F]/u, "")
  end

  ## Query Functions

  @doc """
  Find nearest city to given coordinates.

  Uses PostGIS KNN-GIST index for O(log n) performance.

  ## Options
  - `:max_distance_km` - Maximum search radius (default: 100)
  - `:min_population` - Minimum population filter (default: 0)

  ## Examples

      iex> nearest_city(50.0755, 14.4378)
      %NGAGeoname{name: "Prague", country_code: "CZ", ...}

      iex> nearest_city(0, 0, max_distance_km: 1000, min_population: 1_000_000)
      nil  # No large city within 1000km of 0,0
  """
  @spec nearest_city(float(), float(), keyword()) :: t() | nil
  def nearest_city(latitude, longitude, opts \\ []) do
    max_distance_km = Keyword.get(opts, :max_distance_km, 100)
    min_population = Keyword.get(opts, :min_population, 0)

    point = %Geo.Point{coordinates: {longitude, latitude}, srid: 4326}

    from(g in __MODULE__,
      where: g.feature_class == :P,
      where: g.population >= ^min_population,
      where:
        st_dwithin_in_meters(
          g.location,
          ^point,
          ^(max_distance_km * 1000)
        ),
      order_by: [asc: st_distance(g.location, ^point)],
      limit: 1,
      select: %{
        g
        | distance_km:
            fragment(
              "ST_Distance(?::geography, ?::geography) / 1000.0",
              g.location,
              ^point
            )
      }
    )
    |> Repo.one()
  end

  @doc """
  Find all places within radius of coordinates.

  ## Options
  - `:limit` - Maximum results (default: 100)
  - `:min_population` - Filter by minimum population
  - `:feature_class` - Filter by feature type (:P, :A, etc.)

  ## Examples

      iex> within_radius(50.0755, 14.4378, 50.0)
      [%NGAGeoname{...}, ...]

      iex> within_radius(50.0755, 14.4378, 100.0, feature_class: :P, min_population: 100_000)
      [%NGAGeoname{name: "Prague", ...}, ...]
  """
  @spec within_radius(float(), float(), float(), keyword()) :: [t()]
  def within_radius(latitude, longitude, radius_km, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    min_population = Keyword.get(opts, :min_population)
    feature_class = Keyword.get(opts, :feature_class)

    point = %Geo.Point{coordinates: {longitude, latitude}, srid: 4326}

    query =
      from g in __MODULE__,
        where:
          st_dwithin_in_meters(
            g.location,
            ^point,
            ^(radius_km * 1000)
          ),
        order_by: [desc: g.population],
        limit: ^limit,
        select: %{
          g
          | distance_km:
              fragment(
                "ST_Distance(?::geography, ?::geography) / 1000.0",
                g.location,
                ^point
              )
        }

    query = if min_population, do: where(query, [g], g.population >= ^min_population), else: query

    query =
      if feature_class, do: where(query, [g], g.feature_class == ^feature_class), else: query

    Repo.all(query)
  end

  @doc """
  Search places by name with fuzzy matching.

  Uses PostgreSQL trigram similarity for typo tolerance.

  ## Options
  - `:limit` - Maximum results (default: 50)
  - `:min_similarity` - Minimum similarity score 0-1 (default: 0.3)
  - `:country_code` - Filter by country (e.g., "CZ")
  - `:feature_class` - Filter by feature type

  ## Examples

      iex> search_by_name("prag")
      [
        %NGAGeoname{name: "Prague", similarity: 0.8},
        %NGAGeoname{name: "Praga", similarity: 0.75}
      ]

      iex> search_by_name("paris", country_code: "FR", feature_class: :P)
      [%NGAGeoname{name: "Paris", country_code: "FR"}]
  """
  @spec search_by_name(String.t(), keyword()) :: [t()]
  def search_by_name(search_term, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    min_similarity = Keyword.get(opts, :min_similarity, 0.3)
    country_code = Keyword.get(opts, :country_code)
    feature_class = Keyword.get(opts, :feature_class)

    query =
      from g in __MODULE__,
        where: fragment("similarity(?, ?) > ?", g.name, ^search_term, ^min_similarity),
        or_where: fragment("similarity(?, ?) > ?", g.ascii_name, ^search_term, ^min_similarity),
        order_by: [desc: fragment("similarity(?, ?)", g.name, ^search_term)],
        limit: ^limit,
        select: %{
          g
          | similarity: fragment("similarity(?, ?)", g.name, ^search_term)
        }

    query = if country_code, do: where(query, [g], g.country_code == ^country_code), else: query

    query =
      if feature_class, do: where(query, [g], g.feature_class == ^feature_class), else: query

    Repo.all(query)
  end

  @doc """
  Find places within bounding box.

  ## Examples

      iex> in_bounding_box(50.0, 14.0, 51.0, 15.0)
      [%NGAGeoname{...}, ...]
  """
  @spec in_bounding_box(float(), float(), float(), float(), keyword()) :: [t()]
  def in_bounding_box(min_lat, min_lon, max_lat, max_lon, opts \\ []) do
    feature_class = Keyword.get(opts, :feature_class)
    limit = Keyword.get(opts, :limit, 1000)

    envelope =
      Geo.WKT.decode!(
        "POLYGON((#{min_lon} #{min_lat}, #{max_lon} #{min_lat}, #{max_lon} #{max_lat}, #{min_lon} #{max_lat}, #{min_lon} #{min_lat}))"
      )

    query =
      from g in __MODULE__,
        where: st_within(g.location, ^envelope),
        order_by: [desc: g.population],
        limit: ^limit

    query =
      if feature_class, do: where(query, [g], g.feature_class == ^feature_class), else: query

    Repo.all(query)
  end

  @doc """
  Calculate distance between two geonames.

  Returns distance in kilometers.

  ## Examples

      iex> distance_between(prague_id, berlin_id)
      {:ok, 280.35}
  """
  @spec distance_between(integer(), integer()) :: {:ok, float()} | {:error, :not_found}
  def distance_between(id1, id2) do
    query =
      from g1 in __MODULE__,
        join: g2 in __MODULE__,
        on: g2.id == ^id2,
        where: g1.id == ^id1,
        select:
          fragment(
            "ST_Distance(?::geography, ?::geography) / 1000.0",
            g1.location,
            g2.location
          )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      distance -> {:ok, distance}
    end
  end

  @doc """
  Get all countries with city counts.

  ## Examples

      iex> list_countries()
      [
        %{code: "CZ", name: "Czech Republic", city_count: 234},
        ...
      ]
  """
  @spec list_countries() :: [map()]
  def list_countries do
    from(g in __MODULE__,
      where: not is_nil(g.country_name),
      group_by: [g.country_code, g.country_name],
      select: %{
        code: g.country_code,
        name: g.country_name,
        city_count: count(g.id),
        total_population: sum(g.population)
      },
      order_by: [desc: count(g.id)]
    )
    |> Repo.all()
  end

  @doc """
  Get database statistics.

  ## Examples

      iex> statistics()
      %{
        total_features: 4_123_456,
        populated_places: 234_567,
        countries: 249,
        largest_city: %{name: "Tokyo", population: 37_977_000}
      }
  """
  @spec statistics() :: map()
  def statistics do
    stats =
      from(g in __MODULE__,
        select: %{
          total_features: count(g.id),
          populated_places: filter(count(g.id), g.feature_class == :P),
          countries: fragment("COUNT(DISTINCT ?)", g.country_code),
          total_population: sum(g.population),
          avg_population: avg(g.population)
        }
      )
      |> Repo.one()

    largest_city =
      from(g in __MODULE__,
        where: g.feature_class == :P,
        order_by: [desc: g.population],
        limit: 1,
        select: %{name: g.name, population: g.population, country: g.country_code}
      )
      |> Repo.one()

    Map.put(stats, :largest_city, largest_city)
  end

  ## Helper Functions

  @doc """
  Check if feature is a populated place (city/town/village).
  """
  @spec populated_place?(t()) :: boolean()
  def populated_place?(%__MODULE__{feature_class: :P}), do: true
  def populated_place?(_), do: false

  @doc """
  Extract coordinates from location as {latitude, longitude}.
  """
  @spec extract_coordinates(t()) :: {float(), float()}
  def extract_coordinates(%__MODULE__{location: %Geo.Point{coordinates: {lon, lat}}}) do
    {lat, lon}
  end

  @spec extract_coordinates(term(), term()) :: term()
  def extract_coordinates(%__MODULE__{latitude: lat, longitude: lon}) do
    {Decimal.to_float(lat), Decimal.to_float(lon)}
  end

  @doc """
  Format feature for display.
  """
  @spec display_name(t()) :: String.t()
  def display_name(%__MODULE__{name: name, country_name: nil}), do: name

  @spec display_name(term(), term()) :: term()
  def display_name(%__MODULE__{name: name, country_name: country}) do
    "#{name}, #{country}"
  end

  @doc """
  Get feature description based on feature class and code.
  """
  @spec feature_description(atom(), String.t()) :: String.t()
  def feature_description(:P, "PPLC"), do: "Capital of a political entity"
  def feature_description(:P, "PPL"), do: "Populated place"
  def feature_description(:P, "PPLA"), do: "Seat of a first-order administrative division"
  def feature_description(:A, "ADM1"), do: "First-order administrative division"
  def feature_description(:A, "ADM2"), do: "Second-order administrative division"
  def feature_description(:H, "STM"), do: "Stream"
  def feature_description(:H, "LK"), do: "Lake"
  def feature_description(:T, "MT"), do: "Mountain"
  def feature_description(_, _), do: "Geographic feature"
end
