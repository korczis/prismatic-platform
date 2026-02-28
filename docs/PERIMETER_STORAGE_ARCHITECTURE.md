# Perimeter MVP Storage Layer Architecture

## Executive Summary

This document defines the comprehensive storage layer architecture for the Perimeter External Attack
Surface Management (EASM) platform. The architecture provides scalable, performant, and auditable
storage for attack surface discovery, risk assessment, and continuous monitoring data.

## Storage Requirements Overview

### Feature 6: Risk Scorecard Storage

**Purpose**: Store risk scoring data, vulnerability assessments, and compliance metrics

**Data Volume**: ~500GB annually for medium enterprise

**Performance Requirements**:

- Write: 1,000 risk calculations/second
- Read: 10,000 risk queries/second
- Query latency: < 50ms for dashboard views

### Feature 9: Audit Artifacts and Evidence

**Purpose**: Immutable audit trail and evidence collection for compliance

**Data Volume**: ~2TB annually with attachments

**Performance Requirements**:

- Write: 100 audit events/second
- Read: 1,000 audit queries/second
- Storage: Long-term retention (7+ years)

### Feature 10: Continuous Monitoring and Change Detection

**Purpose**: Track asset changes, monitor exposure, and detect drift

**Data Volume**: ~10TB annually for continuous monitoring

**Performance Requirements**:

- Write: 10,000 change events/second (burst)
- Read: 5,000 monitoring queries/second
- Real-time: < 1 second detection latency

## Database Schema Design

### Core Tables

```sql
-- Organizations and workspaces
CREATE TABLE perimeter_organizations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    domain VARCHAR(255) NOT NULL,
    industry VARCHAR(100),
    size VARCHAR(50),
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX idx_organizations_domain ON perimeter_organizations(domain);

-- Asset inventory master table
CREATE TABLE perimeter_assets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES perimeter_organizations(id) ON DELETE CASCADE,
    asset_type VARCHAR(50) NOT NULL, -- 'domain', 'host', 'ip', 'certificate', 'cloud_resource'
    identifier VARCHAR(500) NOT NULL,
    status VARCHAR(50) DEFAULT 'active', -- 'active', 'inactive', 'decommissioned'
    first_seen TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    last_seen TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    metadata JSONB DEFAULT '{}',
    tags TEXT[] DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_assets_org_type ON perimeter_assets(organization_id, asset_type);
CREATE INDEX idx_assets_identifier ON perimeter_assets(identifier);
CREATE INDEX idx_assets_status ON perimeter_assets(status);
CREATE INDEX idx_assets_metadata_gin ON perimeter_assets USING gin(metadata);
CREATE INDEX idx_assets_tags_gin ON perimeter_assets USING gin(tags);

-- Discovery scans and results
CREATE TABLE perimeter_scans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES perimeter_organizations(id) ON DELETE CASCADE,
    scan_type VARCHAR(50) NOT NULL, -- 'full', 'incremental', 'targeted'
    status VARCHAR(50) DEFAULT 'pending', -- 'pending', 'running', 'completed', 'failed'
    started_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    duration_ms INTEGER,
    assets_discovered INTEGER DEFAULT 0,
    vulnerabilities_found INTEGER DEFAULT 0,
    configuration JSONB DEFAULT '{}',
    results_summary JSONB DEFAULT '{}',
    error_message TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_scans_org_status ON perimeter_scans(organization_id, status);
CREATE INDEX idx_scans_started_at ON perimeter_scans(started_at DESC);
```

### Feature 6: Risk Scorecard Tables

```sql
-- Risk assessments and scores
CREATE TABLE perimeter_risk_assessments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES perimeter_organizations(id) ON DELETE CASCADE,
    asset_id UUID REFERENCES perimeter_assets(id) ON DELETE CASCADE,
    assessment_date TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    overall_score DECIMAL(5,2) NOT NULL, -- 0.00 to 100.00
    cvss_score DECIMAL(3,1),
    epss_score DECIMAL(5,4),
    risk_level VARCHAR(20), -- 'critical', 'high', 'medium', 'low', 'info'
    factors JSONB DEFAULT '{}', -- Detailed risk factors
    vulnerabilities JSONB DEFAULT '[]', -- Array of vulnerability details
    recommendations JSONB DEFAULT '[]',
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_risk_org_date ON perimeter_risk_assessments(organization_id, assessment_date DESC);
CREATE INDEX idx_risk_asset ON perimeter_risk_assessments(asset_id);
CREATE INDEX idx_risk_level ON perimeter_risk_assessments(risk_level);
CREATE INDEX idx_risk_score ON perimeter_risk_assessments(overall_score DESC);

-- Risk metrics time series (TimescaleDB hypertable)
CREATE TABLE perimeter_risk_metrics (
    time TIMESTAMP WITH TIME ZONE NOT NULL,
    organization_id UUID NOT NULL,
    metric_type VARCHAR(50) NOT NULL, -- 'overall', 'cvss', 'epss', 'exposure'
    value DECIMAL(10,4) NOT NULL,
    dimensions JSONB DEFAULT '{}',
    PRIMARY KEY (time, organization_id, metric_type)
);

-- Convert to TimescaleDB hypertable for time-series optimization
SELECT create_hypertable('perimeter_risk_metrics', 'time');

-- Continuous aggregates for risk trending
CREATE MATERIALIZED VIEW perimeter_risk_daily_avg
WITH (timescaledb.continuous) AS
SELECT
    time_bucket('1 day', time) AS day,
    organization_id,
    metric_type,
    avg(value) as avg_value,
    max(value) as max_value,
    min(value) as min_value
FROM perimeter_risk_metrics
GROUP BY day, organization_id, metric_type;

-- Vulnerability tracking
CREATE TABLE perimeter_vulnerabilities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    asset_id UUID REFERENCES perimeter_assets(id) ON DELETE CASCADE,
    cve_id VARCHAR(50),
    severity VARCHAR(20) NOT NULL, -- 'critical', 'high', 'medium', 'low'
    cvss_base_score DECIMAL(3,1),
    epss_score DECIMAL(5,4),
    title TEXT,
    description TEXT,
    solution TEXT,
    references JSONB DEFAULT '[]',
    discovered_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    resolved_at TIMESTAMP WITH TIME ZONE,
    status VARCHAR(50) DEFAULT 'open', -- 'open', 'mitigating', 'resolved', 'accepted'
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_vuln_asset ON perimeter_vulnerabilities(asset_id);
CREATE INDEX idx_vuln_cve ON perimeter_vulnerabilities(cve_id);
CREATE INDEX idx_vuln_severity ON perimeter_vulnerabilities(severity);
CREATE INDEX idx_vuln_status ON perimeter_vulnerabilities(status);
CREATE INDEX idx_vuln_discovered ON perimeter_vulnerabilities(discovered_at DESC);
```

