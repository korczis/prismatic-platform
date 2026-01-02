defmodule PrismaticClaude.Storage do
  @moduledoc """
  Jednoduchý file-based fallback pro ukládání Mendel plánů a artefaktů.
  Nenahrazuje BlackBoard; jen umožní okamžitý persist mimo `Prismatic.*`.

  ## STORAGE_KEYS Contract

  Defines standardized key patterns for consistent data persistence:

  - **Plans**: `mendel/plans/{run_id}.json` - Experiment plans with metadata
  - **Evaluations**: `mendel/evals/{run_id}.json` - Evaluation results
  - **Results**: `mendel/results/{run_id}.json` - Run results with metrics
  - **Artifacts**: `mendel/artifacts/{run_id}/{artifact_name}` - Associated files

  ## Examples

      # Store a plan
      iex> Storage.store_plan("run_abc123", %{agent: "optimizer", cohort: "A"})
      :ok

      # Load evaluation results
      iex> Storage.load_eval("run_abc123")
      {:ok, %{primary_metric: 0.95, delta: 0.05}}

      # List all plans
      iex> Storage.list_plans()
      {:ok, ["run_abc123", "run_def456"]}
  """
  require Logger

  @root Path.expand(System.get_env("PRISMATIC_TMP", "./tmp/prismatic"))

  # STORAGE_KEYS Contract - Standardized key patterns
  @storage_keys %{
    plans: "mendel/plans",
    evals: "mendel/evals",
    results: "mendel/results",
    artifacts: "mendel/artifacts"
  }

  @type run_id :: String.t()
  @type plan_data :: map()
  @type eval_data :: map()
  @type result_data :: map()

  @spec write(scope :: String.t(), key :: String.t(), content :: iodata()) ::
          :ok | {:error, term()}
  @spec write(term(), term(), term()) :: term()
  @doc """
  Executes write.

    iex> PrismaticClaude.Storage.write(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Storage.write(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Storage.write(arg_3, arg_3, arg_3)
    result
  """
  def write(scope, key, content) do
    {latency_us, result} = :timer.tc(fn ->
      dir = Path.join(@root, scope)
      file_path = Path.join(dir, key)

      with :ok <- File.mkdir_p(dir),
           :ok <- File.write(file_path, content) do
        Logger.debug("Storage write: #{scope}/#{key} (#{byte_size(content)} bytes)")
        :ok
      else
        {:error, reason} = error ->
          Logger.error("Storage write failed: #{scope}/#{key} - #{inspect(reason)}")
          error
      end
    end)

    # Record metrics (convert microseconds to milliseconds)
    latency_ms = latency_us / 1000
    PrismaticClaude.Telemetry.Metrics.record_storage_op(:write, scope, latency_ms)

    result
  end

  @spec read(scope :: String.t(), key :: String.t()) :: {:ok, binary()} | {:error, term()}
  @doc """
  Executes read.

    iex> PrismaticClaude.Storage.read(arg_1, arg_1)
    result

    iex> PrismaticClaude.Storage.read(arg_2, arg_2)
    result

    iex> PrismaticClaude.Storage.read(arg_3, arg_3)
    result
  """
  def read(scope, key) do
    {latency_us, result} = :timer.tc(fn ->
      file_path = Path.join([@root, scope, key])

      case File.read(file_path) do
        {:ok, content} ->
          Logger.debug("Storage read: #{scope}/#{key} (#{byte_size(content)} bytes)")
          {:ok, content}

        {:error, reason} = error ->
          Logger.debug("Storage read failed: #{scope}/#{key} - #{inspect(reason)}")
          error
      end
    end)

    # Record metrics (convert microseconds to milliseconds)
    latency_ms = latency_us / 1000
    PrismaticClaude.Telemetry.Metrics.record_storage_op(:read, scope, latency_ms)

    result
  end

  @spec exists?(scope :: String.t(), key :: String.t()) :: boolean()
  def exists?(scope, key) do
    file_path = Path.join([@root, scope, key])
    File.exists?(file_path)
  end

  @spec list_keys(scope :: String.t()) :: {:ok, [String.t()]} | {:error, term()}
  @doc """
  Lists keys given scope.

    iex> PrismaticClaude.Storage.list_keys(arg_1)
    [...]

    iex> PrismaticClaude.Storage.list_keys(arg_2)
    [...]

    iex> PrismaticClaude.Storage.list_keys(arg_3)
    [...]
  """
  def list_keys(scope) do
    {latency_us, result} = :timer.tc(fn ->
      dir = Path.join(@root, scope)

      case File.ls(dir) do
        {:ok, files} ->
          keys =
            Enum.filter(files, fn file ->
              path = Path.join(dir, file)
              File.regular?(path)
            end)

          {:ok, keys}

        {:error, reason} = error ->
          Logger.debug("Storage list_keys failed: #{scope} - #{inspect(reason)}")
          error
      end
    end)

    # Record metrics (convert microseconds to milliseconds)
    latency_ms = latency_us / 1000
    PrismaticClaude.Telemetry.Metrics.record_storage_op(:list, scope, latency_ms)

    result
  end

  @spec delete(scope :: String.t(), key :: String.t()) :: :ok | {:error, term()}
  @doc """
  Executes delete.

    iex> PrismaticClaude.Storage.delete(arg_1, arg_1)
    result

    iex> PrismaticClaude.Storage.delete(arg_2, arg_2)
    result

    iex> PrismaticClaude.Storage.delete(arg_3, arg_3)
    result
  """
  def delete(scope, key) do
    {latency_us, result} = :timer.tc(fn ->
      file_path = Path.join([@root, scope, key])

      case File.rm(file_path) do
        :ok ->
          Logger.debug("Storage delete: #{scope}/#{key}")
          :ok

        {:error, reason} = error ->
          Logger.debug("Storage delete failed: #{scope}/#{key} - #{inspect(reason)}")
          error
      end
    end)

    # Record metrics (convert microseconds to milliseconds)
    latency_ms = latency_us / 1000
    PrismaticClaude.Telemetry.Metrics.record_storage_op(:delete, scope, latency_ms)

    result
  end

  # STORAGE_KEYS Functions - Plan/Eval/Results Persistence

  @doc """
  Store a Mendel experiment plan with metadata.

  ## Examples

      iex> plan = %{agent: "optimizer", cohort: "A", params: %{learning_rate: 0.01}}
      iex> Storage.store_plan("run_abc123", plan)
      :ok
  """
  @spec store_plan(run_id(), plan_data()) :: :ok | {:error, term()}
  def store_plan(run_id, plan_data) when is_map(plan_data) do
    scope = @storage_keys.plans
    key = "#{run_id}.json"

    enhanced_plan = Map.merge(plan_data, %{
      run_id: run_id,
      stored_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      storage_version: "1.0"
    })

    case Jason.encode(enhanced_plan) do
      {:ok, json} ->
        write(scope, key, json)

      {:error, reason} ->
        Logger.error("Failed to encode plan for #{run_id}: #{inspect(reason)}")
        {:error, {:encode_error, reason}}
    end
  end

  @doc """
  Load a stored experiment plan.

  ## Examples

      iex> Storage.load_plan("run_abc123")
      {:ok, %{agent: "optimizer", cohort: "A", run_id: "run_abc123"}}
  """
  @spec load_plan(run_id()) :: {:ok, plan_data()} | {:error, term()}
  def load_plan(run_id) do
    scope = @storage_keys.plans
    key = "#{run_id}.json"

    with {:ok, json} <- read(scope, key),
         {:ok, plan} <- Jason.decode(json, keys: :atoms) do
      {:ok, plan}
    else
      {:error, :enoent} -> {:error, :not_found}
      {:error, reason} = error ->
        Logger.error("Failed to load plan for #{run_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Store evaluation results for a run.

  ## Examples

      iex> eval = %{primary_metric: 0.95, delta: 0.05, winner: "cohort_a"}
      iex> Storage.store_eval("run_abc123", eval)
      :ok
  """
  @spec store_eval(run_id(), eval_data()) :: :ok | {:error, term()}
  def store_eval(run_id, eval_data) when is_map(eval_data) do
    scope = @storage_keys.evals
    key = "#{run_id}.json"

    enhanced_eval = Map.merge(eval_data, %{
      run_id: run_id,
      evaluated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      storage_version: "1.0"
    })

    case Jason.encode(enhanced_eval) do
      {:ok, json} ->
        write(scope, key, json)

      {:error, reason} ->
        Logger.error("Failed to encode eval for #{run_id}: #{inspect(reason)}")
        {:error, {:encode_error, reason}}
    end
  end

  @doc """
  Load evaluation results for a run.

  ## Examples

      iex> Storage.load_eval("run_abc123")
      {:ok, %{primary_metric: 0.95, delta: 0.05}}
  """
  @spec load_eval(run_id()) :: {:ok, eval_data()} | {:error, term()}
  def load_eval(run_id) do
    scope = @storage_keys.evals
    key = "#{run_id}.json"

    with {:ok, json} <- read(scope, key),
         {:ok, eval} <- Jason.decode(json, keys: :atoms) do
      {:ok, eval}
    else
      {:error, :enoent} -> {:error, :not_found}
      {:error, reason} = error ->
        Logger.error("Failed to load eval for #{run_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Store run results with metrics.

  ## Examples

      iex> result = %{latency_ms: 150, status: "completed", metrics: %{accuracy: 0.98}}
      iex> Storage.store_result("run_abc123", result)
      :ok
  """
  @spec store_result(run_id(), result_data()) :: :ok | {:error, term()}
  def store_result(run_id, result_data) when is_map(result_data) do
    scope = @storage_keys.results
    key = "#{run_id}.json"

    enhanced_result = Map.merge(result_data, %{
      run_id: run_id,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      storage_version: "1.0"
    })

    case Jason.encode(enhanced_result) do
      {:ok, json} ->
        write(scope, key, json)

      {:error, reason} ->
        Logger.error("Failed to encode result for #{run_id}: #{inspect(reason)}")
        {:error, {:encode_error, reason}}
    end
  end

  @doc """
  Load run results.

  ## Examples

      iex> Storage.load_result("run_abc123")
      {:ok, %{latency_ms: 150, status: "completed"}}
  """
  @spec load_result(run_id()) :: {:ok, result_data()} | {:error, term()}
  def load_result(run_id) do
    scope = @storage_keys.results
    key = "#{run_id}.json"

    with {:ok, json} <- read(scope, key),
         {:ok, result} <- Jason.decode(json, keys: :atoms) do
      {:ok, result}
    else
      {:error, :enoent} -> {:error, :not_found}
      {:error, reason} = error ->
        Logger.error("Failed to load result for #{run_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  List all stored plans.

  Returns list of run IDs.

  ## Examples

      iex> Storage.list_plans()
      {:ok, ["run_abc123", "run_def456"]}
  """
  @spec list_plans() :: {:ok, [run_id()]} | {:error, term()}
  def list_plans do
    scope = @storage_keys.plans

    case list_keys(scope) do
      {:ok, files} ->
        run_ids = Enum.map(files, &String.replace_suffix(&1, ".json", ""))
        {:ok, run_ids}

      error ->
        error
    end
  end

  @doc """
  List all stored evaluations.

  Returns list of run IDs.

  ## Examples

      iex> Storage.list_evals()
      {:ok, ["run_abc123", "run_def456"]}
  """
  @spec list_evals() :: {:ok, [run_id()]} | {:error, term()}
  def list_evals do
    scope = @storage_keys.evals

    case list_keys(scope) do
      {:ok, files} ->
        run_ids = Enum.map(files, &String.replace_suffix(&1, ".json", ""))
        {:ok, run_ids}

      error ->
        error
    end
  end

  @doc """
  List all stored results.

  Returns list of run IDs.

  ## Examples

      iex> Storage.list_results()
      {:ok, ["run_abc123", "run_def456"]}
  """
  @spec list_results() :: {:ok, [run_id()]} | {:error, term()}
  def list_results do
    scope = @storage_keys.results

    case list_keys(scope) do
      {:ok, files} ->
        run_ids = Enum.map(files, &String.replace_suffix(&1, ".json", ""))
        {:ok, run_ids}

      error ->
        error
    end
  end

  @doc """
  Store an artifact file for a run.

  ## Examples

      iex> Storage.store_artifact("run_abc123", "log.txt", "Run completed successfully")
      :ok
  """
  @spec store_artifact(run_id(), String.t(), iodata()) :: :ok | {:error, term()}
  def store_artifact(run_id, artifact_name, content) do
    scope = "#{@storage_keys.artifacts}/#{run_id}"
    write(scope, artifact_name, content)
  end

  @doc """
  Load an artifact file for a run.

  ## Examples

      iex> Storage.load_artifact("run_abc123", "log.txt")
      {:ok, "Run completed successfully"}
  """
  @spec load_artifact(run_id(), String.t()) :: {:ok, binary()} | {:error, term()}
  def load_artifact(run_id, artifact_name) do
    scope = "#{@storage_keys.artifacts}/#{run_id}"
    read(scope, artifact_name)
  end

  @spec root_path() :: String.t()
  def root_path, do: @root

  # Unified API compatibility functions (aliases for read/write/append operations)

  @doc """
  Get a value from storage (wrapper for read/2).

  Can be called in two ways:
  - `get(full_key, opts)` - single key with path separators
  - `get(scope, key)` - separate scope and key arguments

  ## Examples

      iex> Storage.get("mendel/plans/run123.json")
      {:ok, "..."}

      iex> Storage.get("evolution/societies", "session/audit.jsonl")
      {:ok, "..."}
  """
  @spec get(String.t(), String.t() | keyword()) :: {:ok, term()} | {:error, term()}
  def get(scope_or_key, key_or_opts \\ [])

  # Two-argument form with scope and key
  def get(scope, key) when is_binary(key) do
    read(scope, key)
  end

  # Single key form with optional opts
  def get(key, opts) when is_list(opts) do
    [scope | rest] = String.split(key, "/", parts: 2)
    file_key = List.first(rest) || key

    read(scope, file_key)
  end

  @doc """
  Put a value into storage (wrapper for write/3).
  """
  @spec put(String.t(), term(), keyword()) :: :ok | {:error, term()}
  @doc """
  Executes put.

    iex> PrismaticClaude.Storage.put(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Storage.put(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Storage.put(arg_3, arg_3, arg_3)
    result
  """
  def put(key, value, _opts \\ []) do
    [scope | rest] = String.split(key, "/", parts: 2)
    file_key = List.first(rest) || key

    content = Jason.encode!(value)
    write(scope, file_key, content)
  end

  @doc """
  Append to a list in storage.
  Currently not supported by file-based backend.
  """
  @spec append(String.t(), term(), keyword()) :: {:error, :not_supported}
  @doc """
  Executes append.

    iex> PrismaticClaude.Storage.append(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Storage.append(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Storage.append(arg_3, arg_3, arg_3)
    result
  """
  def append(_key, _value, _opts \\ []) do
    {:error, :not_supported}
  end

  @spec clear_scope(scope :: String.t()) :: :ok | {:error, term()}
  @doc """
  Executes clear scope.

    iex> PrismaticClaude.Storage.clear_scope(arg_1)
    result

    iex> PrismaticClaude.Storage.clear_scope(arg_2)
    result

    iex> PrismaticClaude.Storage.clear_scope(arg_3)
    result
  """
  def clear_scope(scope) do
    dir = Path.join(@root, scope)

    case File.rm_rf(dir) do
      {:ok, _deleted} ->
        Logger.debug("Storage clear_scope: #{scope}")
        :ok

      {:error, reason, _path} ->
        Logger.error("Storage clear_scope failed: #{scope} - #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ===== Unified API compatibility functions =====
  # Note: get/2, put/3, and append/3 are defined above

  @doc """
  List keys matching a pattern in storage.
  """
  @spec list(String.t(), String.t()) :: {:ok, list(String.t())} | {:error, term()}
  def list(scope, pattern \\ "*") do
    dir = Path.join(@root, scope)

    case File.ls(dir) do
      {:ok, files} ->
        matching =
          files
          |> Enum.filter(&String.match?(&1, ~r/#{Regex.escape(pattern)}/))

        {:ok, matching}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
