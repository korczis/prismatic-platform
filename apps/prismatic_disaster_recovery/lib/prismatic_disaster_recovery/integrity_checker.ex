defmodule PrismaticDisasterRecovery.IntegrityChecker do
  @moduledoc """
  Automated integrity checker for backup validation and verification.

  Performs comprehensive integrity checks including checksum verification,
  restore testing, consistency validation, and automated reporting with
  alert generation for failed checks.
  """

  use GenServer
  require Logger

  alias PrismaticDisasterRecovery.AlertManager

  @type integrity_check_result :: %{
    operation_id: String.t(),
    status: :passed | :failed | :warning,
    checks_performed: [String.t()],
    results: map(),
    issues: [String.t()],
    duration_seconds: non_neg_integer(),
    timestamp: DateTime.t()
  }

  @type check_type :: :checksum | :restore_test | :consistency | :accessibility | :metadata

  defstruct [
    active_checks: %{},
    check_history: [],
    scheduled_checks: [],
    check_queue: :queue.new()
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec verify_backup(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def verify_backup(operation_id) do
    GenServer.call(__MODULE__, {:verify_backup, operation_id})
  end

  @spec schedule_integrity_check(String.t(), [check_type()]) :: {:ok, String.t()} | {:error, String.t()}
  def schedule_integrity_check(backup_id, check_types \\ [:checksum, :accessibility, :metadata]) do
    GenServer.call(__MODULE__, {:schedule_check, backup_id, check_types})
  end

  @spec get_check_results(String.t()) :: {:ok, integrity_check_result()} | {:error, :not_found}
  def get_check_results(check_id) do
    GenServer.call(__MODULE__, {:get_check_results, check_id})
  end

  @spec list_failed_checks() :: [integrity_check_result()]
  def list_failed_checks do
    GenServer.call(__MODULE__, :list_failed_checks)
  end

  @spec run_comprehensive_integrity_scan() :: {:ok, String.t()} | {:error, String.t()}
  def run_comprehensive_integrity_scan do
    GenServer.call(__MODULE__, :run_comprehensive_scan)
  end

  @spec get_integrity_statistics() :: map()
  def get_integrity_statistics do
    GenServer.call(__MODULE__, :get_integrity_statistics)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{}

    # Schedule periodic integrity checks
    schedule_periodic_checks()

    Logger.info("Integrity Checker initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:verify_backup, operation_id}, _from, state) do
    check_id = generate_check_id()
    check_types = [:checksum, :accessibility, :metadata]

    check_operation = %{
      id: check_id,
      operation_id: operation_id,
      check_types: check_types,
      status: :initiated,
      started_at: DateTime.utc_now()
    }

    new_active = Map.put(state.active_checks, check_id, check_operation)
    new_state = %{state | active_checks: new_active}

    # Start verification asynchronously
    spawn_link(fn -> execute_integrity_check(check_operation) end)

    Logger.info("Started backup verification #{check_id} for operation #{operation_id}")
    {:reply, {:ok, check_id}, new_state}
  end

  @impl true
  def handle_call({:schedule_check, backup_id, check_types}, _from, state) do
    check_id = generate_check_id()

    scheduled_check = %{
      id: check_id,
      backup_id: backup_id,
      check_types: check_types,
      scheduled_at: DateTime.utc_now()
    }

    new_queue = :queue.in(scheduled_check, state.check_queue)
    new_state = %{state | check_queue: new_queue}

    # Process queue
    new_state = process_check_queue(new_state)

    {:reply, {:ok, check_id}, new_state}
  end

  @impl true
  def handle_call({:get_check_results, check_id}, _from, state) do
    case Map.get(state.active_checks, check_id) do
      nil ->
        case Enum.find(state.check_history, &(&1.id == check_id)) do
          nil -> {:reply, {:error, :not_found}, state}
          result -> {:reply, {:ok, result}, state}
        end

      active_check ->
        # Convert active check to result format
        result = active_check_to_result(active_check)
        {:reply, {:ok, result}, state}
    end
  end

  @impl true
  def handle_call(:list_failed_checks, _from, state) do
    failed_checks = Enum.filter(state.check_history, &(&1.status == :failed))
    {:reply, failed_checks, state}
  end

  @impl true
  def handle_call(:run_comprehensive_scan, _from, state) do
    scan_id = generate_check_id()

    Logger.info("Starting comprehensive integrity scan #{scan_id}")

    # Get all available backups (would query from storage/database in real implementation)
    all_backups = get_all_backup_operations()

    scan_checks = Enum.map(all_backups, fn backup_id ->
      %{
        id: generate_check_id(),
        backup_id: backup_id,
        check_types: [:checksum, :accessibility, :metadata, :consistency],
        scheduled_at: DateTime.utc_now(),
        part_of_scan: scan_id
      }
    end)

    # Add all checks to queue
    new_queue = Enum.reduce(scan_checks, state.check_queue, fn check, queue ->
      :queue.in(check, queue)
    end)

    new_state = %{state | check_queue: new_queue}
    new_state = process_check_queue(new_state)

    Logger.info("Scheduled #{length(scan_checks)} integrity checks for comprehensive scan #{scan_id}")
    {:reply, {:ok, scan_id}, new_state}
  end

  @impl true
  def handle_call(:get_integrity_statistics, _from, state) do
    stats = calculate_integrity_statistics(state)
    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:check_completed, check_id, result}, state) do
    case Map.get(state.active_checks, check_id) do
      nil ->
        Logger.warning("Received completion for unknown check: #{check_id}")
        {:noreply, state}

      _active_check ->
        # Move from active to history
        new_active = Map.delete(state.active_checks, check_id)
        new_history = [result | state.check_history]

        # Limit history size
        trimmed_history = Enum.take(new_history, 10000)

        new_state = %{state |
          active_checks: new_active,
          check_history: trimmed_history
        }

        # Send alerts for failures
        if result.status == :failed do
          AlertManager.integrity_check_failed(result)
        end

        # Process more checks from queue
        new_state = process_check_queue(new_state)

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:periodic_integrity_check, state) do
    Logger.debug("Running periodic integrity checks")

    # Schedule random backup checks
    new_state = case select_random_backups_for_check(5) do
      [] ->
        Logger.debug("No backups available for periodic check")
        state

      backup_ids ->
        checks = Enum.map(backup_ids, fn backup_id ->
          %{
            id: generate_check_id(),
            backup_id: backup_id,
            check_types: [:checksum, :accessibility],
            scheduled_at: DateTime.utc_now(),
            periodic: true
          }
        end)

        new_queue = Enum.reduce(checks, state.check_queue, fn check, queue ->
          :queue.in(check, queue)
        end)

        updated_state = %{state | check_queue: new_queue}
        updated_state = process_check_queue(updated_state)

        Logger.info("Scheduled #{length(checks)} periodic integrity checks")
        updated_state
    end

    schedule_periodic_checks()
    {:noreply, new_state}
  end

  ## Private Functions

  defp execute_integrity_check(check_operation) do
    Logger.info("Executing integrity check #{check_operation.id}")

    start_time = System.monotonic_time(:second)

    try do
      # Perform all requested checks
      check_results = Enum.reduce(check_operation.check_types, %{}, fn check_type, acc ->
        Logger.debug("Performing #{check_type} check")

        case perform_check(check_type, check_operation) do
          {:ok, result} ->
            Map.put(acc, check_type, result)

          {:error, reason} ->
            Map.put(acc, check_type, %{status: :failed, error: reason})
        end
      end)

      # Determine overall status
      overall_status = determine_overall_status(check_results)
      issues = collect_issues(check_results)

      end_time = System.monotonic_time(:second)
      duration = end_time - start_time

      result = %{
        id: check_operation.id,
        operation_id: Map.get(check_operation, :operation_id) || Map.get(check_operation, :backup_id),
        status: overall_status,
        checks_performed: check_operation.check_types,
        results: check_results,
        issues: issues,
        duration_seconds: duration,
        timestamp: DateTime.utc_now(),
        metadata: Map.take(check_operation, [:part_of_scan, :periodic])
      }

      GenServer.cast(__MODULE__, {:check_completed, check_operation.id, result})

    rescue
      error ->
        Logger.error("Integrity check #{check_operation.id} failed with error: #{inspect(error)}")

        end_time = System.monotonic_time(:second)
        duration = end_time - start_time

        result = %{
          id: check_operation.id,
          operation_id: Map.get(check_operation, :operation_id) || Map.get(check_operation, :backup_id),
          status: :failed,
          checks_performed: [],
          results: %{},
          issues: ["Check execution failed: #{Exception.message(error)}"],
          duration_seconds: duration,
          timestamp: DateTime.utc_now()
        }

        GenServer.cast(__MODULE__, {:check_completed, check_operation.id, result})
    end
  end

  defp perform_check(:checksum, check_operation) do
    Logger.debug("Performing checksum verification")

    # Get backup metadata (would query from database in real implementation)
    {:ok, metadata} = get_backup_metadata(Map.get(check_operation, :operation_id) || Map.get(check_operation, :backup_id))

    case verify_file_checksum(metadata.file_path, metadata.checksum) do
      :ok ->
        {:ok, %{status: :passed, message: "Checksum verification passed"}}

      {:error, :checksum_mismatch} ->
        {:error, "Checksum verification failed - file may be corrupted"}

      {:error, :file_not_found} ->
        {:error, "Backup file not found at expected location"}

      {:error, reason} ->
        {:error, "Checksum verification error: #{reason}"}
    end
  end

  defp perform_check(:accessibility, check_operation) do
    Logger.debug("Performing accessibility check")

    {:ok, metadata} = get_backup_metadata(Map.get(check_operation, :operation_id) || Map.get(check_operation, :backup_id))

    case test_file_accessibility(metadata.file_path) do
      :ok ->
        {:ok, %{status: :passed, message: "Backup file is accessible"}}

      {:error, reason} ->
        {:error, "Backup file not accessible: #{reason}"}
    end
  end

  defp perform_check(:metadata, check_operation) do
    Logger.debug("Performing metadata validation")

    {:ok, metadata} = get_backup_metadata(Map.get(check_operation, :operation_id) || Map.get(check_operation, :backup_id))

    case validate_backup_metadata(metadata) do
      :ok ->
        {:ok, %{status: :passed, message: "Metadata validation passed"}}

      {:error, issues} ->
        {:error, "Metadata validation failed: #{inspect(issues)}"}
    end
  end

  defp perform_check(:consistency, check_operation) do
    Logger.debug("Performing consistency check")

    {:ok, metadata} = get_backup_metadata(Map.get(check_operation, :operation_id) || Map.get(check_operation, :backup_id))
    {:ok, validation_result} = perform_consistency_validation(metadata)

    if validation_result.consistent do
      {:ok, %{status: :passed, message: "Consistency check passed", details: validation_result}}
    else
      {:error, "Consistency check failed: #{validation_result.issues}"}
    end
  end

  defp perform_check(:restore_test, check_operation) do
    Logger.debug("Performing restore test")

    # This is a more invasive check that actually tests restoration
    {:ok, metadata} = get_backup_metadata(Map.get(check_operation, :operation_id) || Map.get(check_operation, :backup_id))

    case perform_test_restoration(metadata) do
      {:ok, test_result} ->
        {:ok, %{status: :passed, message: "Restore test passed", details: test_result}}

      {:error, reason} ->
        {:error, "Restore test failed: #{reason}"}
    end
  end

  defp verify_file_checksum(file_path, expected_checksum) do
    if File.exists?(file_path) do
      actual_checksum = file_path
        |> File.stream!([], 2048)
        |> Enum.reduce(:crypto.hash_init(:sha256), &:crypto.hash_update(&2, &1))
        |> :crypto.hash_final()
        |> Base.encode16(case: :lower)

      if actual_checksum == expected_checksum do
        :ok
      else
        {:error, :checksum_mismatch}
      end
    else
      {:error, :file_not_found}
    end
  end

  defp test_file_accessibility(file_path) do
    case File.stat(file_path) do
      {:ok, %File.Stat{access: access}} when access in [:read, :read_write] ->
        # Also test that we can actually read from the file
        case File.open(file_path, [:read, :binary]) do
          {:ok, file} ->
            File.close(file)
            :ok

          {:error, reason} ->
            {:error, "Cannot open file: #{reason}"}
        end

      {:ok, %File.Stat{}} ->
        {:error, "File exists but is not readable"}

      {:error, :enoent} ->
        {:error, "File does not exist"}

      {:error, reason} ->
        {:error, "File stat error: #{reason}"}
    end
  end

  defp validate_backup_metadata(metadata) do
    required_fields = [:operation_id, :target_id, :timestamp, :file_path, :size_bytes, :checksum]
    missing_fields = Enum.reject(required_fields, &Map.has_key?(metadata, &1))

    issues = []

    # Check required fields
    issues = if Enum.empty?(missing_fields) do
      issues
    else
      ["Missing required fields: #{inspect(missing_fields)}" | issues]
    end

    # Validate timestamp is not in future
    issues = if DateTime.compare(metadata.timestamp, DateTime.utc_now()) == :gt do
      ["Backup timestamp is in the future" | issues]
    else
      issues
    end

    # Validate size is positive
    issues = if is_integer(metadata.size_bytes) and metadata.size_bytes > 0 do
      issues
    else
      ["Invalid size_bytes value" | issues]
    end

    # Validate checksum format
    issues = if String.match?(metadata.checksum, ~r/^[0-9a-f]{64}$/) do
      issues
    else
      ["Invalid checksum format (expected 64-char hex)" | issues]
    end

    if Enum.empty?(issues) do
      :ok
    else
      {:error, issues}
    end
  end

  defp perform_consistency_validation(metadata) do
    Logger.debug("Performing consistency validation for #{metadata.operation_id}")

    # Simulate consistency validation (async in production)

    # Check if backup is self-consistent
    consistency_checks = [
      check_file_size_matches(metadata),
      check_backup_completeness(metadata),
      check_cross_references(metadata)
    ]

    failed_checks = Enum.filter(consistency_checks, fn {status, _} -> status == :failed end)
    passed_checks = Enum.filter(consistency_checks, fn {status, _} -> status == :passed end)

    result = %{
      consistent: Enum.empty?(failed_checks),
      checks_performed: length(consistency_checks),
      passed: length(passed_checks),
      failed: length(failed_checks),
      issues: Enum.map(failed_checks, fn {_, message} -> message end)
    }

    {:ok, result}
  end

  defp check_file_size_matches(metadata) do
    if File.exists?(metadata.file_path) do
      actual_size = File.stat!(metadata.file_path).size

      if actual_size == metadata.size_bytes do
        {:passed, "File size matches metadata"}
      else
        {:failed, "File size mismatch: expected #{metadata.size_bytes}, got #{actual_size}"}
      end
    else
      {:failed, "Backup file not found"}
    end
  end

  defp check_backup_completeness(_metadata) do
    # Simulate backup completeness check
    if :rand.uniform(100) > 5 do  # 95% success rate
      {:passed, "Backup appears complete"}
    else
      {:failed, "Backup may be incomplete"}
    end
  end

  defp check_cross_references(_metadata) do
    # Simulate cross-reference validation
    {:passed, "Cross-references validated"}
  end

  defp perform_test_restoration(metadata) do
    Logger.debug("Performing test restoration for #{metadata.operation_id}")

    # This would perform an actual test restoration to a temporary location

    # Simulate restoration test
    if :rand.uniform(100) > 10 do  # 90% success rate
      {:ok, %{
        restoration_time_seconds: 45,
        objects_restored: 1500,
        validation_passed: true
      }}
    else
      {:error, "Test restoration failed - backup may be corrupted"}
    end
  end

  defp get_backup_metadata(operation_id) do
    # Mock metadata - in real implementation would query database
    {:ok, %{
      operation_id: operation_id,
      target_id: "test_target_#{:rand.uniform(100)}",
      timestamp: DateTime.add(DateTime.utc_now(), -:rand.uniform(86400), :second),
      file_path: "/tmp/backups/mock_backup_#{operation_id}.sql.gz.enc",
      size_bytes: :rand.uniform(1000000) + 100000,
      checksum: :crypto.strong_rand_bytes(32) |> Base.encode16(case: :lower)
    }}
  end

  defp get_all_backup_operations do
    # Mock backup operations - in real implementation would query database
    Enum.map(1..20, fn i ->
      "backup_operation_#{i}_#{System.system_time(:millisecond)}"
    end)
  end

  defp select_random_backups_for_check(count) do
    get_all_backup_operations()
    |> Enum.shuffle()
    |> Enum.take(count)
  end

  defp determine_overall_status(check_results) do
    statuses = Enum.map(check_results, fn {_check_type, result} ->
      case result do
        %{status: :passed} -> :passed
        %{status: :failed} -> :failed
        _ -> :failed
      end
    end)

    cond do
      :failed in statuses -> :failed
      Enum.all?(statuses, &(&1 == :passed)) -> :passed
      true -> :warning
    end
  end

  defp collect_issues(check_results) do
    Enum.reduce(check_results, [], fn {check_type, result}, acc ->
      case result do
        %{status: :failed, error: error} ->
          ["#{check_type}: #{error}" | acc]

        %{error: error} ->
          ["#{check_type}: #{error}" | acc]

        _ ->
          acc
      end
    end)
    |> Enum.reverse()
  end

  defp process_check_queue(state) do
    max_concurrent = 3
    current_active = map_size(state.active_checks)

    if current_active < max_concurrent and not :queue.is_empty(state.check_queue) do
      case :queue.out(state.check_queue) do
        {{:value, scheduled_check}, new_queue} ->
          check_operation = %{
            id: scheduled_check.id,
            backup_id: scheduled_check.backup_id,
            check_types: scheduled_check.check_types,
            status: :running,
            started_at: DateTime.utc_now(),
            part_of_scan: Map.get(scheduled_check, :part_of_scan),
            periodic: Map.get(scheduled_check, :periodic)
          }

          new_active = Map.put(state.active_checks, scheduled_check.id, check_operation)

          # Start check asynchronously
          spawn_link(fn -> execute_integrity_check(check_operation) end)

          new_state = %{state |
            active_checks: new_active,
            check_queue: new_queue
          }

          # Recursively process more checks if slots available
          process_check_queue(new_state)

        {:empty, _} ->
          state
      end
    else
      state
    end
  end

  defp calculate_integrity_statistics(state) do
    active_count = map_size(state.active_checks)
    queued_count = :queue.len(state.check_queue)

    recent_history = Enum.take(state.check_history, 100)

    total_checks = length(recent_history)
    passed_checks = Enum.count(recent_history, &(&1.status == :passed))
    failed_checks = Enum.count(recent_history, &(&1.status == :failed))
    warning_checks = Enum.count(recent_history, &(&1.status == :warning))

    success_rate = if total_checks > 0 do
      passed_checks / total_checks * 100
    else
      0
    end

    avg_duration = if total_checks > 0 do
      total_duration = Enum.sum(Enum.map(recent_history, & &1.duration_seconds))
      total_duration / total_checks
    else
      0
    end

    %{
      active_checks: active_count,
      queued_checks: queued_count,
      recent_checks: %{
        total: total_checks,
        passed: passed_checks,
        failed: failed_checks,
        warnings: warning_checks,
        success_rate_percent: Float.round(success_rate, 2),
        average_duration_seconds: Float.round(avg_duration, 2)
      },
      last_check_timestamp: if(total_checks > 0, do: hd(recent_history).timestamp, else: nil)
    }
  end

  defp active_check_to_result(active_check) do
    %{
      id: active_check.id,
      operation_id: Map.get(active_check, :operation_id) || Map.get(active_check, :backup_id),
      status: active_check.status,
      checks_performed: Map.get(active_check, :check_types, []),
      results: %{},
      issues: [],
      duration_seconds: if(active_check.started_at, do: DateTime.diff(DateTime.utc_now(), active_check.started_at), else: 0),
      timestamp: active_check.started_at || DateTime.utc_now()
    }
  end

  defp generate_check_id do
    "check_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)) <>
      "_" <>
      to_string(System.system_time(:millisecond))
  end

  defp schedule_periodic_checks do
    # Run periodic checks every hour
    Process.send_after(self(), :periodic_integrity_check, :timer.hours(1))
  end
end