### Feature 9: Audit and Evidence Tables

```sql
-- Audit trail for all actions
CREATE TABLE perimeter_audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES perimeter_organizations(id) ON DELETE CASCADE,
    actor_id UUID,
    actor_type VARCHAR(50), -- 'user', 'system', 'api', 'scanner'
    action VARCHAR(100) NOT NULL, -- 'asset.created', 'scan.started', 'risk.calculated'
    resource_type VARCHAR(50),
    resource_id UUID,
    changes JSONB DEFAULT '{}', -- before/after values
    ip_address INET,
    user_agent TEXT,
    session_id UUID,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Partitioned by month for performance
CREATE INDEX idx_audit_org_created ON perimeter_audit_logs(organization_id, created_at DESC);
CREATE INDEX idx_audit_actor ON perimeter_audit_logs(actor_id);
CREATE INDEX idx_audit_action ON perimeter_audit_logs(action);
CREATE INDEX idx_audit_resource ON perimeter_audit_logs(resource_type, resource_id);

-- Evidence collection and artifacts
CREATE TABLE perimeter_evidence (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES perimeter_organizations(id) ON DELETE CASCADE,
    scan_id UUID REFERENCES perimeter_scans(id) ON DELETE CASCADE,
    evidence_type VARCHAR(50) NOT NULL, -- 'screenshot', 'response', 'certificate', 'config'
    title VARCHAR(500),
    description TEXT,
    collected_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    source_url TEXT,
    file_path TEXT, -- S3 or filesystem path
    file_size BIGINT,
    file_hash VARCHAR(64), -- SHA-256 hash for integrity
    content_type VARCHAR(100),
    retention_until DATE,
    tags TEXT[] DEFAULT '{}',
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_evidence_org ON perimeter_evidence(organization_id);
CREATE INDEX idx_evidence_scan ON perimeter_evidence(scan_id);
CREATE INDEX idx_evidence_type ON perimeter_evidence(evidence_type);
CREATE INDEX idx_evidence_collected ON perimeter_evidence(collected_at DESC);
CREATE INDEX idx_evidence_tags_gin ON perimeter_evidence USING gin(tags);

-- Compliance tracking
CREATE TABLE perimeter_compliance_checks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES perimeter_organizations(id) ON DELETE CASCADE,
    framework VARCHAR(50) NOT NULL, -- 'pci-dss', 'hipaa', 'gdpr', 'sox'
    control_id VARCHAR(100) NOT NULL,
    control_name TEXT,
    status VARCHAR(50) NOT NULL, -- 'compliant', 'non-compliant', 'partial', 'not-applicable'
    evidence_ids UUID[] DEFAULT '{}',
    findings TEXT,
    remediation TEXT,
    checked_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    next_check_at TIMESTAMP WITH TIME ZONE,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_compliance_org_framework ON perimeter_compliance_checks(organization_id, framework);
CREATE INDEX idx_compliance_status ON perimeter_compliance_checks(status);
CREATE INDEX idx_compliance_next_check ON perimeter_compliance_checks(next_check_at);
```

### Feature 10: Continuous Monitoring Tables

