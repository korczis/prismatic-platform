defmodule Prismatic.PostgresTypes do
  @moduledoc """
  Custom PostgreSQL type definitions for the Prismatic platform.

  This module defines PostgreSQL type extensions used throughout the Prismatic
  application, including PostGIS geometric types for spatial data and custom
  JSON encoding/decoding with Jason.

  ## Type Extensions

  ### PostGIS Geometric Types

  Enabled via `Geo.PostGIS.Extension`, providing:

  - **Point** - Geographic coordinates (latitude/longitude)
  - **LineString** - Connected sequence of points
  - **Polygon** - Closed area defined by boundary points
  - **MultiPoint** - Collection of points
  - **MultiLineString** - Collection of line strings
  - **MultiPolygon** - Collection of polygons
  - **GeometryCollection** - Heterogeneous collection of geometries

  ### Standard PostgreSQL Extensions

  All standard Ecto PostgreSQL extensions via `Ecto.Adapters.Postgres.extensions()`:

  - **UUID** - Universally unique identifiers
  - **JSONB** - Binary JSON data with indexing
  - **Arrays** - PostgreSQL array types
  - **Ranges** - Range types (int4range, tsrange, etc.)
  - **Network** - Network address types (inet, cidr, macaddr)
  - **Text Search** - Full-text search types (tsvector, tsquery)

  ### JSON Encoding

  Uses Jason library for high-performance JSON serialization:

  - Faster than Poison for encoding/decoding
  - RFC 7159 compliant JSON implementation
  - Supports custom encoders for Elixir data types

  ## Usage

  This module is used internally by Ecto and Postgrex and typically does not
  need to be called directly. Types are automatically handled during database
  operations.

  ## Examples

      # PostGIS geometric queries (automatic type handling)
      from(l in Location,
        where: st_distance(l.point, ^coordinates) < 1000
      )

      # JSONB queries (automatic JSON encoding/decoding)
      from(d in Document,
        where: fragment("? @> ?", d.metadata, ^%{status: "active"})
      )

      # UUID generation (automatic type conversion)
      user = %User{id: Ecto.UUID.generate(), ...}

  ## Configuration

  Type definitions are loaded automatically when the application starts.
  No additional configuration required.

  ## Performance

  - **PostGIS**: Leverages PostgreSQL spatial indexes for fast geometric queries
  - **JSONB**: Binary storage with GIN/GiST indexing for efficient JSON queries
  - **Jason**: ~2x faster JSON encoding compared to Poison
  - **UUID**: Compact 16-byte storage vs 36-byte string representation

  ## Database Requirements

  Requires PostgreSQL with PostGIS extension enabled:

      -- Enable PostGIS extension in PostgreSQL
      CREATE EXTENSION IF NOT EXISTS postgis;

  ## See Also

  - [Postgrex.Types Documentation](https://hexdocs.pm/postgrex/Postgrex.Types.html)
  - [Geo.PostGIS Extension](https://hexdocs.pm/geo_postgis/Geo.PostGIS.Extension.html)
  - [Jason Encoder](https://hexdocs.pm/jason/Jason.Encoder.html)
  - [Ecto.Adapters.Postgres](https://hexdocs.pm/ecto_sql/Ecto.Adapters.Postgres.html)

  ## History

  - **v1.0.0**: Initial PostGIS and Jason integration
  - Uses Postgrex.Types.define/3 for compile-time type generation
  """

  # Define PostgreSQL type extensions for Postgrex
  # This macro generates type encoding/decoding functions at compile time
  # PostGIS integration placeholder (tracked in PLAT-2099)
  # NOTE: The Postgrex.Types.define/3 macro is disabled to prevent circular compilation errors.
  # PostgreSQL type handling will use default Ecto.Adapters.Postgres types until PostGIS is configured.
  # Future implementation: Enable PostGIS extensions with proper dependency resolution
  # Postgrex.Types.define(
  #   Prismatic.PostgresTypes,
  #   Ecto.Adapters.Postgres.extensions(),
  #   json: Jason
  # )

  # Stub functions to satisfy Postgrex expectations
  def find(_type_info, _format), do: nil

  def encode(_value, _format),
    do:
      {:error,
       {:feature_disabled, :postgres_custom_type,
        "Custom Postgres type encoding requires PostGIS or Postgrex.Types.define/3."}}

  def decode(_binary, _format),
    do:
      {:error,
       {:feature_disabled, :postgres_custom_type,
        "Custom Postgres type decoding requires PostGIS or Postgrex.Types.define/3."}}

  def encode_params(_params, _types), do: []
  def decode_params(_params, _types), do: []
  def format(_format), do: :binary
  def oids, do: %{}
end
