defmodule AppAiDrift do
  @moduledoc """
  AI Drift Detection and Governance Platform.

  The only audit-grade AI governance layer with statistical correction.

  ## Product Architecture

  AI Drift is structured as a standalone product with three integration points:

  1. **DD Engine Integration** -- Due Diligence investigations are enriched
     with drift governance context via `AppAiDrift.Product.Facade`
  2. **Capital Scoring Protection** -- Scoring models are protected by
     drift-aware risk adjustment via `AppAiDrift.Product.Facade`
  3. **Web Command Center** -- The UI is a pure read-only consumer of
     governance data, with no scoring logic

  ## Entry Points

  - `AppAiDrift.Product.Facade` -- Primary product facade for all integrations
  - `AppAiDrift.Product.Contract` -- Enterprise API contract specification
  - `AppAiDrift.Product.DDPipeline` -- DD pipeline engine integration
  - `AppAiDrift.Governance` -- HRAiME governance pipeline

  ## Compliance Frameworks

  - EU AI Act (Articles 9, 13, 14, 15, 61)
  - ISO/IEC 42001:2023
  - NIST AI RMF 1.0
  - SOC 2 Type II
  """

  alias AppAiDrift.Product.{Contract, Facade}

  @doc """
  Returns the product version.
  """
  @spec version() :: String.t()
  defdelegate version, to: Contract

  @doc """
  Returns the complete product manifest.
  """
  @spec product_manifest() :: map()
  defdelegate product_manifest, to: Facade

  @doc """
  Returns all product capabilities with operational status.
  """
  @spec capabilities() :: [map()]
  defdelegate capabilities, to: Facade

  @doc """
  Provides drift assessment for a DD entity investigation.
  """
  @spec drift_assessment(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate drift_assessment(system_id, opts \\ []),
    to: Facade,
    as: :drift_assessment_for_entity

  @doc """
  Provides drift-aware risk context for capital scoring.
  """
  @spec risk_context(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate risk_context(system_id, opts \\ []), to: Facade, as: :risk_context_for_scoring

  @doc """
  Returns governance dashboard data for the Web Command Center.
  """
  @spec dashboard_data(keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate dashboard_data(opts \\ []), to: Facade

  @doc """
  Returns real-time telemetry snapshot.
  """
  @spec telemetry_snapshot() :: map()
  defdelegate telemetry_snapshot, to: Facade

  @doc """
  Returns compliance overview for a tenant.
  """
  @spec compliance_overview(String.t()) :: {:ok, map()} | {:error, term()}
  defdelegate compliance_overview(tenant_id), to: Facade
end