```sql
-- Asset change tracking
CREATE TABLE perimeter_asset_changes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    asset_id UUID REFERENCES perimeter_assets(id) ON DELETE CASCADE,
    change_type VARCHAR(50) NOT NULL, -- 'created', 'modified', 'deleted', 'status_change'
    field_name VARCHAR(100),
    old_value TEXT,
    new_value TEXT,
    detected_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    scan_id UUID REFERENCES perimeter_scans(id),
    severity VARCHAR(20), -- 'critical', 'high', 'medium', 'low', 'info'
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_changes_asset ON perimeter_asset_changes(asset_id);
CREATE INDEX idx_changes_detected ON perimeter_asset_changes(detected_at DESC);
CREATE INDEX idx_changes_type ON perimeter_asset_changes(change_type);
CREATE INDEX idx_changes_severity ON perimeter_asset_changes(severity);

-- Monitoring alerts
CREATE TABLE perimeter_alerts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES perimeter_organizations(id) ON DELETE CASCADE,
    alert_type VARCHAR(50) NOT NULL, -- 'new_asset', 'vulnerability', 'exposure', 'compliance'
    severity VARCHAR(20) NOT NULL,
    title VARCHAR(500) NOT NULL,
    description TEXT,
    asset_ids UUID[] DEFAULT '{}',
    triggered_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    acknowledged_at TIMESTAMP WITH TIME ZONE,
    resolved_at TIMESTAMP WITH TIME ZONE,
    status VARCHAR(50) DEFAULT 'active', -- 'active', 'acknowledged', 'resolved', 'suppressed'
    assigned_to UUID,
    resolution_notes TEXT,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_alerts_org_status ON perimeter_alerts(organization_id, status);
CREATE INDEX idx_alerts_severity ON perimeter_alerts(severity);
CREATE INDEX idx_alerts_triggered ON perimeter_alerts(triggered_at DESC);
CREATE INDEX idx_alerts_type ON perimeter_alerts(alert_type);

-- Service monitoring
CREATE TABLE perimeter_services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    asset_id UUID REFERENCES perimeter_assets(id) ON DELETE CASCADE,
    port INTEGER NOT NULL,
    protocol VARCHAR(10) NOT NULL, -- 'tcp', 'udp'
    service_name VARCHAR(100),
    product VARCHAR(200),
    version VARCHAR(100),
    banner TEXT,
    state VARCHAR(20) DEFAULT 'open', -- 'open', 'closed', 'filtered'
    first_seen TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    last_seen TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    ssl_enabled BOOLEAN DEFAULT FALSE,
    ssl_grade VARCHAR(2),
    vulnerabilities JSONB DEFAULT '[]',
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_services_asset ON perimeter_services(asset_id);
CREATE INDEX idx_services_port ON perimeter_services(port);
CREATE INDEX idx_services_state ON perimeter_services(state);
CREATE UNIQUE INDEX idx_services_unique ON perimeter_services(asset_id, port, protocol);

-- Network topology and relationships
CREATE TABLE perimeter_relationships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_asset_id UUID REFERENCES perimeter_assets(id) ON DELETE CASCADE,
    target_asset_id UUID REFERENCES perimeter_assets(id) ON DELETE CASCADE,
    relationship_type VARCHAR(50) NOT NULL, -- 'subdomain_of', 'hosted_on', 'connects_to'
    confidence DECIMAL(3,2) DEFAULT 1.00,
    discovered_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    last_verified TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_relationships_source ON perimeter_relationships(source_asset_id);
CREATE INDEX idx_relationships_target ON perimeter_relationships(target_asset_id);
CREATE INDEX idx_relationships_type ON perimeter_relationships(relationship_type);
CREATE UNIQUE INDEX idx_relationships_unique ON perimeter_relationships(source_asset_id, target_asset_id, relationship_type);
```

## Migration Scripts

### Initial Setup Migration

```elixir
defmodule Prismatic.Repo.Migrations.CreatePerimeterTables do
  use Ecto.Migration

  def up do
    # Enable required extensions
    execute "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\""
    execute "CREATE EXTENSION IF NOT EXISTS \"btree_gin\""
    execute "CREATE EXTENSION IF NOT EXISTS \"pg_trgm\""

    # Create enum types
    execute """
    CREATE TYPE asset_type AS ENUM (
      'domain', 'subdomain', 'host', 'ip', 'certificate',
      'cloud_resource', 'storage_bucket', 'container', 'api_endpoint'
    )
    """

    execute """
    CREATE TYPE risk_level AS ENUM (
      'critical', 'high', 'medium', 'low', 'info'
    )
    """

    execute """
    CREATE TYPE scan_status AS ENUM (
      'pending', 'running', 'completed', 'failed', 'cancelled'
    )
    """

    # Create tables (see schema definitions above)
    # ... [Include all CREATE TABLE statements from above]

    # Create partitioning for large tables
    execute """
    CREATE TABLE perimeter_audit_logs_y2025m01 PARTITION OF perimeter_audit_logs
    FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');
    """

    # Create initial partitions for next 12 months
    for month <- 1..12 do
      month_str = String.pad_leading("#{month}", 2, "0")
      next_month = if month == 12, do: "01", else: String.pad_leading("#{month + 1}", 2, "0")
      year = if month == 12, do: "2026", else: "2025"

      execute """
      CREATE TABLE perimeter_audit_logs_y2025m#{month_str} PARTITION OF perimeter_audit_logs
      FOR VALUES FROM ('2025-#{month_str}-01') TO ('#{year}-#{next_month}-01');
      """
    end
  end

  def down do
    # Drop tables in reverse order
    drop table(:perimeter_relationships)
    drop table(:perimeter_services)
    drop table(:perimeter_alerts)
    drop table(:perimeter_asset_changes)
    drop table(:perimeter_compliance_checks)
    drop table(:perimeter_evidence)
    drop table(:perimeter_audit_logs)
    drop table(:perimeter_vulnerabilities)
    drop table(:perimeter_risk_metrics)
    drop table(:perimeter_risk_assessments)
    drop table(:perimeter_scans)
    drop table(:perimeter_assets)
    drop table(:perimeter_organizations)

    # Drop enum types
    execute "DROP TYPE IF EXISTS scan_status"
    execute "DROP TYPE IF EXISTS risk_level"
    execute "DROP TYPE IF EXISTS asset_type"
  end
end
```

## Ecto Schema Definitions

### Organization Schema

```elixir
defmodule Prismatic.Perimeter.Schemas.Organization do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "perimeter_organizations" do
    field :name, :string
    field :domain, :string
    field :industry, :string
    field :size, :string
    field :metadata, :map, default: %{}

    has_many :assets, Prismatic.Perimeter.Schemas.Asset
    has_many :scans, Prismatic.Perimeter.Schemas.Scan
    has_many :risk_assessments, Prismatic.Perimeter.Schemas.RiskAssessment
    has_many :audit_logs, Prismatic.Perimeter.Schemas.AuditLog

    timestamps()
  end

  def changeset(organization, attrs) do
    organization
    |> cast(attrs, [:name, :domain, :industry, :size, :metadata])
    |> validate_required([:name, :domain])
    |> validate_format(:domain, ~r/^[a-z0-9]+([\-\.]{1}[a-z0-9]+)*\.[a-z]{2,}$/i)
    |> unique_constraint(:domain)
  end
end
```

