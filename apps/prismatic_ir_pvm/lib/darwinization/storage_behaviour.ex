defmodule Darwinization.StorageBehaviour do
  @moduledoc """
  Behaviour definition for Darwin Engine storage backends.

  This module defines the contract that all storage implementations must follow,
  enabling consistent operations across ETS, Ecto, and Hybrid storage backends.

  ## Storage Operations

  All storage backends must implement:

  - **Lineage Operations**: CRUD for lineage structs
  - **FitnessStats Operations**: CRUD for aggregated fitness statistics
  - **FitnessSample Operations**: Append-only sample recording
  - **Query Operations**: Filtering and listing capabilities
  - **Lifecycle Operations**: Initialization, health checks, cleanup

  ## Implementation Requirements

  - All operations should be thread-safe
  - Errors should be returned as `{:error, term()}` tuples
  - Success operations return `:ok` or `{:ok, result}`
  - Implementations must handle concurrent access

  ## Error Types

  Standard error types returned by storage operations:

  - `:not_found` - Requested entity does not exist
  - `:already_exists` - Entity with given ID already exists
  - `:validation_error` - Input failed validation
  - `:storage_error` - Backend-specific storage failure
  - `:connection_error` - Database connection issue (Ecto only)
  - `:timeout` - Operation timed out

  ## Examples

  Implementing a custom storage backend:

      defmodule MyApp.CustomStorage do
        @behaviour Darwinization.StorageBehaviour

        @impl true
        def init(opts) do
          # Initialize storage
          {:ok, state}
        end

        @impl true
        def put_lineage(lineage, state) do
          # Store lineage
          {:ok, state}
        end

        # ... implement all callbacks
      end
  """

  alias Darwinization.{FitnessSample, FitnessStats, Lineage}

  # Type definitions
  @type lineage_id :: String.t()
  @type task_type :: String.t()
  @type state :: term()
  @type filter :: keyword()
  @type error :: {:error, error_reason()}
  @type error_reason ::
          :not_found
          | :already_exists
          | :validation_error
          | :storage_error
          | :connection_error
          | :timeout
          | {:invalid_input, term()}
          | term()

  @type health_status :: %{
          status: :healthy | :degraded | :unhealthy,
          backend: atom(),
          details: map()
        }

  # ============================================================================
  # Lifecycle Callbacks
  # ============================================================================

  @doc """
  Initializes the storage backend.

  Called during startup to prepare the storage backend for operations.

  ## Parameters

  - `opts` - Backend-specific configuration options

  ## Returns

  - `{:ok, state}` - Successfully initialized with internal state
  - `{:error, reason}` - Initialization failed

  ## Options

  Common options across backends:

  - `:name` - Registered name for the backend
  - `:timeout` - Operation timeout in milliseconds (default: 5000)

  Backend-specific options are documented in each implementation.
  """
  @callback init(opts :: keyword()) :: {:ok, state()} | error()

  @doc """
  Performs a health check on the storage backend.

  Returns current health status including connectivity and performance metrics.

  ## Parameters

  - `state` - Current backend state

  ## Returns

  - `{:ok, health_status}` - Health check completed with status
  - `{:error, reason}` - Health check failed
  """
  @callback health_check(state()) :: {:ok, health_status()} | error()

  @doc """
  Gracefully shuts down the storage backend.

  Performs cleanup operations and releases resources.

  ## Parameters

  - `state` - Current backend state

  ## Returns

  - `:ok` - Successfully shut down
  - `{:error, reason}` - Shutdown failed
  """
  @callback shutdown(state()) :: :ok | error()

  # ============================================================================
  # Lineage Operations
  # ============================================================================

  @doc """
  Stores a lineage in the backend.

  Creates or updates a lineage record. If the lineage already exists,
  it is updated with the new values.

  ## Parameters

  - `lineage` - Lineage struct to store
  - `state` - Current backend state

  ## Returns

  - `{:ok, state}` - Successfully stored
  - `{:error, reason}` - Storage failed

  ## Examples

      lineage = %Lineage{id: "lin_123", ...}
      {:ok, state} = Storage.put_lineage(lineage, state)
  """
  @callback put_lineage(Lineage.t(), state()) :: {:ok, state()} | error()

  @doc """
  Retrieves a lineage by ID.

  ## Parameters

  - `lineage_id` - Unique identifier for the lineage
  - `state` - Current backend state

  ## Returns

  - `{:ok, lineage, state}` - Lineage found
  - `{:error, :not_found}` - Lineage does not exist
  - `{:error, reason}` - Retrieval failed
  """
  @callback get_lineage(lineage_id(), state()) ::
              {:ok, Lineage.t(), state()} | error()

  @doc """
  Lists lineages matching the given filters.

  ## Parameters

  - `filters` - Keyword list of filter criteria:
    - `:task_type` - Filter by task type
    - `:status` - Filter by status (:active, :experimental, :deprecated)
    - `:origin` - Filter by parent lineage ID
    - `:limit` - Maximum results (default: 100)
    - `:offset` - Results offset for pagination
  - `state` - Current backend state

  ## Returns

  - `{:ok, lineages, state}` - List of matching lineages
  - `{:error, reason}` - Query failed
  """
  @callback list_lineages(filter(), state()) ::
              {:ok, [Lineage.t()], state()} | error()

  @doc """
  Deletes a lineage by ID.

  ## Parameters

  - `lineage_id` - Unique identifier for the lineage
  - `state` - Current backend state

  ## Returns

  - `{:ok, state}` - Successfully deleted
  - `{:error, :not_found}` - Lineage does not exist
  - `{:error, reason}` - Deletion failed
  """
  @callback delete_lineage(lineage_id(), state()) :: {:ok, state()} | error()

  # ============================================================================
  # FitnessStats Operations
  # ============================================================================

  @doc """
  Stores or updates fitness statistics for a lineage.

  ## Parameters

  - `lineage_id` - Lineage identifier
  - `stats` - FitnessStats struct to store
  - `state` - Current backend state

  ## Returns

  - `{:ok, state}` - Successfully stored
  - `{:error, reason}` - Storage failed
  """
  @callback put_fitness_stats(lineage_id(), FitnessStats.t(), state()) ::
              {:ok, state()} | error()

  @doc """
  Retrieves fitness statistics for a lineage.

  ## Parameters

  - `lineage_id` - Lineage identifier
  - `state` - Current backend state

  ## Returns

  - `{:ok, stats, state}` - Statistics found
  - `{:error, :not_found}` - No statistics exist
  - `{:error, reason}` - Retrieval failed
  """
  @callback get_fitness_stats(lineage_id(), state()) ::
              {:ok, FitnessStats.t(), state()} | error()

  @doc """
  Lists fitness statistics with optional filters.

  ## Parameters

  - `filters` - Keyword list of filter criteria:
    - `:min_fitness` - Minimum fitness score
    - `:min_samples` - Minimum sample count
    - `:limit` - Maximum results
  - `state` - Current backend state

  ## Returns

  - `{:ok, stats_list, state}` - List of {lineage_id, stats} tuples
  - `{:error, reason}` - Query failed
  """
  @callback list_fitness_stats(filter(), state()) ::
              {:ok, [{lineage_id(), FitnessStats.t()}], state()} | error()

  @doc """
  Deletes fitness statistics for a lineage.

  ## Parameters

  - `lineage_id` - Lineage identifier
  - `state` - Current backend state

  ## Returns

  - `{:ok, state}` - Successfully deleted
  - `{:error, :not_found}` - Statistics do not exist
  - `{:error, reason}` - Deletion failed
  """
  @callback delete_fitness_stats(lineage_id(), state()) ::
              {:ok, state()} | error()

  # ============================================================================
  # FitnessSample Operations
  # ============================================================================

  @doc """
  Records a fitness sample for a lineage.

  Samples are append-only and cannot be modified after recording.

  ## Parameters

  - `sample` - FitnessSample to record
  - `state` - Current backend state

  ## Returns

  - `{:ok, state}` - Successfully recorded
  - `{:error, reason}` - Recording failed
  """
  @callback record_sample(FitnessSample.t(), state()) ::
              {:ok, state()} | error()

  @doc """
  Lists samples for a lineage with optional filters.

  ## Parameters

  - `lineage_id` - Lineage identifier
  - `filters` - Keyword list of filter criteria:
    - `:since` - Samples after this DateTime
    - `:until` - Samples before this DateTime
    - `:limit` - Maximum results (default: 100)
    - `:success_only` - Only successful samples
  - `state` - Current backend state

  ## Returns

  - `{:ok, samples, state}` - List of matching samples
  - `{:error, reason}` - Query failed
  """
  @callback list_samples(lineage_id(), filter(), state()) ::
              {:ok, [FitnessSample.t()], state()} | error()

  # ============================================================================
  # Aggregate Operations
  # ============================================================================

  @doc """
  Returns storage statistics and metrics.

  ## Parameters

  - `state` - Current backend state

  ## Returns

  - `{:ok, info, state}` - Storage statistics
  - `{:error, reason}` - Query failed
  """
  @callback info(state()) :: {:ok, map(), state()} | error()

  @doc """
  Counts entities matching filters.

  ## Parameters

  - `entity_type` - `:lineages`, `:fitness_stats`, or `:samples`
  - `filters` - Filter criteria
  - `state` - Current backend state

  ## Returns

  - `{:ok, count, state}` - Entity count
  - `{:error, reason}` - Count failed
  """
  @callback count(atom(), filter(), state()) ::
              {:ok, non_neg_integer(), state()} | error()

  # ============================================================================
  # Optional Callbacks (with defaults)
  # ============================================================================

  @doc """
  Performs batch insert of lineages.

  Optional callback with default implementation that iterates.

  ## Parameters

  - `lineages` - List of lineages to insert
  - `state` - Current backend state

  ## Returns

  - `{:ok, state}` - All lineages stored
  - `{:error, {failed_lineage_ids, reason}}` - Partial failure
  """
  @callback batch_put_lineages([Lineage.t()], state()) ::
              {:ok, state()} | {:error, {[lineage_id()], term()}}

  @doc """
  Performs batch delete of lineages.

  Optional callback with default implementation that iterates.

  ## Parameters

  - `lineage_ids` - List of lineage IDs to delete
  - `state` - Current backend state

  ## Returns

  - `{:ok, state}` - All lineages deleted
  - `{:error, {failed_ids, reason}}` - Partial failure
  """
  @callback batch_delete_lineages([lineage_id()], state()) ::
              {:ok, state()} | {:error, {[lineage_id()], term()}}

  @optional_callbacks [batch_put_lineages: 2, batch_delete_lineages: 2]
end
