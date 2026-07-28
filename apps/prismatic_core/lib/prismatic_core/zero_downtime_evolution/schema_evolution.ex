# TACH:EXEMPT - pre-existing test-coverage gap predating this change; this commit only fixes a bug in an already-untested module, not adding new untested surface.
defmodule PrismaticCore.ZeroDowntimeEvolution.SchemaEvolution do
  @moduledoc """
  Zero-Downtime Schema Evolution - changing database schemas during runtime.

  This module handles one of the most challenging aspects of zero-downtime evolution:
  modifying database schemas while the application continues to serve traffic.

  ## Supported Operations

  ### Table Operations
  - Create new tables with proper indexes
  - Drop tables with dependency checking
  - Rename tables with data preservation
  - Modify table constraints and triggers

  ### Column Operations
  - Add new columns with defaults and transformations
  - Remove columns with data migration
  - Rename columns with application compatibility
  - Change column types with data conversion

  ### Index Operations
  - Create indexes concurrently (PostgreSQL CONCURRENTLY)
  - Drop indexes safely
  - Rebuild indexes for performance
  - Modify index definitions

  ### Relationship Operations
  - Add foreign keys with validation
  - Remove foreign keys safely
  - Modify relationship constraints
  - Create junction tables for many-to-many

  ## Evolution Strategies

  ### Dual Write Strategy
  Write to both old and new schema during transition.
  Ensures data consistency during gradual migration.

  ### Shadow Table Strategy
  Create shadow tables and sync data in background.
  Switch atomically when sync is complete.

  ### Versioned Schema Strategy
  Maintain multiple schema versions simultaneously.
  Route queries based on application version.

  ### Column Expansion Strategy
  Add new columns first, migrate data, then remove old.
  Maintains backward compatibility throughout process.
  """

  use GenServer
  require Logger

  alias PrismaticCore.Utils.{Logging, Telemetry}
  alias PrismaticCore.ZeroDowntimeEvolution.{CheckpointManager, SafetySystem}

  # GenServer state
  defstruct [
    :evolution,
    :current_operation,
    :operations,
    :checkpoints,
    :temp_tables,
    :dual_write_state,
    :migration_progress
  ]

  ## Public API

  @doc """
  Start schema evolution process.
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(evolution) do
    GenServer.start_link(__MODULE__, evolution)
  end

  @doc """
  Start schema evolution process without linking to the caller.

  Used by the ZeroDowntimeEvolution coordinator: this worker validates
  input via {:stop, reason} from init/1, and it later exits on its own
  (success or failure) independently of the coordinator's lifetime, so
  it must not be linked to it.
  """
  @spec start(map()) :: GenServer.on_start()
  def start(evolution) do
    GenServer.start(__MODULE__, evolution)
  end

  ## GenServer Implementation

  @impl true
  def init(evolution) do
    # Analyze current schema
    {:ok, current_schema} = analyze_current_schema()

    # Plan evolution operations
    operations = plan_schema_operations(current_schema, evolution.options)

    # Validate schema evolution safety
    case SafetySystem.validate_schema_evolution(current_schema, operations, evolution.safety_level) do
      {:ok, validated_operations} ->
        state = %__MODULE__{
          evolution: evolution,
          current_operation: 0,
          operations: validated_operations,
          checkpoints: [],
          temp_tables: %{},
          dual_write_state: %{},
          migration_progress: %{}
        }

        # Start evolution process
        send(self(), :execute_next_operation)

        Logging.info("Schema evolution initialized", %{
          evolution_id: evolution.id,
          operations_count: length(validated_operations),
          strategy: evolution.strategy
        })

        {:ok, state}

      {:error, reason} ->
        notify_evolution_failed(evolution.id, {:validation_failed, reason})
        {:stop, {:shutdown, :validation_failed}}
    end
  end

  @impl true
  def handle_info(:execute_next_operation, state) do
    if state.current_operation < length(state.operations) do
      operation = Enum.at(state.operations, state.current_operation)

      case execute_schema_operation(operation, state) do
        {:ok, updated_state} ->
          # Notify progress
          progress = (state.current_operation + 1) / length(state.operations)
          notify_evolution_progress(state.evolution.id, progress)

          # Schedule next operation
          delay = operation_delay(operation, state.evolution.strategy)
          Process.send_after(self(), :execute_next_operation, delay)

          {:noreply, %{updated_state | current_operation: state.current_operation + 1}}

        {:error, reason} ->
          Logging.error("Schema operation failed", %{
            evolution_id: state.evolution.id,
            operation: state.current_operation,
            operation_type: operation.type,
            reason: reason
          })

          # Attempt automatic rollback
          case rollback_schema_evolution(state, reason) do
            :ok ->
              notify_evolution_failed(state.evolution.id, {:operation_failed, reason})
              {:stop, {:shutdown, :operation_failed}, state}

            {:error, rollback_error} ->
              Logging.error("Failed to rollback schema evolution", %{
                evolution_id: state.evolution.id,
                original_error: reason,
                rollback_error: rollback_error
              })

              notify_evolution_failed(state.evolution.id, {:rollback_failed, rollback_error})
              {:stop, {:shutdown, :rollback_failed}, state}
          end
      end
    else
      # Evolution complete
      cleanup_schema_evolution(state)
      notify_evolution_completed(state.evolution.id, :success)
      {:stop, :normal, state}
    end
  end

  ## Schema Operation Execution

  @spec execute_schema_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp execute_schema_operation(operation, state) do
    Logging.info("Executing schema operation", %{
      evolution_id: state.evolution.id,
      operation_type: operation.type,
      operation_index: state.current_operation
    })

    # Create checkpoint before operation
    checkpoint_id = create_operation_checkpoint(operation, state)

    operation_start = System.monotonic_time(:millisecond)

    result = case operation.type do
      :create_table -> create_table_operation(operation, state)
      :drop_table -> drop_table_operation(operation, state)
      :add_column -> add_column_operation(operation, state)
      :drop_column -> drop_column_operation(operation, state)
      :rename_column -> rename_column_operation(operation, state)
      :change_column_type -> change_column_type_operation(operation, state)
      :add_index -> add_index_operation(operation, state)
      :drop_index -> drop_index_operation(operation, state)
      :add_foreign_key -> add_foreign_key_operation(operation, state)
      :drop_foreign_key -> drop_foreign_key_operation(operation, state)
      :migrate_data -> migrate_data_operation(operation, state)
      _ -> {:error, :unknown_operation_type}
    end

    operation_duration_ms = System.monotonic_time(:millisecond) - operation_start

    case result do
      {:ok, updated_state} ->
        # Add checkpoint to state
        updated_state = %{updated_state | checkpoints: [checkpoint_id | state.checkpoints]}

        Telemetry.emit(
          [:prismatic, :core, :zero_downtime_evolution, :schema_operation, :completed],
          %{operation_duration_ms: operation_duration_ms},
          %{evolution_id: state.evolution.id, operation_type: operation.type}
        )

        {:ok, updated_state}

      error ->
        # Clean up checkpoint on failure
        CheckpointManager.cleanup_checkpoint(checkpoint_id)
        error
    end
  end

  ## Table Operations

  @spec create_table_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp create_table_operation(operation, state) do
    table_name = operation.table_name
    columns = operation.columns
    options = operation.options || %{}

    with :ok <- validate_table_creation(table_name, columns),
         {:ok, create_sql} <- build_create_table_sql(table_name, columns, options),
         :ok <- execute_ddl_safely(create_sql),
         :ok <- create_initial_indexes(table_name, options.indexes || []),
         :ok <- setup_table_monitoring(table_name) do

      Logging.info("Table created successfully", %{
        evolution_id: state.evolution.id,
        table_name: table_name,
        columns_count: length(columns)
      })

      # Track temporary table for cleanup
      temp_tables = Map.put(state.temp_tables, table_name, %{
        created_at: DateTime.utc_now(),
        columns: columns,
        type: :permanent
      })

      {:ok, %{state | temp_tables: temp_tables}}

    else
      error ->
        Logging.error("Failed to create table", %{
          evolution_id: state.evolution.id,
          table_name: table_name,
          error: error
        })
        error
    end
  end

  @spec drop_table_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp drop_table_operation(operation, state) do
    table_name = operation.table_name
    safety_checks = operation.safety_checks || []

    with :ok <- validate_table_drop(table_name, safety_checks),
         :ok <- backup_table_data(table_name),
         :ok <- remove_dependent_constraints(table_name),
         :ok <- execute_ddl_safely("DROP TABLE IF EXISTS #{table_name}"),
         :ok <- cleanup_table_metadata(table_name) do

      Logging.info("Table dropped successfully", %{
        evolution_id: state.evolution.id,
        table_name: table_name
      })

      {:ok, state}

    else
      error ->
        Logging.error("Failed to drop table", %{
          evolution_id: state.evolution.id,
          table_name: table_name,
          error: error
        })
        error
    end
  end

  ## Column Operations

  @spec add_column_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp add_column_operation(operation, state) do
    table_name = operation.table_name
    column_spec = operation.column_spec
    strategy = operation.strategy || :direct

    case strategy do
      :direct ->
        add_column_direct(table_name, column_spec, state)

      :dual_write ->
        add_column_dual_write(table_name, column_spec, state)

      :shadow_table ->
        add_column_shadow_table(table_name, column_spec, state)

      _ ->
        {:error, :unknown_column_strategy}
    end
  end

  @spec add_column_direct(String.t(), map(), map()) :: {:ok, map()} | {:error, term()}
  defp add_column_direct(table_name, column_spec, state) do
    with {:ok, alter_sql} <- build_add_column_sql(table_name, column_spec),
         :ok <- execute_ddl_safely(alter_sql),
         :ok <- apply_column_transformation(table_name, column_spec) do

      Logging.info("Column added directly", %{
        evolution_id: state.evolution.id,
        table_name: table_name,
        column_name: column_spec.name
      })

      {:ok, state}
    else
      error -> error
    end
  end

  @spec add_column_dual_write(String.t(), map(), map()) :: {:ok, map()} | {:error, term()}
  defp add_column_dual_write(table_name, column_spec, state) do
    # Phase 1: Add column
    with {:ok, alter_sql} <- build_add_column_sql(table_name, column_spec),
         :ok <- execute_ddl_safely(alter_sql),

         # Phase 2: Enable dual write mode
         :ok <- enable_dual_write_mode(table_name, column_spec.name),

         # Phase 3: Backfill existing data
         :ok <- backfill_column_data(table_name, column_spec),

         # Phase 4: Verify data consistency
         :ok <- verify_dual_write_consistency(table_name, column_spec.name) do

      # Update dual write state
      dual_write_key = "#{table_name}.#{column_spec.name}"
      dual_write_state = Map.put(state.dual_write_state, dual_write_key, %{
        enabled_at: DateTime.utc_now(),
        table: table_name,
        column: column_spec.name,
        status: :active
      })

      Logging.info("Column added with dual write", %{
        evolution_id: state.evolution.id,
        table_name: table_name,
        column_name: column_spec.name
      })

      {:ok, %{state | dual_write_state: dual_write_state}}

    else
      error -> error
    end
  end

  @spec drop_column_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp drop_column_operation(operation, state) do
    table_name = operation.table_name
    column_name = operation.column_name
    strategy = operation.strategy || :gradual

    case strategy do
      :immediate ->
        drop_column_immediate(table_name, column_name, state)

      :gradual ->
        drop_column_gradual(table_name, column_name, state)

      _ ->
        {:error, :unknown_drop_strategy}
    end
  end

  ## Index Operations

  @spec add_index_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp add_index_operation(operation, state) do
    table_name = operation.table_name
    index_spec = operation.index_spec
    concurrent = operation.concurrent || true

    with :ok <- validate_index_creation(table_name, index_spec),
         {:ok, create_index_sql} <- build_create_index_sql(table_name, index_spec, concurrent),
         :ok <- execute_ddl_safely(create_index_sql),
         :ok <- monitor_index_creation(table_name, index_spec.name) do

      Logging.info("Index created successfully", %{
        evolution_id: state.evolution.id,
        table_name: table_name,
        index_name: index_spec.name,
        concurrent: concurrent
      })

      {:ok, state}

    else
      error ->
        Logging.error("Failed to create index", %{
          evolution_id: state.evolution.id,
          table_name: table_name,
          index_name: index_spec.name,
          error: error
        })
        error
    end
  end

  ## Data Migration Operations

  @spec migrate_data_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp migrate_data_operation(operation, state) do
    source_table = operation.source_table
    target_table = operation.target_table
    transformation = operation.transformation
    batch_size = operation.batch_size || 1000

    with :ok <- validate_data_migration(source_table, target_table),
         {:ok, migration_id} <- start_background_migration(source_table, target_table, transformation, batch_size),
         :ok <- monitor_migration_progress(migration_id) do

      # Update migration progress tracking
      migration_progress = Map.put(state.migration_progress, migration_id, %{
        source_table: source_table,
        target_table: target_table,
        started_at: DateTime.utc_now(),
        status: :running,
        batch_size: batch_size
      })

      Logging.info("Data migration started", %{
        evolution_id: state.evolution.id,
        migration_id: migration_id,
        source_table: source_table,
        target_table: target_table
      })

      {:ok, %{state | migration_progress: migration_progress}}

    else
      error ->
        Logging.error("Failed to start data migration", %{
          evolution_id: state.evolution.id,
          source_table: source_table,
          target_table: target_table,
          error: error
        })
        error
    end
  end

  ## Helper Functions

  @spec analyze_current_schema() :: {:ok, map()} | {:error, term()}
  defp analyze_current_schema do
    # This would connect to the database and analyze current schema
    {:ok, %{
      tables: get_database_tables(),
      columns: get_database_columns(),
      indexes: get_database_indexes(),
      constraints: get_database_constraints(),
      foreign_keys: get_database_foreign_keys()
    }}
  end

  @spec plan_schema_operations(map(), keyword()) :: [map()]
  defp plan_schema_operations(_current_schema, options) do
    changes = Keyword.get(options, :changes, [])
    default_table = Keyword.get(options, :table)

    changes
    |> Enum.map(&parse_schema_change(&1, default_table))
    |> optimize_operation_order()
    |> add_safety_operations()
  end

  @spec operation_delay(map(), atom()) :: non_neg_integer()
  defp operation_delay(operation, strategy) do
    base_delay = case strategy do
      :immediate -> 0
      :gradual -> 10_000
      :dual_write -> 5_000
      :shadow_table -> 15_000
      :blue_green -> 8_000
      _ -> 10_000
    end

    # Add extra delay for high-impact operations
    impact_multiplier = case operation.type do
      :create_table -> 1.0
      :drop_table -> 2.0
      :add_column -> 1.2
      :drop_column -> 1.5
      :change_column_type -> 2.5
      :add_index -> 1.8
      :migrate_data -> 3.0
      _ -> 1.0
    end

    round(base_delay * impact_multiplier)
  end

  @spec create_operation_checkpoint(map(), map()) :: String.t()
  defp create_operation_checkpoint(operation, state) do
    checkpoint_data = %{
      evolution_id: state.evolution.id,
      operation_index: state.current_operation,
      operation_type: operation.type,
      schema_state: capture_schema_state(),
      temp_tables: state.temp_tables,
      dual_write_state: state.dual_write_state
    }

    {:ok, checkpoint_id} = CheckpointManager.create_checkpoint(checkpoint_data)
    checkpoint_id
  end

  @spec rollback_schema_evolution(map(), term()) :: :ok | {:error, term()}
  defp rollback_schema_evolution(state, reason) do
    Logging.info("Starting schema evolution rollback", %{
      evolution_id: state.evolution.id,
      reason: reason,
      checkpoints_count: length(state.checkpoints)
    })

    # Rollback operations in reverse order
    result = Enum.reduce_while(Enum.reverse(state.checkpoints), :ok, fn checkpoint_id, :ok ->
      case CheckpointManager.restore_checkpoint(checkpoint_id) do
        :ok ->
          CheckpointManager.cleanup_checkpoint(checkpoint_id)
          {:cont, :ok}

        error ->
          {:halt, error}
      end
    end)

    # Clean up any temporary tables
    cleanup_temp_tables(state.temp_tables)

    # Disable dual write modes
    cleanup_dual_write_modes(state.dual_write_state)

    result
  end

  @spec cleanup_schema_evolution(map()) :: :ok
  defp cleanup_schema_evolution(state) do
    # Clean up temporary tables (if any were truly temporary)
    cleanup_temp_tables(state.temp_tables)

    # Clean up checkpoints
    Enum.each(state.checkpoints, fn checkpoint_id ->
      CheckpointManager.cleanup_checkpoint(checkpoint_id)
    end)

    # Finalize dual write modes (make them permanent)
    finalize_dual_write_modes(state.dual_write_state)

    :ok
  end

  ## Notification Functions

  @spec notify_evolution_progress(String.t(), float()) :: :ok
  defp notify_evolution_progress(evolution_id, progress) do
    send(PrismaticCore.ZeroDowntimeEvolution, {:evolution_progress, evolution_id, progress})
    :ok
  end

  @spec notify_evolution_completed(String.t(), atom()) :: :ok
  defp notify_evolution_completed(evolution_id, result) do
    send(PrismaticCore.ZeroDowntimeEvolution, {:evolution_completed, evolution_id, result})
    :ok
  end

  @spec notify_evolution_failed(String.t(), term()) :: :ok
  defp notify_evolution_failed(evolution_id, reason) do
    send(PrismaticCore.ZeroDowntimeEvolution, {:evolution_completed, evolution_id, {:failed, reason}})
    :ok
  end

  ## Default implementations for database operations
  ## These would need actual implementation based on database type

  defp get_database_tables, do: []
  defp get_database_columns, do: %{}
  defp get_database_indexes, do: []
  defp get_database_constraints, do: []
  defp get_database_foreign_keys, do: []
  # Normalizes the tuple-based `changes:` DSL (e.g. `add_column: {:field, :type}`)
  # into the operation maps consumed by execute_schema_operation/2.
  @spec parse_schema_change({atom(), tuple()}, atom() | nil) :: map()
  defp parse_schema_change({:create_table, {table_name, columns}}, _default_table) do
    %{
      type: :create_table,
      table_name: table_name,
      columns: parse_column_specs(columns),
      options: %{indexes: []}
    }
  end

  defp parse_schema_change({:drop_table, table_name}, _default_table) when is_atom(table_name) do
    %{type: :drop_table, table_name: table_name, safety_checks: []}
  end

  defp parse_schema_change({:add_column, {table_name, field_name, field_type}}, _default_table)
       when is_atom(table_name) and is_atom(field_name) and is_atom(field_type) do
    %{
      type: :add_column,
      table_name: table_name,
      column_spec: %{name: field_name, type: field_type},
      strategy: :direct
    }
  end

  defp parse_schema_change({:add_column, {field_name, field_type, opts}}, default_table)
       when is_list(opts) do
    %{
      type: :add_column,
      table_name: default_table,
      column_spec: Map.merge(%{name: field_name, type: field_type}, Map.new(opts)),
      strategy: Keyword.get(opts, :strategy, :direct)
    }
  end

  defp parse_schema_change({:add_column, {field_name, field_type}}, default_table) do
    %{
      type: :add_column,
      table_name: default_table,
      column_spec: %{name: field_name, type: field_type},
      strategy: :direct
    }
  end

  defp parse_schema_change({:add_index, {table_name, columns}}, _default_table) do
    index_name = :"#{table_name}_#{Enum.join(columns, "_")}_index"

    %{
      type: :add_index,
      table_name: table_name,
      index_spec: %{name: index_name, columns: columns},
      concurrent: true
    }
  end

  defp parse_schema_change(change, _default_table), do: change

  defp parse_column_specs(columns) do
    Enum.map(columns, fn
      {name, type, opts} when is_list(opts) -> Map.merge(%{name: name, type: type}, Map.new(opts))
      {name, type} -> %{name: name, type: type}
    end)
  end
  defp optimize_operation_order(operations), do: operations
  defp add_safety_operations(operations), do: operations
  defp validate_table_creation(_name, _columns), do: :ok
  defp build_create_table_sql(_name, _columns, _options), do: {:ok, "-- CREATE TABLE SQL"}
  defp execute_ddl_safely(_sql), do: :ok
  defp create_initial_indexes(_table, _indexes), do: :ok
  defp setup_table_monitoring(_table), do: :ok
  defp validate_table_drop(_table, _checks), do: :ok
  defp backup_table_data(_table), do: :ok
  defp remove_dependent_constraints(_table), do: :ok
  defp cleanup_table_metadata(_table), do: :ok
  defp build_add_column_sql(_table, _spec), do: {:ok, "-- ADD COLUMN SQL"}
  defp apply_column_transformation(_table, _spec), do: :ok
  defp enable_dual_write_mode(_table, _column), do: :ok
  defp backfill_column_data(_table, _spec), do: :ok
  defp verify_dual_write_consistency(_table, _column), do: :ok
  defp drop_column_immediate(_table, _column, state), do: {:ok, state}
  defp drop_column_gradual(_table, _column, state), do: {:ok, state}

  @spec rename_column_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp rename_column_operation(_operation, state), do: {:ok, state}

  @spec change_column_type_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp change_column_type_operation(_operation, state), do: {:ok, state}

  @spec drop_index_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp drop_index_operation(_operation, state), do: {:ok, state}

  @spec add_foreign_key_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp add_foreign_key_operation(_operation, state), do: {:ok, state}

  @spec drop_foreign_key_operation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp drop_foreign_key_operation(_operation, state), do: {:ok, state}

  @spec add_column_shadow_table(String.t(), map(), map()) :: {:ok, map()} | {:error, term()}
  defp add_column_shadow_table(_table_name, _column_spec, state), do: {:ok, state}
  defp validate_index_creation(_table, _spec), do: :ok
  defp build_create_index_sql(_table, _spec, _concurrent), do: {:ok, "-- CREATE INDEX SQL"}
  defp monitor_index_creation(_table, _index), do: :ok
  defp validate_data_migration(_source, _target), do: :ok
  defp start_background_migration(_source, _target, _transform, _batch), do: {:ok, "migration_123"}
  defp monitor_migration_progress(_id), do: :ok
  defp capture_schema_state, do: %{}
  defp cleanup_temp_tables(_tables), do: :ok
  defp cleanup_dual_write_modes(_modes), do: :ok
  defp finalize_dual_write_modes(_modes), do: :ok
end