### Asset Schema

```elixir
defmodule Prismatic.Perimeter.Schemas.Asset do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @asset_types ~w(domain subdomain host ip certificate cloud_resource storage_bucket container api_endpoint)
  @statuses ~w(active inactive decommissioned)

  schema "perimeter_assets" do
    field :asset_type, :string
    field :identifier, :string
    field :status, :string, default: "active"
    field :first_seen, :utc_datetime
    field :last_seen, :utc_datetime
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []

    belongs_to :organization, Prismatic.Perimeter.Schemas.Organization
    has_many :risk_assessments, Prismatic.Perimeter.Schemas.RiskAssessment
    has_many :vulnerabilities, Prismatic.Perimeter.Schemas.Vulnerability
    has_many :changes, Prismatic.Perimeter.Schemas.AssetChange
    has_many :services, Prismatic.Perimeter.Schemas.Service

    has_many :source_relationships, Prismatic.Perimeter.Schemas.Relationship,
             foreign_key: :source_asset_id
    has_many :target_relationships, Prismatic.Perimeter.Schemas.Relationship,
             foreign_key: :target_asset_id

    timestamps()
  end

  def changeset(asset, attrs) do
    asset
    |> cast(attrs, [:organization_id, :asset_type, :identifier, :status,
                    :first_seen, :last_seen, :metadata, :tags])
    |> validate_required([:organization_id, :asset_type, :identifier])
    |> validate_inclusion(:asset_type, @asset_types)
    |> validate_inclusion(:status, @statuses)
    |> foreign_key_constraint(:organization_id)
  end
end
```

### Risk Assessment Schema

```elixir
defmodule Prismatic.Perimeter.Schemas.RiskAssessment do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @risk_levels ~w(critical high medium low info)

  schema "perimeter_risk_assessments" do
    field :assessment_date, :utc_datetime
    field :overall_score, :decimal
    field :cvss_score, :decimal
    field :epss_score, :decimal
    field :risk_level, :string
    field :factors, :map, default: %{}
    field :vulnerabilities, {:array, :map}, default: []
    field :recommendations, {:array, :map}, default: []
    field :metadata, :map, default: %{}

    belongs_to :organization, Prismatic.Perimeter.Schemas.Organization
    belongs_to :asset, Prismatic.Perimeter.Schemas.Asset

    timestamps()
  end

  def changeset(assessment, attrs) do
    assessment
    |> cast(attrs, [:organization_id, :asset_id, :assessment_date, :overall_score,
                    :cvss_score, :epss_score, :risk_level, :factors,
                    :vulnerabilities, :recommendations, :metadata])
    |> validate_required([:organization_id, :asset_id, :overall_score, :risk_level])
    |> validate_number(:overall_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:cvss_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 10)
    |> validate_number(:epss_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_inclusion(:risk_level, @risk_levels)
    |> foreign_key_constraint(:organization_id)
    |> foreign_key_constraint(:asset_id)
  end
end
```

### Audit Log Schema

```elixir
defmodule Prismatic.Perimeter.Schemas.AuditLog do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "perimeter_audit_logs" do
    field :actor_id, :binary_id
    field :actor_type, :string
    field :action, :string
    field :resource_type, :string
    field :resource_id, :binary_id
    field :changes, :map, default: %{}
    field :ip_address, EctoNetwork.INET
    field :user_agent, :string
    field :session_id, :binary_id
    field :metadata, :map, default: %{}

    belongs_to :organization, Prismatic.Perimeter.Schemas.Organization

    timestamps(updated_at: false)
  end

  def changeset(audit_log, attrs) do
    audit_log
    |> cast(attrs, [:organization_id, :actor_id, :actor_type, :action,
                    :resource_type, :resource_id, :changes, :ip_address,
                    :user_agent, :session_id, :metadata])
    |> validate_required([:organization_id, :action])
    |> foreign_key_constraint(:organization_id)
  end
end
```

## Storage Adapters

### Multi-Backend Storage Strategy

