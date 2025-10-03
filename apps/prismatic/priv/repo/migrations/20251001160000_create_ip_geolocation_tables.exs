defmodule Prismatic.Repo.Migrations.CreateIpGeolocationTables do
  use Ecto.Migration

  def up do
    # Enable required PostgreSQL extensions
    execute "CREATE EXTENSION IF NOT EXISTS btree_gist"
    execute "CREATE EXTENSION IF NOT EXISTS pg_trgm"
    execute "CREATE EXTENSION IF NOT EXISTS postgis"

    # Regional Internet Registries (RIRs) reference table
    create table(:rir_registries, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :code, :string,
        null: false,
        comment: "RIR code: afrinic, apnic, arin, lacnic, ripencc, iana"

      add :name, :string, null: false
      add :region, :string, null: false
      add :website_url, :string
      add :contact_email, :string
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:rir_registries, [:code])
    create index(:rir_registries, [:region])

    # Organizations holding IP allocations
    create table(:ip_organizations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :organization_id, :string, null: false, comment: "Organization identifier from RIR"
      add :name, :string, null: false
      add :country_code, :string, null: false, size: 2
      add :rir_id, references(:rir_registries, type: :uuid, on_delete: :restrict)
      add :organization_type, :string, comment: "isp, enterprise, government, education, etc."
      add :contact_info, :map, default: %{}
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:ip_organizations, [:organization_id, :rir_id])
    create index(:ip_organizations, [:name])
    create index(:ip_organizations, [:country_code])
    create index(:ip_organizations, [:organization_type])
    create index(:ip_organizations, [:rir_id])

    # IP allocation records - main table (partitioned by allocation type)
    create table(:ip_allocations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      # RIR information
      add :rir_id, references(:rir_registries, type: :uuid, on_delete: :restrict), null: false
      add :organization_id, references(:ip_organizations, type: :uuid, on_delete: :restrict)

      # IP range information
      add :ip_version, :integer, null: false, comment: "4 or 6"
      add :allocation_type, :string, null: false, comment: "ipv4, ipv6, asn"
      add :start_ip, :inet, null: false, comment: "First IP in range"
      add :end_ip, :inet, comment: "Last IP in range (computed from count)"
      add :cidr, :cidr, comment: "CIDR notation if applicable"
      add :value_count, :bigint, null: false, comment: "Number of IPs or ASNs allocated"

      # Geographic and administrative information
      add :country_code, :string, null: false, size: 2
      add :date_allocated, :date, null: false
      add :status, :string, null: false, comment: "allocated, assigned, reserved, available"

      # Optional geographic coordinates (from PostGIS)
      add :geo_location, :geography, comment: "Point(longitude, latitude)"

      # Extensions for additional data
      add :extensions, :map, default: %{}, comment: "Additional RIR-specific fields"
      add :metadata, :map, default: %{}

      # Audit fields
      add :data_source, :string, null: false, comment: "Source file or API"
      add :data_version, :string, comment: "Version or date of source data"
      add :last_verified_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Composite indexes for efficient lookups
    create index(:ip_allocations, [:rir_id])
    create index(:ip_allocations, [:organization_id])
    create index(:ip_allocations, [:country_code])
    create index(:ip_allocations, [:allocation_type])
    create index(:ip_allocations, [:status])
    create index(:ip_allocations, [:date_allocated])
    create index(:ip_allocations, [:ip_version])

    # Critical performance indexes for IP lookups
    create index(:ip_allocations, [:start_ip, :end_ip],
             name: :ip_allocations_ip_range_idx,
             comment: "For IP range containment queries"
           )

    # GiST index for CIDR containment queries (very fast for IP lookups)
    execute """
    CREATE INDEX ip_allocations_cidr_gist_idx
    ON ip_allocations
    USING GIST (cidr inet_ops)
    WHERE cidr IS NOT NULL
    """

    # GiST index for geographic queries
    execute """
    CREATE INDEX ip_allocations_geo_location_idx
    ON ip_allocations
    USING GIST (geo_location)
    WHERE geo_location IS NOT NULL
    """

    # Composite index for common query pattern: country + type + status
    create index(:ip_allocations, [:country_code, :allocation_type, :status],
             name: :ip_allocations_country_type_status_idx
           )

    # IPv4 allocations specialized view
    execute """
    CREATE VIEW ipv4_allocations AS
    SELECT
      id,
      rir_id,
      organization_id,
      start_ip,
      end_ip,
      cidr,
      host(start_ip) as start_ip_text,
      host(end_ip) as end_ip_text,
      value_count,
      country_code,
      date_allocated,
      status,
      geo_location,
      metadata,
      inserted_at,
      updated_at
    FROM ip_allocations
    WHERE ip_version = 4
    """

    # IPv6 allocations specialized view
    execute """
    CREATE VIEW ipv6_allocations AS
    SELECT
      id,
      rir_id,
      organization_id,
      start_ip,
      end_ip,
      cidr,
      host(start_ip) as start_ip_text,
      host(end_ip) as end_ip_text,
      value_count,
      country_code,
      date_allocated,
      status,
      geo_location,
      metadata,
      inserted_at,
      updated_at
    FROM ip_allocations
    WHERE ip_version = 6
    """

    # ASN allocations specialized view
    execute """
    CREATE VIEW asn_allocations AS
    SELECT
      id,
      rir_id,
      organization_id,
      value_count as asn_number,
      country_code,
      date_allocated,
      status,
      metadata,
      inserted_at,
      updated_at
    FROM ip_allocations
    WHERE allocation_type = 'asn'
    """

    # IP lookup history for caching and analytics
    create table(:ip_lookup_cache, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :ip_address, :inet, null: false
      add :allocation_id, references(:ip_allocations, type: :uuid, on_delete: :delete_all)
      add :country_code, :string, size: 2
      add :organization_name, :string
      add :lookup_count, :integer, default: 1
      add :first_lookup_at, :utc_datetime_usec, null: false
      add :last_lookup_at, :utc_datetime_usec, null: false
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:ip_lookup_cache, [:ip_address])
    create index(:ip_lookup_cache, [:allocation_id])
    create index(:ip_lookup_cache, [:last_lookup_at])

    # Statistics table for data quality monitoring
    create table(:ip_allocation_stats, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :rir_id, references(:rir_registries, type: :uuid, on_delete: :delete_all), null: false
      add :allocation_type, :string, null: false
      add :country_code, :string, size: 2
      add :total_allocations, :bigint, default: 0
      add :total_ips, :bigint, default: 0
      add :active_allocations, :bigint, default: 0
      add :stats_date, :date, null: false
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(
             :ip_allocation_stats,
             [:rir_id, :allocation_type, :country_code, :stats_date],
             name: :ip_allocation_stats_unique_idx
           )

    create index(:ip_allocation_stats, [:stats_date])

    # Function for fast IP lookup
    execute """
    CREATE OR REPLACE FUNCTION lookup_ip_allocation(search_ip inet)
    RETURNS TABLE (
      allocation_id uuid,
      rir_code text,
      organization_name text,
      country_code text,
      start_ip inet,
      end_ip inet,
      cidr cidr,
      allocation_type text,
      status text
    ) AS $$
    BEGIN
      RETURN QUERY
      SELECT
        a.id as allocation_id,
        r.code as rir_code,
        o.name as organization_name,
        a.country_code,
        a.start_ip,
        a.end_ip,
        a.cidr,
        a.allocation_type,
        a.status
      FROM ip_allocations a
      JOIN rir_registries r ON a.rir_id = r.id
      LEFT JOIN ip_organizations o ON a.organization_id = o.id
      WHERE
        (a.cidr IS NOT NULL AND a.cidr >> search_ip)
        OR (a.start_ip <= search_ip AND a.end_ip >= search_ip)
      ORDER BY
        CASE
          WHEN a.cidr IS NOT NULL THEN masklen(a.cidr)
          ELSE 0
        END DESC
      LIMIT 1;
    END;
    $$ LANGUAGE plpgsql STABLE;
    """

    # Function for IP range overlap detection
    execute """
    CREATE OR REPLACE FUNCTION detect_ip_overlaps()
    RETURNS TABLE (
      allocation1_id uuid,
      allocation2_id uuid,
      overlap_type text
    ) AS $$
    BEGIN
      RETURN QUERY
      SELECT DISTINCT
        a1.id as allocation1_id,
        a2.id as allocation2_id,
        CASE
          WHEN a1.cidr >> a2.cidr THEN 'contains'
          WHEN a2.cidr >> a1.cidr THEN 'contained_by'
          WHEN a1.cidr && a2.cidr THEN 'overlaps'
        END as overlap_type
      FROM ip_allocations a1
      JOIN ip_allocations a2 ON a1.id < a2.id
      WHERE a1.cidr IS NOT NULL
        AND a2.cidr IS NOT NULL
        AND a1.cidr && a2.cidr
        AND a1.ip_version = a2.ip_version;
    END;
    $$ LANGUAGE plpgsql STABLE;
    """

    # Function for statistics generation
    execute """
    CREATE OR REPLACE FUNCTION generate_ip_allocation_stats(stat_date date DEFAULT CURRENT_DATE)
    RETURNS void AS $$
    BEGIN
      INSERT INTO ip_allocation_stats (
        rir_id,
        allocation_type,
        country_code,
        total_allocations,
        total_ips,
        active_allocations,
        stats_date,
        inserted_at,
        updated_at
      )
      SELECT
        rir_id,
        allocation_type,
        country_code,
        COUNT(*) as total_allocations,
        SUM(value_count) as total_ips,
        COUNT(*) FILTER (WHERE status = 'allocated' OR status = 'assigned') as active_allocations,
        stat_date,
        NOW(),
        NOW()
      FROM ip_allocations
      GROUP BY rir_id, allocation_type, country_code
      ON CONFLICT (rir_id, allocation_type, country_code, stats_date)
      DO UPDATE SET
        total_allocations = EXCLUDED.total_allocations,
        total_ips = EXCLUDED.total_ips,
        active_allocations = EXCLUDED.active_allocations,
        updated_at = NOW();
    END;
    $$ LANGUAGE plpgsql;
    """

    # Insert initial RIR data
    execute """
    INSERT INTO rir_registries (code, name, region, website_url, inserted_at, updated_at) VALUES
    ('afrinic', 'African Network Information Centre', 'Africa', 'https://www.afrinic.net', NOW(), NOW()),
    ('apnic', 'Asia-Pacific Network Information Centre', 'Asia Pacific', 'https://www.apnic.net', NOW(), NOW()),
    ('arin', 'American Registry for Internet Numbers', 'North America', 'https://www.arin.net', NOW(), NOW()),
    ('lacnic', 'Latin America and Caribbean Network Information Centre', 'Latin America', 'https://www.lacnic.net', NOW(), NOW()),
    ('ripencc', 'Réseaux IP Européens Network Coordination Centre', 'Europe', 'https://www.ripe.net', NOW(), NOW()),
    ('iana', 'Internet Assigned Numbers Authority', 'Global', 'https://www.iana.org', NOW(), NOW())
    """
  end

  def down do
    # Drop functions
    execute "DROP FUNCTION IF EXISTS generate_ip_allocation_stats(date)"
    execute "DROP FUNCTION IF EXISTS detect_ip_overlaps()"
    execute "DROP FUNCTION IF EXISTS lookup_ip_allocation(inet)"

    # Drop views
    execute "DROP VIEW IF EXISTS asn_allocations"
    execute "DROP VIEW IF EXISTS ipv6_allocations"
    execute "DROP VIEW IF EXISTS ipv4_allocations"

    # Drop tables (in reverse order of dependencies)
    drop table(:ip_allocation_stats)
    drop table(:ip_lookup_cache)
    drop table(:ip_allocations)
    drop table(:ip_organizations)
    drop table(:rir_registries)

    # Extensions are left in place as they may be used by other parts of the system
  end
end
