defmodule PrismaticTestVersioning do
  @moduledoc """
  Versioned Test Fixtures and Enforcement Tracking System.

  A production-grade system for managing versioned test fixtures with:
  - Git-tracked version control
  - Machine-readable AND human-readable format (YAML with JSON schema validation)
  - Structured test scenarios, queries, and expected responses
  - Automatic enforcement result tracking
  - Regression detection

  ## Directory Structure

      test/fixtures/versioned/
      ├── v1/
      │   ├── queries/
      │   │   ├── osint_queries.yaml
      │   │   └── sanctions_queries.yaml
      │   ├── responses/
      │   │   └── expected_responses.yaml
      │   ├── scenarios/
      │   │   └── integration_scenarios.yaml
      │   └── manifest.yaml
      ├── enforcement/
      │   ├── results.json
      │   └── history/
      │       └── 2026-01-30-results.json
      └── README.md

  ## Usage

      # Load versioned fixtures
      {:ok, fixtures} = PrismaticTestVersioning.load_version("v1")

      # Get specific fixture
      {:ok, query} = PrismaticTestVersioning.get_fixture("v1", :queries, "osint-001")

      # Record test result (automatic enforcement tracking)
      :ok = PrismaticTestVersioning.record_result("osint-001", :pass, %{duration_ms: 150})

      # Check for regressions
      {:ok, regressions} = PrismaticTestVersioning.detect_regressions("v1")

  ## Fixture Format (YAML)

      version: "1.0.0"
      description: "OSINT query test fixtures"
      created: "2026-01-30"
      author: "Claude Opus 4.5"

      fixtures:
        - id: "osint-001"
          name: "Basic company lookup"
          description: "Test basic ARES company lookup"
          input:
            query_type: "company"
            ico: "12345678"
          expected_output:
            status: "success"
            has_data: true
          tags: ["osint", "ares", "company"]

  ## Schema Validation

  All fixtures are validated against JSON schemas before loading.
  Invalid fixtures will be rejected with detailed error messages.

  ## Enforcement Tracking

  Test results are automatically tracked with:
  - Pass/fail status
  - Execution timestamp
  - Duration metrics
  - Error details (for failures)
  - Regression detection against historical results
  """

  alias PrismaticTestVersioning.{Loader, Enforcement, Validation}

  @type version :: String.t()
  @type fixture_type :: :queries | :responses | :scenarios
  @type fixture_id :: String.t()
  @type result_status :: :pass | :fail | :skip | :error

  @doc """
  Loads all fixtures for a specific version.

  ## Examples

      {:ok, fixtures} = PrismaticTestVersioning.load_version("v1")

  """
  @spec load_version(version()) :: {:ok, map()} | {:error, term()}
  def load_version(version) do
    Loader.load_version(version)
  end

  @doc """
  Gets a specific fixture by version, type, and ID.

  ## Examples

      {:ok, fixture} = PrismaticTestVersioning.get_fixture("v1", :queries, "osint-001")

  """
  @spec get_fixture(version(), fixture_type(), fixture_id()) :: {:ok, map()} | {:error, :not_found}
  def get_fixture(version, type, id) do
    Loader.get_fixture(version, type, id)
  end

  @doc """
  Lists all fixtures for a version and type.

  ## Examples

      {:ok, fixtures} = PrismaticTestVersioning.list_fixtures("v1", :queries)

  """
  @spec list_fixtures(version(), fixture_type()) :: {:ok, list(map())} | {:error, term()}
  def list_fixtures(version, type) do
    Loader.list_fixtures(version, type)
  end

  @doc """
  Records a test result for enforcement tracking.

  Results are automatically persisted and used for regression detection.

  ## Examples

      :ok = PrismaticTestVersioning.record_result("osint-001", :pass, %{duration_ms: 150})
      :ok = PrismaticTestVersioning.record_result("osint-002", :fail, %{error: "timeout"})

  """
  @spec record_result(fixture_id(), result_status(), map()) :: :ok | {:error, term()}
  def record_result(fixture_id, status, metadata \\ %{}) do
    Enforcement.record_result(fixture_id, status, metadata)
  end

  @doc """
  Detects regressions by comparing current results against historical data.

  ## Examples

      {:ok, regressions} = PrismaticTestVersioning.detect_regressions("v1")
      # => [%{fixture_id: "osint-001", previous: :pass, current: :fail}]

  """
  @spec detect_regressions(version()) :: {:ok, list(map())} | {:error, term()}
  def detect_regressions(version) do
    Enforcement.detect_regressions(version)
  end

  @doc """
  Validates fixtures against their JSON schemas.

  ## Examples

      {:ok, :valid} = PrismaticTestVersioning.validate_fixtures("v1")
      {:error, errors} = PrismaticTestVersioning.validate_fixtures("v1")

  """
  @spec validate_fixtures(version()) :: {:ok, :valid} | {:error, list(map())}
  def validate_fixtures(version) do
    Validation.validate_all(version)
  end

  @doc """
  Returns the current enforcement summary.

  ## Examples

      {:ok, summary} = PrismaticTestVersioning.enforcement_summary()
      # => %{total: 100, passed: 95, failed: 3, skipped: 2, pass_rate: 0.95}

  """
  @spec enforcement_summary() :: {:ok, map()}
  def enforcement_summary do
    Enforcement.summary()
  end

  @doc """
  Lists all available versions.

  ## Examples

      {:ok, versions} = PrismaticTestVersioning.list_versions()
      # => ["v1", "v2"]

  """
  @spec list_versions() :: {:ok, list(String.t())}
  def list_versions do
    Loader.list_versions()
  end
end