```elixir
defmodule Prismatic.Perimeter.Storage.Coordinator do
  @moduledoc """
  Coordinates storage across multiple backends for Perimeter data.

  Storage Strategy:
  - PostgreSQL: Primary transactional data and relationships
  - TimescaleDB: Time-series risk metrics and monitoring data
  - Meilisearch: Full-text search on assets, vulnerabilities, evidence
  - KuzuDB: Graph queries for network topology and relationships
  - S3/MinIO: Binary artifact storage (screenshots, configs, etc.)
  """

  alias Prismatic.Perimeter.Storage.{
    PostgresAdapter,
    TimescaleAdapter,
    MeilisearchAdapter,
    KuzuAdapter,
    S3Adapter
  }

  @doc """
  Store a new asset with multi-backend persistence
  """
  def store_asset(asset_params) do
    with {:ok, asset} <- PostgresAdapter.create_asset(asset_params),
         {:ok, _} <- MeilisearchAdapter.index_asset(asset),
         {:ok, _} <- KuzuAdapter.create_asset_node(asset) do
      {:ok, asset}
    else
      {:error, reason} ->
        # Rollback on failure
        rollback_asset_creation(asset_params)
        {:error, reason}
    end
  end

  @doc """
  Store risk assessment with time-series metrics
  """
  def store_risk_assessment(assessment_params) do
    with {:ok, assessment} <- PostgresAdapter.create_risk_assessment(assessment_params),
         {:ok, _} <- TimescaleAdapter.insert_risk_metrics(assessment),
         {:ok, _} <- MeilisearchAdapter.index_risk_assessment(assessment) do
      {:ok, assessment}
    end
  end

  @doc """
  Store audit log with partitioning
  """
  def store_audit_log(audit_params) do
    # Determine partition based on timestamp
    partition_table = get_audit_partition(audit_params.created_at)

    with {:ok, audit} <- PostgresAdapter.create_audit_log(audit_params, partition_table),
         {:ok, _} <- MeilisearchAdapter.index_audit_log(audit) do
      {:ok, audit}
    end
  end

  @doc """
  Store evidence artifact with binary storage
  """
  def store_evidence(evidence_params, file_data) do
    # Store binary data in S3
    file_path = generate_evidence_path(evidence_params)

    with {:ok, _} <- S3Adapter.upload(file_path, file_data),
         evidence_params <- Map.put(evidence_params, :file_path, file_path),
         {:ok, evidence} <- PostgresAdapter.create_evidence(evidence_params),
         {:ok, _} <- MeilisearchAdapter.index_evidence(evidence) do
      {:ok, evidence}
    end
  end

  @doc """
  Query assets with full-text search
  """
  def search_assets(query, filters \\ %{}) do
    # Use Meilisearch for full-text search
    with {:ok, asset_ids} <- MeilisearchAdapter.search_assets(query, filters),
         {:ok, assets} <- PostgresAdapter.get_assets_by_ids(asset_ids) do
      {:ok, assets}
    end
  end

  @doc """
  Query network topology with graph traversal
  """
  def get_network_topology(organization_id, depth \\ 2) do
    # Use KuzuDB for graph queries
    with {:ok, topology} <- KuzuAdapter.get_topology(organization_id, depth) do
      {:ok, topology}
    end
  end

  @doc """
  Query risk trends with time-series aggregation
  """
  def get_risk_trends(organization_id, time_range) do
    # Use TimescaleDB continuous aggregates
    with {:ok, trends} <- TimescaleAdapter.get_risk_trends(organization_id, time_range) do
      {:ok, trends}
    end
  end

  # Private functions

  defp get_audit_partition(timestamp) do
    year = timestamp.year
    month = String.pad_leading("#{timestamp.month}", 2, "0")
    "perimeter_audit_logs_y#{year}m#{month}"
  end

  defp generate_evidence_path(evidence_params) do
    org_id = evidence_params.organization_id
    date = Date.utc_today() |> to_string()
    uuid = Ecto.UUID.generate()
    "evidence/#{org_id}/#{date}/#{uuid}"
  end

  defp rollback_asset_creation(asset_params) do
    # Clean up partial writes
    Task.start(fn ->
      PostgresAdapter.delete_asset_by_identifier(asset_params.identifier)
      MeilisearchAdapter.delete_asset_by_identifier(asset_params.identifier)
      KuzuAdapter.delete_asset_node_by_identifier(asset_params.identifier)
    end)
  end
end
```

### Meilisearch Adapter

```elixir
defmodule Prismatic.Perimeter.Storage.MeilisearchAdapter do
  @moduledoc """
  Meilisearch adapter for full-text search on Perimeter data
  """

  alias Meilisearch.{Client, Index, Document}

  @asset_index "perimeter_assets"
  @vulnerability_index "perimeter_vulnerabilities"
  @evidence_index "perimeter_evidence"
  @audit_index "perimeter_audit_logs"

  def setup_indexes do
    client = get_client()

    # Configure asset index
    Index.create(client, @asset_index, %{
      primary_key: "id"
    })

    Index.update_settings(client, @asset_index, %{
      searchable_attributes: ["identifier", "tags", "metadata"],
      filterable_attributes: ["organization_id", "asset_type", "status", "tags"],
      sortable_attributes: ["first_seen", "last_seen", "identifier"],
      ranking_rules: [
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness"
      ]
    })

    # Configure vulnerability index
    Index.create(client, @vulnerability_index, %{
      primary_key: "id"
    })

    Index.update_settings(client, @vulnerability_index, %{
      searchable_attributes: ["cve_id", "title", "description"],
      filterable_attributes: ["asset_id", "severity", "status"],
      sortable_attributes: ["discovered_at", "cvss_base_score", "epss_score"]
    })

    # Configure evidence index
    Index.create(client, @evidence_index, %{
      primary_key: "id"
    })

    Index.update_settings(client, @evidence_index, %{
      searchable_attributes: ["title", "description", "tags"],
      filterable_attributes: ["organization_id", "evidence_type", "tags"],
      sortable_attributes: ["collected_at", "file_size"]
    })
  end

  def index_asset(asset) do
    document = %{
      id: asset.id,
      organization_id: asset.organization_id,
      asset_type: asset.asset_type,
      identifier: asset.identifier,
      status: asset.status,
      tags: asset.tags,
      metadata: asset.metadata,
      first_seen: asset.first_seen |> DateTime.to_unix(),
      last_seen: asset.last_seen |> DateTime.to_unix()
    }

    Document.create_or_replace(get_client(), @asset_index, document)
  end

  def search_assets(query, filters \\ %{}) do
    search_params = %{
      q: query,
      filter: build_filter_string(filters),
      limit: Map.get(filters, :limit, 100),
      offset: Map.get(filters, :offset, 0)
    }

    case Index.search(get_client(), @asset_index, search_params) do
      {:ok, %{hits: hits}} ->
        asset_ids = Enum.map(hits, & &1["id"])
        {:ok, asset_ids}
      error -> error
    end
  end

  defp get_client do
    Meilisearch.Client.new(
      endpoint: Application.get_env(:prismatic, :meilisearch_url),
      api_key: Application.get_env(:prismatic, :meilisearch_key)
    )
  end

  defp build_filter_string(filters) do
    filters
    |> Enum.map(fn {key, value} ->
      cond do
        is_list(value) -> "#{key} IN [#{Enum.join(value, ", ")}]"
        is_binary(value) -> "#{key} = '#{value}'"
        true -> "#{key} = #{value}"
      end
    end)
    |> Enum.join(" AND ")
  end
end
```

