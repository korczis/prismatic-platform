defmodule PrismaticCompliance.Behaviours.IRContext do
  @moduledoc """
  Behaviour defining the interface for accessing IR/PVM investigation results.

  This behaviour enables testability by allowing mock implementations for testing
  and real implementations for production. It provides a clean abstraction over
  the IR/PVM system without requiring changes to existing code.

  ## Purpose

  - **Decoupling**: Separates compliance logic from IR/PVM internals
  - **Testability**: Enables mock implementations for unit testing
  - **Flexibility**: Allows different data sources (database, API, files)
  - **Read-only**: Guarantees no modifications to source data

  ## Implementation

  To create a custom IR context:

      defmodule MyApp.CustomIRContext do
        @behaviour PrismaticCompliance.Behaviours.IRContext

        @impl true
        def fetch_investigation_results(investigation_id) do
          # Custom implementation
          {:ok, results}
        end

        @impl true
        def fetch_case(case_id) do
          # Custom implementation
          {:ok, case}
        end
      end

  ## Configuration

  Set the default context in your config:

      config :prismatic_compliance,
        ir_context: MyApp.CustomIRContext

  """

  @type investigation_id :: String.t() | binary()
  @type case_id :: String.t() | binary()
  @type run_id :: String.t() | binary()
  @type ir_result :: map()
  @type case_data :: map()
  @type run_data :: map()
  @type error :: :not_found | :access_denied | term()

  @doc """
  Fetches all IR results for a given investigation.

  Returns a list of IR result maps containing OSINT data, analysis,
  and evidence from the investigation pipeline.

  ## Expected Result Structure

  Each IR result should contain at minimum:
  - `agent_id` - Identifier of the agent that produced the result
  - `artifact_type` - Type of artifact (:osint_data, :analysis, :evidence, etc.)
  - `data` - The actual result data
  - `confidence` - Confidence score (0.0-1.0)
  - `timestamp` - When the result was produced

  ## Examples

      {:ok, results} = MyContext.fetch_investigation_results("inv-123")
      [
        %{
          agent_id: "email-intelligence-specialist",
          artifact_type: :osint_data,
          data: %{breaches: [...], reputation: ...},
          confidence: 0.87,
          timestamp: ~U[2025-01-15 10:30:00Z]
        },
        ...
      ]

  """
  @callback fetch_investigation_results(investigation_id()) ::
              {:ok, [ir_result()]} | {:error, error()}

  @doc """
  Fetches a specific investigation case by ID.

  Returns case metadata including identifier, type, status, and timestamps.

  ## Expected Case Structure

  - `id` - Unique case identifier
  - `identifier` - Target identifier (email, ICO, etc.)
  - `identifier_type` - Type of identifier
  - `status` - Current case status
  - `metadata` - Additional case metadata

  ## Examples

      {:ok, case} = MyContext.fetch_case("case-456")
      %{
        id: "case-456",
        identifier: "test@example.com",
        identifier_type: :email,
        status: :completed,
        metadata: %{source: "manual"}
      }

  """
  @callback fetch_case(case_id()) :: {:ok, case_data()} | {:error, error()}

  @doc """
  Fetches a specific epistemic run by ID.

  Returns run metadata including status, progress, and agent information.

  ## Expected Run Structure

  - `id` - Unique run identifier
  - `case_id` - Associated case ID
  - `status` - Current run status
  - `progress` - Progress information
  - `agents_used` - List of agents invoked

  ## Examples

      {:ok, run} = MyContext.fetch_run("run-789")
      %{
        id: "run-789",
        case_id: "case-456",
        status: :completed,
        progress: %{completion_pct: 100},
        agents_used: ["email-intelligence-specialist", "risk-commander"]
      }

  """
  @callback fetch_run(run_id()) :: {:ok, run_data()} | {:error, error()}

  @doc """
  Fetches IR results filtered by artifact type.

  Useful for extracting only specific types of evidence
  (e.g., only OSINT data, only risk analysis).

  ## Examples

      {:ok, osint_results} = MyContext.fetch_results_by_type(
        "inv-123",
        :osint_data
      )

  """
  @callback fetch_results_by_type(investigation_id(), atom()) ::
              {:ok, [ir_result()]} | {:error, error()}

  @doc """
  Fetches IR results filtered by agent ID.

  Useful for extracting results from specific agents
  (e.g., only email intelligence results).

  ## Examples

      {:ok, email_results} = MyContext.fetch_results_by_agent(
        "inv-123",
        "email-intelligence-specialist"
      )

  """
  @callback fetch_results_by_agent(investigation_id(), String.t()) ::
              {:ok, [ir_result()]} | {:error, error()}

  @doc """
  Lists all available investigations.

  Returns a list of investigation IDs, optionally filtered by status.

  ## Options

  - `:status` - Filter by status (:completed, :running, etc.)
  - `:limit` - Maximum number of results
  - `:since` - Only investigations after this timestamp

  ## Examples

      {:ok, ids} = MyContext.list_investigations(status: :completed, limit: 100)

  """
  @callback list_investigations(keyword()) :: {:ok, [investigation_id()]} | {:error, error()}

  # Mark optional callbacks
  @optional_callbacks fetch_results_by_type: 2,
                      fetch_results_by_agent: 2,
                      list_investigations: 1
end
