defmodule Prismatic.GeoNames.Schema do
  @moduledoc """
  Ecto schema for NGA GeoNames data.

  Stores geographic features with PostGIS spatial indexing for efficient
  proximity queries and spatial analysis.

  ## Database Table

  Table: `geo_names`

  ## Indexes

  - Primary key on `id` (UUID)
  - Unique index on `geoname_id`
  - GiST spatial index on `location` (PostGIS geography point)
  - GIN index on `name` and `ascii_name` (pg_trgm for fuzzy search)
  - B-tree indexes on `country_code`, `feature_class`, `feature_code`
  - Composite index on `(country_code, feature_class, population DESC)`

  ## Feature Classes

  - A: Administrative boundaries (countries, states, regions)
  - P: Populated places (cities, towns, villages)
  - H: Hydrographic features (rivers, lakes, seas)
  - L: Landscape features (parks, areas)
  - R: Roads and railways
  - S: Spots and buildings
  - T: Terrain features (mountains, hills)
  - U: Undersea features
  - V: Vegetation features (forests, moors)

  ## NGA GeoNames Format

  Original data format (tab-separated):
  1. geonameid
  2. name
  3. asciiname
  4. alternatenames
  5. latitude
  6. longitude
  7. feature class
  8. feature code
  9. country code
  10. cc2 (alternate country codes)
  11. admin1 code
  12. admin2 code
  13. admin3 code
  14. admin4 code
  15. population
  16. elevation
  17. dem (digital elevation model)
  18. timezone
  19. modification date
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "geo_names" do
    # Core identification
    field :geoname_id, :integer
    field :name, :string
    field :ascii_name, :string
    field :alternate_names, {:array, :string}, default: []

    # Spatial data (PostGIS geometry point)
    field :location, Geo.PostGIS.Geometry
    field :latitude, :float, virtual: true
    field :longitude, :float, virtual: true

    # Classification
    field :feature_class, :string
    field :feature_code, :string
    field :country_code, :string

    # Administrative hierarchy
    field :cc2, {:array, :string}, default: []
    field :admin1_code, :string
    field :admin2_code, :string
    field :admin3_code, :string
    field :admin4_code, :string

    # Demographic and geographic data
    field :population, :integer
    field :elevation, :integer
    field :dem, :integer
    field :timezone, :string

    # Metadata
    field :modification_date, :date
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          geoname_id: integer(),
          name: String.t(),
          ascii_name: String.t(),
          alternate_names: [String.t()],
          location: Geo.PostGIS.Geography.t(),
          latitude: float() | nil,
          longitude: float() | nil,
          feature_class: String.t(),
          feature_code: String.t(),
          country_code: String.t(),
          cc2: [String.t()],
          admin1_code: String.t() | nil,
          admin2_code: String.t() | nil,
          admin3_code: String.t() | nil,
          admin4_code: String.t() | nil,
          population: integer() | nil,
          elevation: integer() | nil,
          dem: integer() | nil,
          timezone: String.t() | nil,
          modification_date: Date.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @required_fields ~w(geoname_id name ascii_name feature_class feature_code country_code)a
  @optional_fields ~w(
    alternate_names cc2 admin1_code admin2_code admin3_code admin4_code
    population elevation dem timezone modification_date metadata
    latitude longitude
  )a

  @doc """
  Changeset for creating or updating a GeoNames record.

  Validates required fields and constructs PostGIS geography point from
  latitude/longitude coordinates.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(schema, attrs) do
    schema
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:geoname_id, greater_than: 0)
    |> validate_length(:name, min: 1, max: 200)
    |> validate_length(:ascii_name, min: 1, max: 200)
    |> validate_length(:feature_class, is: 1)
    |> validate_length(:country_code, is: 2)
    |> validate_coordinates()
    |> build_location()
    |> unique_constraint(:geoname_id)
  end

  @doc """
  Changeset for importing from NGA data file.

  Specialized changeset for bulk import operations with optimized validations.
  """
  @spec import_changeset(term(), term()) :: term()
  def import_changeset(schema, attrs) do
    schema
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_coordinates()
    |> build_location()
    |> unique_constraint(:geoname_id)
  end

  # Private helpers

  defp validate_coordinates(changeset) do
    changeset
    |> validate_number(:latitude,
      greater_than_or_equal_to: -90.0,
      less_than_or_equal_to: 90.0
    )
    |> validate_number(:longitude,
      greater_than_or_equal_to: -180.0,
      less_than_or_equal_to: 180.0
    )
  end

  defp build_location(changeset) do
    lat = get_field(changeset, :latitude)
    lon = get_field(changeset, :longitude)

    if lat && lon do
      # PostGIS uses (longitude, latitude) order for points
      point = %Geo.Point{coordinates: {lon, lat}, srid: 4326}
      put_change(changeset, :location, point)
    else
      changeset
    end
  end

  @doc """
  Extract latitude and longitude from PostGIS location field.
  """
  @spec extract_coordinates(t()) :: {float(), float()}
  def extract_coordinates(%__MODULE__{location: %Geo.Point{coordinates: {lon, lat}}}) do
    {lat, lon}
  end

  def extract_coordinates(%__MODULE__{location: nil}), do: nil

  @doc """
  Get distance in kilometers between this feature and given coordinates.
  """
  @spec distance_to(t(), {float(), float()}) :: float() | nil
  def distance_to(%__MODULE__{location: location}, {target_lat, target_lon}) do
    case location do
      %Geo.Point{coordinates: {lon, lat}} ->
        haversine_distance(lat, lon, target_lat, target_lon)

      nil ->
        nil
    end
  end

  # Haversine formula for great circle distance
  defp haversine_distance(lat1, lon1, lat2, lon2) do
    # Convert to radians
    lat1_rad = lat1 * :math.pi() / 180
    lat2_rad = lat2 * :math.pi() / 180
    lon1_rad = lon1 * :math.pi() / 180
    lon2_rad = lon2 * :math.pi() / 180

    # Haversine formula
    dlat = lat2_rad - lat1_rad
    dlon = lon2_rad - lon1_rad

    a =
      :math.sin(dlat / 2) * :math.sin(dlat / 2) +
        :math.cos(lat1_rad) * :math.cos(lat2_rad) *
          :math.sin(dlon / 2) * :math.sin(dlon / 2)

    c = 2 * :math.atan2(:math.sqrt(a), :math.sqrt(1 - a))

    # Earth's radius in kilometers
    6371.0 * c
  end

  @doc """
  Check if this is a populated place (cities, towns, villages).
  """
  def populated_place?(%__MODULE__{feature_class: "P"}), do: true
  def populated_place?(_), do: false

  @doc """
  Get human-readable feature class name.
  """
  def feature_class_name("A"), do: "Administrative Boundary"
  def feature_class_name("P"), do: "Populated Place"
  def feature_class_name("H"), do: "Hydrographic Feature"
  def feature_class_name("L"), do: "Landscape Feature"
  def feature_class_name("R"), do: "Road/Railway"
  def feature_class_name("S"), do: "Spot/Building"
  def feature_class_name("T"), do: "Terrain Feature"
  def feature_class_name("U"), do: "Undersea Feature"
  def feature_class_name("V"), do: "Vegetation Feature"
  def feature_class_name(_), do: "Unknown"

  @doc """
  Format feature for display.
  """
  @spec format_display(term()) :: term()
  def format_display(%__MODULE__{} = feature) do
    parts = [
      feature.name,
      if(feature.admin1_code, do: feature.admin1_code, else: nil),
      feature.country_code
    ]

    parts
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
  end
end