### KuzuDB Graph Adapter

```elixir
defmodule Prismatic.Perimeter.Storage.KuzuAdapter do
  @moduledoc """
  KuzuDB adapter for graph queries on network topology
  """

  alias PrismaticStorageKuzudb.{Connection, Query}

  def setup_schema do
    queries = [
      # Create node tables
      """
      CREATE NODE TABLE Asset (
        id STRING PRIMARY KEY,
        organization_id STRING,
        asset_type STRING,
        identifier STRING,
        metadata MAP
      )
      """,

      # Create relationship tables
      """
      CREATE REL TABLE SUBDOMAIN_OF (FROM Asset TO Asset, confidence DOUBLE)
      """,

      """
      CREATE REL TABLE HOSTED_ON (FROM Asset TO Asset, discovered_at TIMESTAMP)
      """,

      """
      CREATE REL TABLE CONNECTS_TO (FROM Asset TO Asset, port INT32, protocol STRING)
      """
    ]

    conn = get_connection()
    Enum.each(queries, &Query.execute!(conn, &1))
  end

  def create_asset_node(asset) do
    query = """
    CREATE (a:Asset {
      id: $id,
      organization_id: $organization_id,
      asset_type: $asset_type,
      identifier: $identifier,
      metadata: $metadata
    })
    """

    params = %{
      id: asset.id,
      organization_id: asset.organization_id,
      asset_type: asset.asset_type,
      identifier: asset.identifier,
      metadata: Jason.encode!(asset.metadata)
    }

    Query.execute(get_connection(), query, params)
  end

  def create_relationship(source_id, target_id, relationship_type, properties \\ %{}) do
    query = case relationship_type do
      :subdomain_of ->
        """
        MATCH (s:Asset {id: $source_id}), (t:Asset {id: $target_id})
        CREATE (s)-[:SUBDOMAIN_OF {confidence: $confidence}]->(t)
        """

      :hosted_on ->
        """
        MATCH (s:Asset {id: $source_id}), (t:Asset {id: $target_id})
        CREATE (s)-[:HOSTED_ON {discovered_at: $discovered_at}]->(t)
        """

      :connects_to ->
        """
        MATCH (s:Asset {id: $source_id}), (t:Asset {id: $target_id})
        CREATE (s)-[:CONNECTS_TO {port: $port, protocol: $protocol}]->(t)
        """
    end

    params = Map.merge(properties, %{
      source_id: source_id,
      target_id: target_id
    })

    Query.execute(get_connection(), query, params)
  end

  def get_topology(organization_id, depth \\ 2) do
    query = """
    MATCH (a:Asset {organization_id: $org_id})-[r*1..#{depth}]-(connected)
    RETURN a, r, connected
    LIMIT 1000
    """

    params = %{org_id: organization_id}

    case Query.execute(get_connection(), query, params) do
      {:ok, result} ->
        topology = build_topology_from_result(result)
        {:ok, topology}
      error -> error
    end
  end

  def find_exposure_paths(asset_id) do
    query = """
    MATCH path = (internal:Asset {id: $asset_id})-[*]-(external:Asset {asset_type: 'domain'})
    WHERE internal.asset_type IN ['host', 'ip']
    RETURN path
    ORDER BY length(path) ASC
    LIMIT 10
    """

    params = %{asset_id: asset_id}
    Query.execute(get_connection(), query, params)
  end

  defp get_connection do
    PrismaticStorageKuzudb.Connection.get()
  end

  defp build_topology_from_result(result) do
    %{
      nodes: extract_nodes(result),
      edges: extract_edges(result),
      statistics: calculate_statistics(result)
    }
  end

  defp extract_nodes(result) do
    result
    |> Enum.flat_map(fn row ->
      [row["a"], row["connected"]]
    end)
    |> Enum.uniq_by(& &1["id"])
    |> Enum.map(&format_node/1)
  end

  defp extract_edges(result) do
    result
    |> Enum.flat_map(fn row ->
      row["r"] || []
    end)
    |> Enum.uniq()
    |> Enum.map(&format_edge/1)
  end

  defp format_node(node) do
    %{
      id: node["id"],
      type: node["asset_type"],
      identifier: node["identifier"],
      metadata: node["metadata"]
    }
  end

  defp format_edge(edge) do
    %{
      source: edge["source_id"],
      target: edge["target_id"],
      type: edge["type"],
      properties: Map.drop(edge, ["source_id", "target_id", "type"])
    }
  end

  defp calculate_statistics(result) do
    nodes = extract_nodes(result)
    edges = extract_edges(result)

    %{
      total_nodes: length(nodes),
      total_edges: length(edges),
      node_types: nodes |> Enum.group_by(& &1.type) |> Enum.map(fn {k, v} -> {k, length(v)} end),
      edge_types: edges |> Enum.group_by(& &1.type) |> Enum.map(fn {k, v} -> {k, length(v)} end)
    }
  end
end
```

## Performance Optimization

### Indexing Strategy

