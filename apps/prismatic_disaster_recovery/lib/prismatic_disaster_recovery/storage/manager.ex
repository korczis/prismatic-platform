defmodule PrismaticDisasterRecovery.Storage.Manager do
  @moduledoc """
  Storage Manager for backup storage across multiple backends and regions.

  Manages storage backends (S3, GCS, Azure Blob, local), handles storage policies,
  monitors storage health, and coordinates storage operations across regions.
  """

  use GenServer
  require Logger

  alias PrismaticDisasterRecovery.Config

  @type storage_backend :: :s3 | :gcs | :azure_blob | :local
  @type storage_operation :: :upload | :download | :delete | :list | :stat

  @type backend_status :: %{
    backend: storage_backend(),
    region: String.t(),
    healthy: boolean(),
    last_check: DateTime.t(),
    latency_ms: non_neg_integer() | nil,
    available_space_gb: float() | nil,
    error_rate: float(),
    last_error: String.t() | nil
  }

  defstruct [
    backends: %{},
    storage_policies: %{},
    health_status: %{},
    operation_metrics: %{},
    active_operations: %{}
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec upload_backup(String.t(), String.t(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def upload_backup(local_path, backup_id, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:upload_backup, local_path, backup_id, metadata})
  end

  @spec download_backup(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def download_backup(backup_id, local_path) do
    GenServer.call(__MODULE__, {:download_backup, backup_id, local_path})
  end

  @spec delete_backup(String.t()) :: :ok | {:error, String.t()}
  def delete_backup(backup_id) do
    GenServer.call(__MODULE__, {:delete_backup, backup_id})
  end

  @spec list_backups(map()) :: {:ok, [map()]} | {:error, String.t()}
  def list_backups(filters \\ %{}) do
    GenServer.call(__MODULE__, {:list_backups, filters})
  end

  @spec get_backend_status() :: [backend_status()]
  def get_backend_status do
    GenServer.call(__MODULE__, :get_backend_status)
  end

  @spec get_storage_statistics() :: map()
  def get_storage_statistics do
    GenServer.call(__MODULE__, :get_storage_statistics)
  end

  @spec optimize_storage() :: {:ok, map()} | {:error, String.t()}
  def optimize_storage do
    GenServer.call(__MODULE__, :optimize_storage)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{}

    # Initialize storage backends
    case initialize_backends() do
      {:ok, backends} ->
        new_state = %{state | backends: backends}

        # Load storage policies
        storage_policies = load_storage_policies()
        new_state = %{new_state | storage_policies: storage_policies}

        # Start health monitoring
        schedule_health_check()

        Logger.info("Storage Manager initialized with #{map_size(backends)} backends")
        {:ok, new_state}

      {:error, reason} ->
        Logger.error("Failed to initialize storage backends: #{reason}")
        {:stop, {:init_error, reason}}
    end
  end

  @impl true
  def handle_call({:upload_backup, local_path, backup_id, metadata}, _from, state) do
    case select_upload_backends(backup_id, metadata, state) do
      [] ->
        {:reply, {:error, "No suitable storage backend available"}, state}

      backends ->
        operation_id = generate_operation_id()

        # Start upload to selected backends
        upload_results = execute_multi_backend_upload(
          operation_id,
          local_path,
          backup_id,
          backends,
          metadata
        )

        case upload_results do
          {:ok, uploaded_paths} ->
            # Update operation metrics
            new_state = record_operation_success(state, :upload, operation_id)

            Logger.info("Successfully uploaded backup #{backup_id} to #{length(uploaded_paths)} backend(s)")
            {:reply, {:ok, "Uploaded to #{length(uploaded_paths)} backends"}, new_state}

          {:error, reason} ->
            new_state = record_operation_failure(state, :upload, operation_id, reason)
            {:reply, {:error, reason}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:download_backup, backup_id, local_path}, _from, state) do
    case find_backup_locations(backup_id, state) do
      [] ->
        {:reply, {:error, "Backup not found in any storage backend"}, state}

      locations ->
        operation_id = generate_operation_id()

        # Try to download from the best available backend
        case execute_download_with_fallback(operation_id, backup_id, local_path, locations) do
          {:ok, downloaded_path} ->
            new_state = record_operation_success(state, :download, operation_id)
            Logger.info("Successfully downloaded backup #{backup_id} to #{downloaded_path}")
            {:reply, {:ok, downloaded_path}, new_state}

          {:error, reason} ->
            new_state = record_operation_failure(state, :download, operation_id, reason)
            {:reply, {:error, reason}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:delete_backup, backup_id}, _from, state) do
    case find_backup_locations(backup_id, state) do
      [] ->
        {:reply, {:error, "Backup not found in any storage backend"}, state}

      locations ->
        operation_id = generate_operation_id()

        # Delete from all locations
        delete_results = execute_multi_backend_delete(operation_id, backup_id, locations)

        case delete_results do
          {:ok, deleted_count} ->
            new_state = record_operation_success(state, :delete, operation_id)
            Logger.info("Successfully deleted backup #{backup_id} from #{deleted_count} backend(s)")
            {:reply, :ok, new_state}

          {:error, reason} ->
            new_state = record_operation_failure(state, :delete, operation_id, reason)
            {:reply, {:error, reason}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:list_backups, filters}, _from, state) do
    operation_id = generate_operation_id()

    case aggregate_backup_listings(operation_id, filters, state) do
      {:ok, backups} ->
        new_state = record_operation_success(state, :list, operation_id)
        {:reply, {:ok, backups}, new_state}

      {:error, reason} ->
        new_state = record_operation_failure(state, :list, operation_id, reason)
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:get_backend_status, _from, state) do
    status_list = Map.values(state.health_status)
    {:reply, status_list, state}
  end

  @impl true
  def handle_call(:get_storage_statistics, _from, state) do
    stats = calculate_storage_statistics(state)
    {:reply, stats, state}
  end

  @impl true
  def handle_call(:optimize_storage, _from, state) do
    Logger.info("Starting storage optimization")

    optimization_results = %{
      duplicates_removed: 0,
      space_freed_gb: 0.0,
      obsolete_backups_cleaned: 0,
      optimization_duration_seconds: 0
    }

    # In a real implementation, would:
    # 1. Identify duplicate backups across backends
    # 2. Remove obsolete backups beyond retention period
    # 3. Optimize storage layout
    # 4. Compress older backups
    # 5. Clean up orphaned files

    {:reply, {:ok, optimization_results}, state}
  end

  @impl true
  def handle_cast({:operation_completed, operation_id, result}, state) do
    new_active = Map.delete(state.active_operations, operation_id)
    new_state = %{state | active_operations: new_active}

    Logger.debug("Storage operation #{operation_id} completed: #{inspect(result)}")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_health_status = perform_health_checks(state.backends)
    new_state = %{state | health_status: new_health_status}

    # Log health issues
    unhealthy_backends = Enum.filter(new_health_status, fn {_backend, status} ->
      not status.healthy
    end)

    if not Enum.empty?(unhealthy_backends) do
      Logger.warning("Unhealthy storage backends: #{inspect(Enum.map(unhealthy_backends, fn {backend, _} -> backend end))}")
    end

    schedule_health_check()
    {:noreply, new_state}
  end

  ## Private Functions

  defp initialize_backends do
    regions = Config.get_regions()

    backends = Enum.reduce(regions, %{}, fn region, acc ->
      backend_key = {region.storage_backend, region.name}

      backend_config = %{
        type: region.storage_backend,
        region: region.name,
        credentials: region.credentials,
        endpoints: region.endpoints
      }

      Map.put(acc, backend_key, backend_config)
    end)

    if map_size(backends) > 0 do
      {:ok, backends}
    else
      {:error, "No storage backends configured"}
    end
  end

  defp load_storage_policies do
    # Default storage policies - in real implementation would load from configuration
    %{
      replication_policy: %{
        critical: %{min_copies: 3, cross_region: true},
        high: %{min_copies: 2, cross_region: true},
        medium: %{min_copies: 2, cross_region: false},
        low: %{min_copies: 1, cross_region: false}
      },
      retention_policy: %{
        critical: %{days: 2555, archive_after_days: 365},  # 7 years
        high: %{days: 1095, archive_after_days: 365},      # 3 years
        medium: %{days: 365, archive_after_days: 180},     # 1 year
        low: %{days: 90, archive_after_days: 30}           # 90 days
      },
      compression_policy: %{
        enabled_for_priorities: [:medium, :low],
        algorithm: :gzip,
        compression_level: 6
      },
      encryption_policy: %{
        enabled_for_priorities: [:critical, :high],
        algorithm: :aes256,
        key_rotation_days: 90
      }
    }
  end

  defp select_upload_backends(backup_id, metadata, state) do
    priority = metadata[:priority] || :medium
    replication_policy = get_in(state.storage_policies, [:replication_policy, priority])

    if replication_policy do
      available_backends = get_healthy_backends(state)

      selected = if replication_policy.cross_region do
        select_cross_region_backends(available_backends, replication_policy.min_copies)
      else
        select_same_region_backends(available_backends, replication_policy.min_copies)
      end

      Logger.debug("Selected #{length(selected)} backends for backup #{backup_id} (priority: #{priority})")
      selected
    else
      # Fallback to primary backend
      [get_primary_backend(state)]
    end
  end

  defp get_healthy_backends(state) do
    Enum.filter(state.backends, fn {backend_key, _config} ->
      case Map.get(state.health_status, backend_key) do
        %{healthy: true} -> true
        _ -> false
      end
    end)
  end

  defp select_cross_region_backends(available_backends, min_copies) do
    # Group backends by region
    by_region = Enum.group_by(available_backends, fn {{_type, region}, _config} -> region end)

    # Select one backend from each region, up to min_copies
    by_region
    |> Enum.take(min_copies)
    |> Enum.map(fn {_region, backends} -> hd(backends) end)
  end

  defp select_same_region_backends(available_backends, min_copies) do
    # Prefer primary region, then select additional backends
    primary_region = Config.get_primary_region()

    if primary_region do
      same_region_backends = Enum.filter(available_backends, fn {{_type, region}, _config} ->
        region == primary_region.name
      end)

      Enum.take(same_region_backends, min_copies)
    else
      Enum.take(available_backends, min_copies)
    end
  end

  defp get_primary_backend(state) do
    primary_region = Config.get_primary_region()

    if primary_region do
      backend_key = {primary_region.storage_backend, primary_region.name}
      {backend_key, state.backends[backend_key]}
    else
      # Fallback to first available backend
      hd(Map.to_list(state.backends))
    end
  end

  defp execute_multi_backend_upload(operation_id, local_path, backup_id, backends, metadata) do
    upload_tasks = Enum.map(backends, fn {backend_key, backend_config} ->
      Task.async(fn ->
        upload_to_backend(operation_id, local_path, backup_id, backend_key, backend_config, metadata)
      end)
    end)

    # Wait for all uploads to complete
    results = Task.await_many(upload_tasks, :timer.minutes(30))

    # Check results
    successful_uploads = Enum.filter(results, fn result ->
      match?({:ok, _}, result)
    end)

    failed_uploads = Enum.filter(results, fn result ->
      match?({:error, _}, result)
    end)

    if length(successful_uploads) > 0 do
      uploaded_paths = Enum.map(successful_uploads, fn {:ok, path} -> path end)

      if length(failed_uploads) > 0 do
        Logger.warning("Some uploads failed: #{inspect(failed_uploads)}")
      end

      {:ok, uploaded_paths}
    else
      {:error, "All uploads failed: #{inspect(failed_uploads)}"}
    end
  end

  defp upload_to_backend(_operation_id, local_path, backup_id, backend_key, backend_config, metadata) do
    {backend_type, region} = backend_key

    Logger.debug("Uploading #{backup_id} to #{backend_type} in #{region}")

    try do
      remote_path = generate_remote_path(backup_id, backend_config, metadata)

      case backend_type do
        :s3 ->
          upload_to_s3(local_path, remote_path, backend_config)

        :gcs ->
          upload_to_gcs(local_path, remote_path, backend_config)

        :azure_blob ->
          upload_to_azure(local_path, remote_path, backend_config)

        :local ->
          upload_to_local(local_path, remote_path, backend_config)
      end

    rescue
      error ->
        Logger.error("Upload to #{backend_key} failed: #{inspect(error)}")
        {:error, Exception.message(error)}
    end
  end

  defp upload_to_s3(local_path, remote_path, backend_config) do
    Logger.debug("Uploading to S3: #{remote_path}")

    # In real implementation, would use ExAws.S3
    # For now, simulate upload
    :timer.sleep(2000)

    if File.exists?(local_path) do
      {:ok, "s3://#{backend_config.endpoints.bucket}/#{remote_path}"}
    else
      {:error, "Local file not found"}
    end
  end

  defp upload_to_gcs(local_path, remote_path, backend_config) do
    Logger.debug("Uploading to GCS: #{remote_path}")

    # Simulate GCS upload
    :timer.sleep(1800)

    if File.exists?(local_path) do
      {:ok, "gs://#{backend_config.endpoints.bucket}/#{remote_path}"}
    else
      {:error, "Local file not found"}
    end
  end

  defp upload_to_azure(local_path, remote_path, backend_config) do
    Logger.debug("Uploading to Azure Blob: #{remote_path}")

    # Simulate Azure upload
    :timer.sleep(2200)

    if File.exists?(local_path) do
      {:ok, "https://#{backend_config.endpoints.account}.blob.core.windows.net/#{backend_config.endpoints.container}/#{remote_path}"}
    else
      {:error, "Local file not found"}
    end
  end

  defp upload_to_local(local_path, remote_path, backend_config) do
    Logger.debug("Copying to local storage: #{remote_path}")

    local_storage_dir = backend_config.endpoints.directory
    full_remote_path = Path.join(local_storage_dir, remote_path)

    # Ensure directory exists
    File.mkdir_p!(Path.dirname(full_remote_path))

    case File.cp(local_path, full_remote_path) do
      :ok ->
        {:ok, full_remote_path}

      {:error, reason} ->
        {:error, "Local copy failed: #{reason}"}
    end
  end

  defp find_backup_locations(_backup_id, state) do
    # In real implementation, would query backup metadata database
    # For now, simulate finding backup in available backends

    healthy_backends = get_healthy_backends(state)

    # Simulate that backup exists in some backends
    Enum.take(healthy_backends, :rand.uniform(length(healthy_backends)))
  end

  defp execute_download_with_fallback(operation_id, backup_id, local_path, locations) do
    # Try each location until one succeeds
    Enum.reduce_while(locations, {:error, "No backends tried"}, fn location, _acc ->
      case download_from_backend(operation_id, backup_id, local_path, location) do
        {:ok, path} ->
          {:halt, {:ok, path}}

        {:error, reason} ->
          Logger.warning("Download from #{inspect(location)} failed: #{reason}")
          {:cont, {:error, "All download attempts failed"}}
      end
    end)
  end

  defp download_from_backend(_operation_id, backup_id, local_path, {backend_key, backend_config}) do
    {backend_type, region} = backend_key

    Logger.debug("Downloading #{backup_id} from #{backend_type} in #{region}")

    case backend_type do
      :s3 ->
        download_from_s3(backup_id, local_path, backend_config)

      :gcs ->
        download_from_gcs(backup_id, local_path, backend_config)

      :azure_blob ->
        download_from_azure(backup_id, local_path, backend_config)

      :local ->
        download_from_local(backup_id, local_path, backend_config)
    end
  end

  defp download_from_s3(backup_id, local_path, _backend_config) do
    Logger.debug("Downloading from S3 to: #{local_path}")

    # Simulate S3 download
    :timer.sleep(1500)

    # Create mock file
    File.write!(local_path, "Mock backup content for #{backup_id}")
    {:ok, local_path}
  end

  defp download_from_gcs(backup_id, local_path, _backend_config) do
    Logger.debug("Downloading from GCS to: #{local_path}")

    # Simulate GCS download
    :timer.sleep(1300)

    File.write!(local_path, "Mock backup content for #{backup_id}")
    {:ok, local_path}
  end

  defp download_from_azure(backup_id, local_path, _backend_config) do
    Logger.debug("Downloading from Azure to: #{local_path}")

    # Simulate Azure download
    :timer.sleep(1700)

    File.write!(local_path, "Mock backup content for #{backup_id}")
    {:ok, local_path}
  end

  defp download_from_local(backup_id, local_path, _backend_config) do
    Logger.debug("Copying from local storage to: #{local_path}")

    # Find the backup file in local storage
    # For simulation, just create the file
    File.write!(local_path, "Mock backup content for #{backup_id}")
    {:ok, local_path}
  end

  defp execute_multi_backend_delete(operation_id, backup_id, locations) do
    delete_tasks = Enum.map(locations, fn location ->
      Task.async(fn ->
        delete_from_backend(operation_id, backup_id, location)
      end)
    end)

    results = Task.await_many(delete_tasks, :timer.minutes(5))

    successful_deletes = Enum.count(results, fn result ->
      match?(:ok, result)
    end)

    if successful_deletes > 0 do
      {:ok, successful_deletes}
    else
      {:error, "All delete operations failed"}
    end
  end

  defp delete_from_backend(_operation_id, backup_id, {backend_key, _backend_config}) do
    {backend_type, region} = backend_key

    Logger.debug("Deleting #{backup_id} from #{backend_type} in #{region}")

    # Simulate deletion
    :timer.sleep(500)
    :ok
  end

  defp aggregate_backup_listings(_operation_id, filters, _state) do
    # In real implementation, would query all backends and aggregate results
    # For now, simulate backup listings

    mock_backups = Enum.map(1..20, fn i ->
      %{
        backup_id: "backup_#{i}_#{System.system_time(:millisecond)}",
        timestamp: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
        size_bytes: :rand.uniform(1000000) + 100000,
        backends: [:s3, :gcs],
        priority: Enum.random([:critical, :high, :medium, :low])
      }
    end)

    # Apply filters
    filtered_backups = apply_backup_filters(mock_backups, filters)

    {:ok, filtered_backups}
  end

  defp apply_backup_filters(backups, filters) do
    Enum.filter(backups, fn backup ->
      Enum.all?(filters, fn {key, value} ->
        case key do
          :priority -> backup.priority == value
          :min_size -> backup.size_bytes >= value
          :max_size -> backup.size_bytes <= value
          :after_date -> DateTime.compare(backup.timestamp, value) == :gt
          :before_date -> DateTime.compare(backup.timestamp, value) == :lt
          _ -> true
        end
      end)
    end)
  end

  defp perform_health_checks(backends) do
    Enum.reduce(backends, %{}, fn {backend_key, backend_config}, acc ->
      health_status = check_backend_health(backend_key, backend_config)
      Map.put(acc, backend_key, health_status)
    end)
  end

  defp check_backend_health(backend_key, backend_config) do
    {backend_type, region} = backend_key

    start_time = System.monotonic_time(:millisecond)

    try do
      # Perform health check specific to backend type
      case backend_type do
        :s3 -> check_s3_health(backend_config)
        :gcs -> check_gcs_health(backend_config)
        :azure_blob -> check_azure_health(backend_config)
        :local -> check_local_health(backend_config)
      end

      end_time = System.monotonic_time(:millisecond)
      latency = end_time - start_time

      %{
        backend: backend_type,
        region: region,
        healthy: true,
        last_check: DateTime.utc_now(),
        latency_ms: latency,
        available_space_gb: simulate_available_space(),
        error_rate: 0.0,
        last_error: nil
      }

    rescue
      error ->
        end_time = System.monotonic_time(:millisecond)
        latency = end_time - start_time

        %{
          backend: backend_type,
          region: region,
          healthy: false,
          last_check: DateTime.utc_now(),
          latency_ms: latency,
          available_space_gb: nil,
          error_rate: 1.0,
          last_error: Exception.message(error)
        }
    end
  end

  defp check_s3_health(_backend_config) do
    # Simulate S3 health check
    :timer.sleep(100)

    if :rand.uniform(100) > 5 do  # 95% success rate
      :ok
    else
      raise "S3 health check failed"
    end
  end

  defp check_gcs_health(_backend_config) do
    # Simulate GCS health check
    :timer.sleep(80)
    :ok
  end

  defp check_azure_health(_backend_config) do
    # Simulate Azure health check
    :timer.sleep(120)
    :ok
  end

  defp check_local_health(backend_config) do
    # Check local storage directory accessibility
    directory = backend_config.endpoints.directory

    if File.exists?(directory) do
      # Try to write and delete a test file
      test_file = Path.join(directory, ".health_check")

      File.write!(test_file, "health check")
      File.rm!(test_file)

      :ok
    else
      raise "Local storage directory not accessible: #{directory}"
    end
  end

  defp simulate_available_space do
    # Simulate available space (in GB)
    :rand.uniform(10000) + 1000.0
  end

  defp calculate_storage_statistics(state) do
    total_backends = map_size(state.backends)
    healthy_backends = Enum.count(state.health_status, fn {_backend, status} ->
      status.healthy
    end)

    total_operations = map_size(state.operation_metrics)
    success_rate = if total_operations > 0 do
      successful = Enum.count(state.operation_metrics, fn {_op, metrics} ->
        metrics.success_count > 0
      end)
      successful / total_operations * 100
    else
      100.0
    end

    average_latency = if healthy_backends > 0 do
      total_latency = Enum.reduce(state.health_status, 0, fn {_backend, status}, acc ->
        acc + (status.latency_ms || 0)
      end)
      total_latency / healthy_backends
    else
      0
    end

    %{
      total_backends: total_backends,
      healthy_backends: healthy_backends,
      unhealthy_backends: total_backends - healthy_backends,
      backend_health_rate: if(total_backends > 0, do: healthy_backends / total_backends * 100, else: 100),
      operation_success_rate: Float.round(success_rate, 2),
      average_latency_ms: Float.round(average_latency, 2),
      total_operations: total_operations,
      active_operations: map_size(state.active_operations)
    }
  end

  defp record_operation_success(state, operation_type, _operation_id) do
    metrics_key = {operation_type, :success}
    current_metrics = Map.get(state.operation_metrics, metrics_key, %{success_count: 0, last_success: nil})

    updated_metrics = %{current_metrics |
      success_count: current_metrics.success_count + 1,
      last_success: DateTime.utc_now()
    }

    %{state | operation_metrics: Map.put(state.operation_metrics, metrics_key, updated_metrics)}
  end

  defp record_operation_failure(state, operation_type, _operation_id, reason) do
    metrics_key = {operation_type, :failure}
    current_metrics = Map.get(state.operation_metrics, metrics_key, %{failure_count: 0, last_failure: nil, last_error: nil})

    updated_metrics = %{current_metrics |
      failure_count: current_metrics.failure_count + 1,
      last_failure: DateTime.utc_now(),
      last_error: reason
    }

    %{state | operation_metrics: Map.put(state.operation_metrics, metrics_key, updated_metrics)}
  end

  defp generate_remote_path(backup_id, _backend_config, metadata) do
    date_path = Date.utc_today() |> Date.to_string() |> String.replace("-", "/")
    priority = metadata[:priority] || :medium

    "backups/#{priority}/#{date_path}/#{backup_id}"
  end

  defp generate_operation_id do
    "storage_op_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)) <>
      "_" <>
      to_string(System.system_time(:millisecond))
  end

  defp schedule_health_check do
    # Check backend health every 5 minutes
    Process.send_after(self(), :health_check, :timer.minutes(5))
  end
end