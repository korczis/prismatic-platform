defmodule AIAD.Bootstrap do
  @moduledoc """
  AIAD Bootstrap Sequence Implementation

  Implements the 6-phase bootstrap sequence for loading and activating
  AIAD entities in host tools (Claude Code, Zed, Aide).

  ## Phases

  1. **Detection** (< 1ms) - Detect .aiad/ directory and manifest
  2. **Loading** (< 5ms) - Load manifest and registries with caching
  3. **Validation** (< 2ms) - Validate runtime context
  4. **Planning** (< 1ms) - Build merge plan based on priority
  5. **Export** (< 5ms) - Export to host tool format
  6. **Activation** (< 10ms) - Activate entities in load order

  ## Usage

      # Full bootstrap sequence
      {:ok, result} = AIAD.Bootstrap.run()

      # Bootstrap with options
      {:ok, result} = AIAD.Bootstrap.run(
        base_path: ".aiad",
        host_tool: :claude,
        strict: false,
        export: true,
        timeout_ms: 110
      )

      # Individual phases
      {:ok, :detected} = AIAD.Bootstrap.detect(".aiad")
      {:ok, context} = AIAD.Bootstrap.load(".aiad")
      {:ok, plan} = AIAD.Bootstrap.plan(context)

  ## Timing Budget

  | Phase | Target | Maximum |
  |-------|--------|---------|
  | Detection | < 1ms | 5ms |
  | Loading | < 5ms | 20ms |
  | Validation | < 2ms | 10ms |
  | Planning | < 1ms | 5ms |
  | Export | < 5ms | 20ms |
  | Activation | < 10ms | 50ms |
  | **Total** | **< 25ms** | **110ms** |

  ## Configuration

  Configuration is read from manifest.toml:

      [autoload]
      enabled = true
      priority = ["aiad", "claude", "agents"]
      on_error = "warn"
      strict = false

      [bootstrap]
      cache = true
      export = true
      timeout_ms = 110

  ## Environment Variables

      # Override autoload setting
      AIAD_AUTOLOAD=true|false

      # Set validation mode
      AIAD_VALIDATION=default|strict|skip

      # Set timeout
      AIAD_TIMEOUT_MS=110

      # Enable debug logging
      AIAD_DEBUG=true
  """

  alias AIAD.Loader

  @default_timeout_ms 110
  @default_base_path ".aiad"

  # Bootstrap result structure
  defmodule Result do
    @moduledoc "Bootstrap execution result"
    defstruct [
      :status,
      :phases,
      :context,
      :plan,
      :export_path,
      :activated,
      :duration_ms,
      :errors,
      :warnings
    ]

    @type t :: %__MODULE__{
            status: :ok | :partial | :failed,
            phases: %{atom() => phase_result()},
            context: map() | nil,
            plan: map() | nil,
            export_path: String.t() | nil,
            activated: list() | nil,
            duration_ms: non_neg_integer(),
            errors: list(),
            warnings: list()
          }

    @type phase_result :: %{
            status: :ok | :skipped | :failed,
            duration_ms: non_neg_integer(),
            message: String.t() | nil
          }
  end

  @doc """
  Run complete bootstrap sequence.

  ## Options

    * `:base_path` - Path to .aiad directory (default: ".aiad")
    * `:host_tool` - Host tool identifier (:claude, :zed, :aide)
    * `:strict` - Enable strict validation (default: from manifest or false)
    * `:export` - Enable export phase (default: from manifest or true)
    * `:timeout_ms` - Maximum execution time (default: 110ms)
    * `:on_error` - Error handling (:silent, :warn, :abort, default: from manifest)
    * `:force_reload` - Skip cache and force fresh load (default: false)

  ## Returns

    * `{:ok, result}` - Bootstrap succeeded (status: :ok or :partial)
    * `{:error, reason}` - Bootstrap failed (status: :failed)

  ## Examples

      # Default bootstrap
      {:ok, result} = AIAD.Bootstrap.run()

      # Strict mode with custom timeout
      {:ok, result} = AIAD.Bootstrap.run(strict: true, timeout_ms: 200)

      # Force reload without cache
      {:ok, result} = AIAD.Bootstrap.run(force_reload: true)
  """
  @spec run(keyword()) :: {:ok, Result.t()} | {:error, term()}
  def run(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    base_path = Keyword.get(opts, :base_path, @default_base_path)
    timeout_ms = Keyword.get(opts, :timeout_ms, @default_timeout_ms)

    log(:info, "Starting AIAD bootstrap sequence")

    phases = %{}
    errors = []
    warnings = []

    # Phase 1: Detection
    {phase1_result, phases, errors, warnings} =
      run_phase(:detection, phases, errors, warnings, fn ->
        detect(base_path)
      end)

    if phase1_result == :ok do
      # Phase 2: Loading
      {phase2_result, context, phases, errors, warnings} =
        run_phase_with_result(:loading, phases, errors, warnings, fn ->
          load(base_path, opts)
        end)

      if phase2_result == :ok and context do
        # Merge manifest config with options
        opts = merge_manifest_options(context, opts)

        # Phase 3: Validation
        {_phase3_result, phases, errors, warnings} =
          run_phase(:validation, phases, errors, warnings, fn ->
            validate(context, opts)
          end)

        # Phase 4: Planning
        {_phase4_result, plan, phases, errors, warnings} =
          run_phase_with_result(:planning, phases, errors, warnings, fn ->
            plan(context, opts)
          end)

        # Phase 5: Export
        {_phase5_result, export_path, phases, errors, warnings} =
          if Keyword.get(opts, :export, true) do
            run_phase_with_result(:export, phases, errors, warnings, fn ->
              export(context, plan, opts)
            end)
          else
            log(:info, "Export phase skipped (disabled)")

            phases =
              Map.put(phases, :export, %{
                status: :skipped,
                duration_ms: 0,
                message: "Export disabled"
              })

            {:skipped, nil, phases, errors, warnings}
          end

        # Phase 6: Activation
        {_phase6_result, activated, phases, errors, warnings} =
          run_phase_with_result(:activation, phases, errors, warnings, fn ->
            activate(plan, opts)
          end)

        # Calculate total duration
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        # Check timeout
        warnings =
          if duration_ms > timeout_ms do
            warning = "Bootstrap exceeded timeout (#{duration_ms}ms > #{timeout_ms}ms)"
            log(:warn, warning)
            [warning | warnings]
          else
            warnings
          end

        # Determine overall status
        status = determine_status(phases, errors)

        result = %Result{
          status: status,
          phases: phases,
          context: context,
          plan: plan,
          export_path: export_path,
          activated: activated,
          duration_ms: duration_ms,
          errors: Enum.reverse(errors),
          warnings: Enum.reverse(warnings)
        }

        log(:info, "Bootstrap complete (#{duration_ms}ms, status: #{status})")

        if status == :failed do
          {:error, result}
        else
          {:ok, result}
        end
      else
        # Loading failed
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        result = %Result{
          status: :failed,
          phases: phases,
          context: nil,
          plan: nil,
          export_path: nil,
          activated: nil,
          duration_ms: duration_ms,
          errors: Enum.reverse(errors),
          warnings: Enum.reverse(warnings)
        }

        {:error, result}
      end
    else
      # Detection failed
      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      result = %Result{
        status: :failed,
        phases: phases,
        context: nil,
        plan: nil,
        export_path: nil,
        activated: nil,
        duration_ms: duration_ms,
        errors: Enum.reverse(errors),
        warnings: Enum.reverse(warnings)
      }

      # Silent skip if no .aiad/ directory
      if Enum.any?(errors, fn e -> String.contains?(e, "not found") end) do
        log(:debug, "No .aiad/ directory found - skipping bootstrap silently")
        {:ok, %{result | status: :skipped}}
      else
        {:error, result}
      end
    end
  end

  @doc """
  Phase 1: Detect .aiad/ directory and manifest.

  ## Returns

    * `:ok` - Directory and manifest found
    * `{:error, reason}` - Detection failed

  ## Examples

      :ok = AIAD.Bootstrap.detect(".aiad")
      {:error, :not_found} = AIAD.Bootstrap.detect("missing")
  """
  @spec detect(String.t()) :: :ok | {:error, term()}
  def detect(base_path \\ @default_base_path) do
    log(:debug, "Phase 1: Detection starting")

    cond do
      not File.dir?(base_path) ->
        log(:debug, "Directory #{base_path} not found")
        {:error, :not_found}

      not manifest_exists?(base_path) ->
        log(:warn, "Directory #{base_path} exists but no manifest found")
        {:error, :no_manifest}

      true ->
        log(:debug, "Detected #{base_path} with manifest")
        :ok
    end
  end

  @doc """
  Phase 2: Load manifest and registries with caching.

  ## Options

    * `:force_reload` - Skip cache (default: false)
    * `:cache` - Enable caching (default: true)

  ## Returns

    * `{:ok, context}` - Runtime context loaded
    * `{:error, reason}` - Loading failed

  ## Examples

      {:ok, context} = AIAD.Bootstrap.load(".aiad")
      {:ok, context} = AIAD.Bootstrap.load(".aiad", force_reload: true)
  """
  @spec load(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def load(base_path \\ @default_base_path, opts \\ []) do
    log(:debug, "Phase 2: Loading starting")

    cache_enabled = Keyword.get(opts, :cache, true)

    if cache_enabled do
      Loader.init_cache()
    end

    case Loader.build_runtime_context(base_path, opts) do
      {:ok, context} ->
        autoload_enabled = get_in(context, [:manifest, "autoload", "enabled"])

        if autoload_enabled == false do
          log(:info, "Autoload disabled - loaded manifest only")
        else
          log(
            :info,
            "Loaded #{map_size(context.agents)} agents, #{map_size(context.commands)} commands, #{map_size(context.pipelines)} pipelines"
          )
        end

        {:ok, context}

      {:error, reason} ->
        log(:error, "Loading failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Phase 3: Validate runtime context.

  ## Options

    * `:strict` - Enable strict validation (default: false)
    * `:check_files` - Verify file references (default: true)

  ## Returns

    * `:ok` - Validation passed
    * `{:error, errors}` - Validation failed

  ## Examples

      :ok = AIAD.Bootstrap.validate(context)
      {:error, errors} = AIAD.Bootstrap.validate(context, strict: true)
  """
  @spec validate(map(), keyword()) :: :ok | {:error, term()}
  def validate(context, opts \\ []) do
    log(:debug, "Phase 3: Validation starting")

    strict = Keyword.get(opts, :strict, false)

    case Loader.validate_context(context, opts) do
      {:ok, _context} ->
        mode = if strict, do: "strict", else: "default"
        log(:debug, "Validation passed (#{mode} mode)")
        :ok

      {:error, {:validation_errors, errors}} ->
        log(:warn, "Validation found #{length(errors)} errors")

        if strict do
          {:error, {:validation_errors, errors}}
        else
          # Default mode: warn but continue
          :ok
        end

      {:error, reason} ->
        log(:error, "Validation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Phase 4: Build merge plan based on priority.

  ## Options

    * `:priority_order` - Custom priority order (default: from manifest)
    * `:include` - Entity inclusion filters (default: [])
    * `:exclude` - Entity exclusion filters (default: [])

  ## Returns

    * `{:ok, plan}` - Merge plan created
    * `{:error, reason}` - Planning failed

  ## Examples

      {:ok, plan} = AIAD.Bootstrap.plan(context)
      {:ok, plan} = AIAD.Bootstrap.plan(context, include: ["estimator.*"])
  """
  @spec plan(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def plan(context, opts \\ []) do
    log(:debug, "Phase 4: Planning starting")

    case Loader.build_merge_plan(context, opts) do
      {:ok, plan} ->
        log(
          :debug,
          "Merge plan: #{length(plan.agents)} agents, #{length(plan.commands)} commands, #{length(plan.pipelines)} pipelines"
        )

        {:ok, plan}

      {:error, reason} ->
        log(:error, "Planning failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Phase 5: Export to host tool format.

  ## Options

    * `:host_tool` - Tool identifier (:claude, :zed, :aide, default: :claude)
    * `:export_dir` - Custom export directory (default: auto-detected)

  ## Returns

    * `{:ok, export_path}` - Export file path
    * `{:error, reason}` - Export failed

  ## Examples

      {:ok, path} = AIAD.Bootstrap.export(context, plan)
      {:ok, path} = AIAD.Bootstrap.export(context, plan, host_tool: :zed)
  """
  @spec export(map(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def export(context, plan, opts \\ []) do
    log(:debug, "Phase 5: Export starting")

    host_tool = Keyword.get(opts, :host_tool, detect_host_tool())
    export_dir = Keyword.get(opts, :export_dir, get_export_dir(host_tool))

    # Convert load_order tuples to JSON-friendly format
    load_order_json =
      Enum.map(plan.load_order, fn {type, id} ->
        %{"type" => to_string(type), "id" => id}
      end)

    export_data = %{
      "aiad_version" => "1.0.0",
      "project" => context.manifest["project"] || %{},
      "entities" => %{
        "agents" => Enum.map(plan.agents, fn id -> context.agents[id] end),
        "commands" => Enum.map(plan.commands, fn id -> context.commands[id] end),
        "pipelines" => Enum.map(plan.pipelines, fn id -> context.pipelines[id] end)
      },
      "load_order" => load_order_json,
      "metadata" => context.metadata,
      "generated_at" => DateTime.utc_now() |> DateTime.to_iso8601()
    }

    export_path = Path.join(export_dir, "aiad-index.json")

    # Ensure directory exists
    File.mkdir_p!(export_dir)

    # Write export file (atomic write)
    case write_json_atomic(export_path, export_data) do
      :ok ->
        log(:info, "Exported to #{export_path}")
        {:ok, export_path}

      {:error, reason} ->
        log(:error, "Export failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Phase 6: Activate entities in load order.

  ## Options

    * `:dry_run` - Don't actually activate (default: false)

  ## Returns

    * `{:ok, activated}` - List of activated entity IDs
    * `{:error, reason}` - Activation failed

  ## Examples

      {:ok, activated} = AIAD.Bootstrap.activate(plan)
      {:ok, []} = AIAD.Bootstrap.activate(plan, dry_run: true)
  """
  @spec activate(map(), keyword()) :: {:ok, list()} | {:error, term()}
  def activate(plan, opts \\ []) do
    log(:debug, "Phase 6: Activation starting")

    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      log(:info, "Dry run - #{length(plan.load_order)} entities would be activated")
      {:ok, []}
    else
      # In actual implementation, this would register with host tool
      # For now, just report success
      activated =
        Enum.map(plan.load_order, fn {type, id} ->
          log(:debug, "Activated #{type}: #{id}")
          id
        end)

      log(:info, "Activated #{length(activated)} entities")
      {:ok, activated}
    end
  end

  # Private helper functions

  defp run_phase(phase_name, phases, errors, warnings, fun) do
    {result, _value, phases, errors, warnings} =
      run_phase_with_result(phase_name, phases, errors, warnings, fun)

    {result, phases, errors, warnings}
  end

  defp run_phase_with_result(phase_name, phases, errors, warnings, fun) do
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        fun.()
      rescue
        e ->
          error = "Phase #{phase_name} crashed: #{Exception.message(e)}"
          log(:error, error)
          {:error, error}
      end

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    case result do
      :ok ->
        phases =
          Map.put(phases, phase_name, %{
            status: :ok,
            duration_ms: duration_ms,
            message: nil
          })

        {:ok, nil, phases, errors, warnings}

      {:ok, value} ->
        phases =
          Map.put(phases, phase_name, %{
            status: :ok,
            duration_ms: duration_ms,
            message: nil
          })

        {:ok, value, phases, errors, warnings}

      {:error, reason} ->
        error = "Phase #{phase_name} failed: #{inspect(reason)}"

        phases =
          Map.put(phases, phase_name, %{
            status: :failed,
            duration_ms: duration_ms,
            message: error
          })

        {:failed, nil, phases, [error | errors], warnings}
    end
  end

  defp determine_status(phases, errors) do
    failed_phases = Enum.count(phases, fn {_name, phase} -> phase.status == :failed end)

    cond do
      not Enum.empty?(errors) and failed_phases > 0 -> :failed
      failed_phases > 0 -> :partial
      true -> :ok
    end
  end

  defp manifest_exists?(base_path) do
    formats = ["manifest.toml", "manifest.yaml", "manifest.yml", "manifest.json"]
    Enum.any?(formats, fn name -> File.exists?(Path.join(base_path, name)) end)
  end

  defp merge_manifest_options(context, opts) do
    autoload_config = get_in(context, [:manifest, "autoload"]) || %{}
    bootstrap_config = get_in(context, [:manifest, "bootstrap"]) || %{}

    opts
    |> Keyword.put_new(:strict, Map.get(autoload_config, "strict", false))
    |> Keyword.put_new(:on_error, Map.get(autoload_config, "on_error", "warn"))
    |> Keyword.put_new(:cache, Map.get(bootstrap_config, "cache", true))
    |> Keyword.put_new(:export, Map.get(bootstrap_config, "export", true))
    |> Keyword.put_new(:timeout_ms, Map.get(bootstrap_config, "timeout_ms", @default_timeout_ms))
  end

  defp detect_host_tool do
    cond do
      File.dir?(".claude") -> :claude
      File.dir?(".zed") -> :zed
      File.dir?(".aide") -> :aide
      true -> :claude
    end
  end

  defp get_export_dir(host_tool) do
    case host_tool do
      :claude -> ".claude"
      :zed -> ".zed"
      :aide -> ".aide"
      _ -> ".claude"
    end
  end

  defp write_json_atomic(path, data) do
    json = JSON.encode!(data)

    # Atomic write: write to temp file, then rename
    temp_path = path <> ".tmp"

    with :ok <- File.write(temp_path, json),
         :ok <- File.rename(temp_path, path) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp log(level, message) do
    debug = System.get_env("AIAD_DEBUG") == "true"

    should_log =
      case level do
        :debug -> debug
        _ -> true
      end

    if should_log do
      prefix =
        case level do
          :info -> "[AIAD] INFO"
          :warn -> "[AIAD] WARN"
          :error -> "[AIAD] ERROR"
          :debug -> "[AIAD] DEBUG"
        end

      IO.puts("#{prefix}: #{message}")
    end
  end
end