```sql
-- Composite indexes for common queries
CREATE INDEX idx_assets_org_type_status ON perimeter_assets(organization_id, asset_type, status);
CREATE INDEX idx_vuln_asset_severity_status ON perimeter_vulnerabilities(asset_id, severity, status);
CREATE INDEX idx_alerts_org_severity_status ON perimeter_alerts(organization_id, severity, status);

-- Partial indexes for active records
CREATE INDEX idx_assets_active ON perimeter_assets(organization_id, asset_type)
  WHERE status = 'active';
CREATE INDEX idx_vuln_open ON perimeter_vulnerabilities(asset_id, severity)
  WHERE status = 'open';
CREATE INDEX idx_alerts_active ON perimeter_alerts(organization_id, severity)
  WHERE status = 'active';

-- Full-text search indexes
CREATE INDEX idx_assets_identifier_trgm ON perimeter_assets USING gin(identifier gin_trgm_ops);
CREATE INDEX idx_evidence_title_trgm ON perimeter_evidence USING gin(title gin_trgm_ops);

-- Time-based partitioning for audit logs
-- Automated partition creation function
CREATE OR REPLACE FUNCTION create_monthly_partition()
RETURNS void AS $$
DECLARE
  partition_date date;
  partition_name text;
  start_date date;
  end_date date;
BEGIN
  partition_date := date_trunc('month', CURRENT_DATE + interval '1 month');
  partition_name := 'perimeter_audit_logs_y' ||
                   to_char(partition_date, 'YYYY') ||
                   'm' || to_char(partition_date, 'MM');
  start_date := partition_date;
  end_date := partition_date + interval '1 month';

  IF NOT EXISTS (
    SELECT 1 FROM pg_class WHERE relname = partition_name
  ) THEN
    EXECUTE format('CREATE TABLE %I PARTITION OF perimeter_audit_logs FOR VALUES FROM (%L) TO (%L)',
                   partition_name, start_date, end_date);
  END IF;
END;
$$ LANGUAGE plpgsql;

-- Schedule monthly partition creation
CREATE EXTENSION IF NOT EXISTS pg_cron;
SELECT cron.schedule('create-audit-partition', '0 0 25 * *', 'SELECT create_monthly_partition()');
```

### Query Optimization

```elixir
defmodule Prismatic.Perimeter.QueryOptimizer do
  @moduledoc """
  Query optimization strategies for Perimeter data
  """

  import Ecto.Query

  def get_active_assets_with_vulnerabilities(organization_id) do
    # Use subquery for better performance
    vulnerability_counts = from v in "perimeter_vulnerabilities",
      where: v.status == "open",
      group_by: v.asset_id,
      select: %{
        asset_id: v.asset_id,
        critical_count: filter(count(v.id), v.severity == "critical"),
        high_count: filter(count(v.id), v.severity == "high"),
        medium_count: filter(count(v.id), v.severity == "medium"),
        low_count: filter(count(v.id), v.severity == "low")
      }

    from a in "perimeter_assets",
      left_join: vc in subquery(vulnerability_counts),
      on: a.id == vc.asset_id,
      where: a.organization_id == ^organization_id and a.status == "active",
      select: %{
        asset: a,
        vulnerabilities: %{
          critical: coalesce(vc.critical_count, 0),
          high: coalesce(vc.high_count, 0),
          medium: coalesce(vc.medium_count, 0),
          low: coalesce(vc.low_count, 0)
        }
      }
  end

  def get_risk_trend_optimized(organization_id, days \\ 30) do
    # Use continuous aggregate for time-series data
    from rm in "perimeter_risk_daily_avg",
      where: rm.organization_id == ^organization_id and
             rm.day >= ago(^days, "day"),
      select: %{
        day: rm.day,
        metric_type: rm.metric_type,
        avg_value: rm.avg_value,
        max_value: rm.max_value,
        min_value: rm.min_value
      },
      order_by: [asc: rm.day]
  end

  def search_assets_optimized(organization_id, search_term) do
    # Use trigram similarity for fuzzy search
    from a in "perimeter_assets",
      where: a.organization_id == ^organization_id and
             fragment("? % ?", a.identifier, ^search_term),
      order_by: [desc: fragment("similarity(?, ?)", a.identifier, ^search_term)],
      limit: 100
  end
end
```

### Caching Strategy

```elixir
defmodule Prismatic.Perimeter.Cache do
  @moduledoc """
  Caching layer for frequently accessed Perimeter data
  """

  use Nebulex.Cache,
    otp_app: :prismatic,
    adapter: Nebulex.Adapters.Multilevel

  @ttl :timer.minutes(5)

  def get_or_compute(key, fun, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @ttl)

    case get(key) do
      nil ->
        value = fun.()
        put(key, value, ttl: ttl)
        value

      value ->
        value
    end
  end

  def invalidate_organization(organization_id) do
    # Invalidate all cached data for an organization
    delete_all({:organization, organization_id, :_})
  end

  def invalidate_asset(asset_id) do
    # Invalidate cached data for a specific asset
    delete_all({:asset, asset_id, :_})
  end
end
```

## Monitoring and Maintenance

### Database Health Monitoring

```elixir
defmodule Prismatic.Perimeter.Storage.HealthCheck do
  @moduledoc """
  Health monitoring for Perimeter storage systems
  """

  def check_all do
    checks = [
      check_postgres_health(),
      check_timescale_health(),
      check_meilisearch_health(),
      check_kuzu_health(),
      check_partition_health()
    ]

    %{
      overall: all_healthy?(checks),
      checks: checks,
      timestamp: DateTime.utc_now()
    }
  end

  defp check_postgres_health do
    query = "SELECT pg_database_size(current_database()) as size"

    case Ecto.Adapters.SQL.query(Repo, query) do
      {:ok, %{rows: [[size]]}} ->
        %{
          service: "postgresql",
          status: :healthy,
          metrics: %{
            database_size_mb: div(size, 1_048_576),
            connection_pool_size: get_pool_size(),
            active_connections: get_active_connections()
          }
        }

      {:error, error} ->
        %{
          service: "postgresql",
          status: :unhealthy,
          error: inspect(error)
        }
    end
  end

  defp check_partition_health do
    query = """
    SELECT
      schemaname,
      tablename,
      pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size,
      n_tup_ins as inserts,
      n_tup_upd as updates,
      n_tup_del as deletes
    FROM pg_stat_user_tables
    WHERE tablename LIKE 'perimeter_audit_logs_y%'
    ORDER BY tablename DESC
    LIMIT 12
    """

    case Ecto.Adapters.SQL.query(Repo, query) do
      {:ok, %{rows: rows}} ->
        partitions = Enum.map(rows, fn [schema, table, size, inserts, updates, deletes] ->
          %{
            table: table,
            size: size,
            operations: %{
              inserts: inserts,
              updates: updates,
              deletes: deletes
            }
          }
        end)

        %{
          service: "partitions",
          status: :healthy,
          partitions: partitions
        }

      {:error, error} ->
        %{
          service: "partitions",
          status: :unhealthy,
          error: inspect(error)
        }
    end
  end
end
```

### Maintenance Tasks

```elixir
defmodule Mix.Tasks.Perimeter.Storage.Maintain do
  use Mix.Task

  @shortdoc "Perform maintenance tasks on Perimeter storage"

  def run(args) do
    Application.ensure_all_started(:prismatic)

    case args do
      ["vacuum"] -> vacuum_tables()
      ["analyze"] -> analyze_tables()
      ["reindex"] -> reindex_tables()
      ["partition"] -> create_future_partitions()
      ["cleanup"] -> cleanup_old_data()
      _ -> IO.puts("Usage: mix perimeter.storage.maintain [vacuum|analyze|reindex|partition|cleanup]")
    end
  end

  defp vacuum_tables do
    tables = [
      "perimeter_assets",
      "perimeter_vulnerabilities",
      "perimeter_risk_assessments",
      "perimeter_audit_logs",
      "perimeter_evidence"
    ]

    Enum.each(tables, fn table ->
      IO.puts("Vacuuming #{table}...")
      Ecto.Adapters.SQL.query!(Repo, "VACUUM ANALYZE #{table}")
    end)

    IO.puts("Vacuum complete!")
  end

  defp create_future_partitions do
    # Create partitions for next 3 months
    for months_ahead <- 1..3 do
      date = Date.utc_today() |> Date.add(months_ahead * 30)
      year = date.year
      month = String.pad_leading("#{date.month}", 2, "0")

      partition_name = "perimeter_audit_logs_y#{year}m#{month}"
      start_date = Date.new!(year, date.month, 1)
      end_date = Date.add(start_date, 31)

      query = """
      CREATE TABLE IF NOT EXISTS #{partition_name}
      PARTITION OF perimeter_audit_logs
      FOR VALUES FROM ('#{start_date}') TO ('#{end_date}')
      """

      case Ecto.Adapters.SQL.query(Repo, query) do
        {:ok, _} -> IO.puts("Created partition: #{partition_name}")
        {:error, error} -> IO.puts("Error creating partition: #{inspect(error)}")
      end
    end
  end

  defp cleanup_old_data do
    # Clean up data older than retention period
    retention_days = Application.get_env(:prismatic, :perimeter_retention_days, 2555)
    cutoff_date = Date.utc_today() |> Date.add(-retention_days)

    # Archive old audit logs
    IO.puts("Archiving audit logs older than #{cutoff_date}...")

    query = """
    DELETE FROM perimeter_audit_logs
    WHERE created_at < $1
    """

    case Ecto.Adapters.SQL.query(Repo, query, [cutoff_date]) do
      {:ok, %{num_rows: count}} ->
        IO.puts("Archived #{count} audit log entries")

      {:error, error} ->
        IO.puts("Error archiving audit logs: #{inspect(error)}")
    end
  end
end
```

## Security Considerations

### Data Protection

1. **Encryption at Rest**
  - Enable PostgreSQL TDE (Transparent Data Encryption)
  - Encrypt S3/MinIO buckets for evidence storage
  - Use encrypted EBS volumes
1. **Encryption in Transit**
  - TLS 1.3 for all database connections
  - HTTPS for Meilisearch API
  - Encrypted replication streams
1. **Access Control**
  - Row-level security for multi-tenancy
  - Column-level encryption for sensitive fields
  - Audit all data access

### Compliance

```elixir
defmodule Prismatic.Perimeter.Compliance do
  @moduledoc """
  Compliance controls for Perimeter data
  """

  def encrypt_sensitive_field(value) do
    key = Application.get_env(:prismatic, :encryption_key)
    {:ok, encrypted} = Cloak.Ecto.SHA256.encrypt(value, key)
    encrypted
  end

  def apply_row_level_security(query, user) do
    organization_ids = get_user_organizations(user)

    from q in query,
      where: q.organization_id in ^organization_ids
  end

  def redact_pii(data) do
    data
    |> Map.update(:ip_address, nil, &redact_ip/1)
    |> Map.update(:email, nil, &redact_email/1)
  end

  defp redact_ip(ip) when is_binary(ip) do
    parts = String.split(ip, ".")
    "#{Enum.at(parts, 0)}.#{Enum.at(parts, 1)}.XXX.XXX"
  end

  defp redact_email(email) when is_binary(email) do
    [local, domain] = String.split(email, "@")
    "#{String.first(local)}***@#{domain}"
  end
end
```

## Conclusion

This storage architecture provides a robust, scalable foundation for the Perimeter MVP features:

- **Feature 6 (Risk Scorecard)**: Comprehensive risk storage with time-series metrics
- **Feature 9 (Audit & Evidence)**: Immutable audit trail with evidence artifacts
- **Feature 10 (Continuous Monitoring)**: Real-time change detection and alerting

The multi-backend approach ensures optimal performance for different data access patterns while
maintaining consistency and reliability. The architecture is designed to scale from small
deployments to enterprise-scale monitoring of thousands of assets.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
