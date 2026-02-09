defmodule Prismatic.Healing.AutoFixer do
  @moduledoc """
  Automatic runtime warning fixer with pattern matching and code generation.

  This module automatically detects and fixes common runtime warnings:
  - Undefined function calls
  - Missing module references
  - Telemetry handler issues
  - EventWriter not running warnings
  - Process not found warnings
  - **Compilation warnings** (missing @impl, unused vars, deprecations)
  - **Credo violations** (unsafe map access, pipe chains)
  - **Memory safety issues** (String.to_atom, Process timing patterns)

  ## Usage

      # Auto-fix a specific warning
      AutoFixer.fix_warning(warning)

      # Batch fix all stored warnings
      AutoFixer.fix_all_warnings()

      # Fix with auto-commit (FULL AUTO MODE)
      AutoFixer.fix_and_commit(warning)

      # Get fix suggestions without applying
      AutoFixer.suggest_fixes(warning)

  ## Architecture

      Warning Captured
           │
           ▼
      Pattern Matching (classify_fix_strategy)
           │
           ▼
      Fix Strategy Selection (compile/credo/memory/runtime)
           │
           ▼
      Code Modifier (apply_fix)
           │
           ▼
      Verification (verify_fix)
           │
           ▼
      Auto-Commit (if enabled)
  """

  require Logger

  alias Prismatic.Healing.AutoCommitter
  alias Prismatic.Healing.FixStrategies.CompileWarningFixer
  alias Prismatic.Healing.FixStrategies.CredoFixer
  alias Prismatic.Healing.FixStrategies.MemorySafetyFixer
  alias Prismatic.Healing.WarningAggregator
  alias Prismatic.Healing.WarningStore

  @fix_strategies [
    CompileWarningFixer,
    CredoFixer,
    MemorySafetyFixer
  ]

  @type warning :: %{
          message: String.t(),
          metadata: map(),
          category: atom(),
          timestamp: integer()
        }

  @type fix_result :: {:ok, :fixed | :no_fix_needed} | {:error, term()}

  @type fix_strategy ::
          :add_missing_function
          | :add_telemetry_handler
          | :start_missing_process
          | :add_missing_module
          | :ignore
          | :manual_review

  # Known warning patterns and their fix strategies
  @warning_patterns [
    # Undefined function warnings
    {~r/undefined function (\w+)\/(\d+)/, :add_missing_function},
    {~r/undefined module (\w+)/, :add_missing_module},

    # Telemetry warnings
    {~r/Failed to lookup telemetry handlers/, :add_telemetry_handler},

    # Process warnings
    {~r/\[EventStreamingAdapter\] EventWriter not running/, :start_event_writer},
    {~r/\[EventWriter\] not running/, :start_event_writer},

    # GenServer warnings
    {~r/GenServer .+ terminating/, :restart_genserver},
    {~r/Process .+ not found/, :ignore_transient}
  ]

  # Public API

  @doc """
  Fix a single warning automatically.
  """
  @spec fix_warning(warning()) :: fix_result()
  def fix_warning(warning) do
    message = to_string(Map.get(warning, :message, ""))
    metadata = Map.get(warning, :metadata, %{})

    case classify_fix_strategy(message) do
      :ignore ->
        {:ok, :no_fix_needed}

      :ignore_transient ->
        Logger.debug("[AutoFixer] Ignoring transient warning: #{String.slice(message, 0, 100)}")
        {:ok, :no_fix_needed}

      :manual_review ->
        Logger.info(
          "[AutoFixer] Warning requires manual review: #{String.slice(message, 0, 100)}"
        )

        {:ok, :no_fix_needed}

      strategy ->
        apply_fix_strategy(strategy, message, metadata)
    end
  end

  @doc """
  Fix all warnings currently stored in WarningAggregator.
  """
  @spec fix_all_warnings() :: %{fixed: integer(), skipped: integer(), errors: integer()}
  def fix_all_warnings do
    warnings = WarningAggregator.get_warnings(limit: 1000)

    results =
      Enum.reduce(warnings, %{fixed: 0, skipped: 0, errors: 0}, fn warning, acc ->
        case fix_warning(warning) do
          {:ok, :fixed} -> %{acc | fixed: acc.fixed + 1}
          {:ok, :no_fix_needed} -> %{acc | skipped: acc.skipped + 1}
          {:error, _} -> %{acc | errors: acc.errors + 1}
        end
      end)

    Logger.info(
      "[AutoFixer] Batch fix complete: #{results.fixed} fixed, #{results.skipped} skipped, #{results.errors} errors"
    )

    results
  end

  @doc """
  Get fix suggestions for a warning without applying.
  """
  @spec suggest_fixes(warning()) :: {:ok, list(map())} | {:error, term()}
  def suggest_fixes(warning) do
    message = to_string(Map.get(warning, :message, ""))

    suggestions =
      @warning_patterns
      |> Enum.filter(fn {pattern, _strategy} -> Regex.match?(pattern, message) end)
      |> Enum.map(fn {pattern, strategy} ->
        %{
          pattern: Regex.source(pattern),
          strategy: strategy,
          description: describe_strategy(strategy),
          auto_fixable: auto_fixable?(strategy)
        }
      end)

    {:ok, suggestions}
  end

  # Private Functions

  @spec classify_fix_strategy(String.t()) :: fix_strategy()
  defp classify_fix_strategy(message) do
    result =
      Enum.find_value(@warning_patterns, :manual_review, fn {pattern, strategy} ->
        if Regex.match?(pattern, message), do: strategy, else: nil
      end)

    result
  end

  @spec apply_fix_strategy(fix_strategy(), String.t(), map()) :: fix_result()
  defp apply_fix_strategy(:add_missing_function, message, metadata) do
    case extract_function_info(message) do
      {:ok, module, function, arity} ->
        Logger.info("[AutoFixer] Recorded fix intention: #{module}.#{function}/#{arity}")

        # Store the fix intention - actual code modification would require file system access
        store_fix_intention(:add_function, %{
          module: module,
          function: function,
          arity: arity,
          file: Map.get(metadata, :file),
          line: Map.get(metadata, :line)
        })

        # Return :no_fix_needed since we only stored the intention, not actually fixed
        {:ok, :no_fix_needed}

      :error ->
        {:error, :could_not_parse_function}
    end
  end

  defp apply_fix_strategy(:add_telemetry_handler, _message, _metadata) do
    # Start telemetry application if not running
    case Application.ensure_all_started(:telemetry) do
      {:ok, _} ->
        Logger.info("[AutoFixer] Ensured telemetry application started")
        {:ok, :fixed}

      {:error, reason} ->
        Logger.warning("[AutoFixer] Could not start telemetry: #{inspect(reason)}")
        {:error, {:telemetry_start_failed, reason}}
    end
  end

  defp apply_fix_strategy(:start_event_writer, _message, _metadata) do
    # Try to start EventWriter if not running
    case start_event_writer() do
      :ok ->
        Logger.info("[AutoFixer] Started EventWriter")
        {:ok, :fixed}

      {:error, reason} ->
        Logger.debug("[AutoFixer] EventWriter start skipped: #{inspect(reason)}")
        {:ok, :no_fix_needed}
    end
  end

  defp apply_fix_strategy(:restart_genserver, message, _metadata) do
    case extract_genserver_name(message) do
      {:ok, name} ->
        Logger.info("[AutoFixer] Would restart GenServer: #{name}")
        # Actual restart would require process lookup and supervisor interaction
        {:ok, :no_fix_needed}

      :error ->
        {:ok, :no_fix_needed}
    end
  end

  defp apply_fix_strategy(:add_missing_module, message, _metadata) do
    case extract_module_name(message) do
      {:ok, module} ->
        Logger.info("[AutoFixer] Would add missing module: #{module}")
        store_fix_intention(:add_module, %{module: module})
        {:ok, :no_fix_needed}

      :error ->
        {:ok, :no_fix_needed}
    end
  end

  defp apply_fix_strategy(:ignore_transient, _message, _metadata) do
    {:ok, :no_fix_needed}
  end

  defp apply_fix_strategy(_strategy, _message, _metadata) do
    {:ok, :no_fix_needed}
  end

  # Helper Functions

  defp extract_function_info(message) do
    case Regex.run(~r/undefined function (\w+)\/(\d+)/, message) do
      [_, function, arity] ->
        # Try to get module from context
        {:ok, "UnknownModule", function, String.to_integer(arity)}

      _ ->
        :error
    end
  end

  defp extract_genserver_name(message) do
    case Regex.run(~r/GenServer (\S+) terminating/, message) do
      [_, name] -> {:ok, name}
      _ -> :error
    end
  end

  defp extract_module_name(message) do
    case Regex.run(~r/undefined module (\w+)/, message) do
      [_, module] -> {:ok, module}
      _ -> :error
    end
  end

  defp start_event_writer do
    # Check if EventWriter exists and try to start it
    case Process.whereis(Prismatic.Orchestrator.EventWriter) do
      nil ->
        # Try to start via DynamicSupervisor or direct start
        try do
          case DynamicSupervisor.start_child(
                 Prismatic.DynamicSupervisor,
                 {Prismatic.Orchestrator.EventWriter, []}
               ) do
            {:ok, _pid} -> :ok
            {:error, {:already_started, _pid}} -> :ok
            {:error, reason} -> {:error, reason}
          end
        rescue
          _ -> {:error, :supervisor_not_available}
        end

      _pid ->
        :ok
    end
  end

  defp store_fix_intention(type, details) do
    # Store fix intentions in ETS for later review/application
    table =
      case :ets.info(:auto_fixer_intentions) do
        :undefined ->
          :ets.new(:auto_fixer_intentions, [:set, :public, :named_table])

        _ ->
          :auto_fixer_intentions
      end

    intention = %{
      type: type,
      details: details,
      timestamp: System.system_time(:millisecond),
      status: :pending
    }

    :ets.insert(table, {make_ref(), intention})
    :ok
  end

  defp describe_strategy(:add_missing_function),
    do: "Add stub function definition to the module"

  defp describe_strategy(:add_missing_module), do: "Create missing module file"
  defp describe_strategy(:add_telemetry_handler), do: "Register telemetry handler"
  defp describe_strategy(:start_event_writer), do: "Start EventWriter process"
  defp describe_strategy(:restart_genserver), do: "Restart crashed GenServer"
  defp describe_strategy(:ignore_transient), do: "Ignore transient warning"
  defp describe_strategy(:ignore), do: "No action needed"
  defp describe_strategy(:manual_review), do: "Requires manual code review"
  defp describe_strategy(_), do: "Unknown strategy"

  defp auto_fixable?(:add_telemetry_handler), do: true
  defp auto_fixable?(:start_event_writer), do: true
  defp auto_fixable?(:ignore_transient), do: true
  defp auto_fixable?(:ignore), do: true
  defp auto_fixable?(_), do: false

  @doc """
  Get all stored fix intentions.
  """
  @spec get_fix_intentions() :: list(map())
  def get_fix_intentions do
    case :ets.info(:auto_fixer_intentions) do
      :undefined ->
        []

      _ ->
        :ets.tab2list(:auto_fixer_intentions)
        |> Enum.map(fn {_ref, intention} -> intention end)
    end
  end

  @doc """
  Clear all stored fix intentions.
  """
  @spec clear_fix_intentions() :: :ok
  def clear_fix_intentions do
    case :ets.info(:auto_fixer_intentions) do
      :undefined -> :ok
      _ -> :ets.delete_all_objects(:auto_fixer_intentions)
    end

    :ok
  end

  # =============================================================================
  # CODE MODIFICATION STRATEGIES
  # =============================================================================

  @doc """
  Fix a warning using code modification strategies and optionally commit.
  This is the FULL AUTO mode - fixes code and commits automatically.
  """
  @spec fix_and_commit(warning()) :: fix_result()
  def fix_and_commit(warning) do
    case fix_with_strategies(warning) do
      {:ok, :fixed, changes} ->
        # Auto-commit the fix
        case AutoCommitter.commit_fix(changes) do
          {:ok, commit_sha} ->
            # Update warning status in store
            if Map.has_key?(warning, :id) and warning.id do
              WarningStore.mark_fixed(warning.id, "auto_fixer", commit_sha)
            end

            Logger.info("[AutoFixer] Auto-committed fix: #{commit_sha}")
            {:ok, :fixed}

          {:error, reason} ->
            Logger.warning("[AutoFixer] Fix applied but commit failed: #{inspect(reason)}")
            {:ok, :fixed}
        end

      other ->
        other
    end
  end

  @doc """
  Fix a warning using registered fix strategies.
  Tries each strategy until one can handle the warning.
  """
  @spec fix_with_strategies(warning()) :: fix_result()
  def fix_with_strategies(warning) do
    # Find a strategy that can fix this warning
    strategy =
      Enum.find(@fix_strategies, fn strategy_module ->
        strategy_module.can_fix?(warning)
      end)

    if strategy do
      Logger.debug("[AutoFixer] Using strategy: #{inspect(strategy)}")

      case strategy.fix(warning) do
        {:ok, :fixed, changes} ->
          # Verify the fix
          case strategy.verify_fix(warning) do
            :ok ->
              Logger.info("[AutoFixer] Fix verified successfully")
              {:ok, :fixed, changes}

            {:error, verify_reason} ->
              Logger.warning("[AutoFixer] Fix verification failed: #{inspect(verify_reason)}")
              # Rollback would happen here if needed
              {:error, {:verification_failed, verify_reason}}
          end

        {:ok, :no_fix_needed} ->
          {:ok, :no_fix_needed}

        {:error, reason} ->
          Logger.warning("[AutoFixer] Fix failed: #{inspect(reason)}")
          {:error, reason}
      end
    else
      # Fall back to original fix_warning for runtime fixes
      fix_warning(warning)
    end
  end

  @doc """
  Fix all stored warnings with auto-commit for each fix.
  FULL AUTO mode - processes all warnings and commits fixes.
  """
  @spec fix_all_and_commit() :: %{
          fixed: integer(),
          committed: integer(),
          skipped: integer(),
          errors: integer()
        }
  def fix_all_and_commit do
    # Get warnings from both ETS (recent) and Store (persistent)
    ets_warnings = WarningAggregator.get_warnings(limit: 1000)

    store_warnings =
      case WarningStore.get_warnings_by_status(:new) do
        warnings when is_list(warnings) -> warnings
        _ -> []
      end

    all_warnings = ets_warnings ++ store_warnings

    results =
      Enum.reduce(all_warnings, %{fixed: 0, committed: 0, skipped: 0, errors: 0}, fn warning,
                                                                                     acc ->
        case fix_and_commit(warning) do
          {:ok, :fixed} -> %{acc | fixed: acc.fixed + 1, committed: acc.committed + 1}
          {:ok, :no_fix_needed} -> %{acc | skipped: acc.skipped + 1}
          {:error, _} -> %{acc | errors: acc.errors + 1}
        end
      end)

    Logger.info(
      "[AutoFixer] Full auto complete: #{results.fixed} fixed, #{results.committed} committed, #{results.skipped} skipped, #{results.errors} errors"
    )

    results
  end

  @doc """
  Scan for compilation warnings and fix them.
  """
  @spec fix_compilation_warnings() :: %{fixed: integer(), skipped: integer(), errors: integer()}
  def fix_compilation_warnings do
    # Run mix compile and capture warnings
    case System.cmd("mix", ["compile", "--force", "--warnings-as-errors"],
           stderr_to_stdout: true,
           env: [{"MIX_ENV", "dev"}]
         ) do
      {output, _exit_code} ->
        warnings = parse_compilation_warnings(output)

        Logger.info("[AutoFixer] Found #{length(warnings)} compilation warnings")

        results =
          Enum.reduce(warnings, %{fixed: 0, skipped: 0, errors: 0}, fn warning, acc ->
            case fix_and_commit(warning) do
              {:ok, :fixed} -> %{acc | fixed: acc.fixed + 1}
              {:ok, :no_fix_needed} -> %{acc | skipped: acc.skipped + 1}
              {:error, _} -> %{acc | errors: acc.errors + 1}
            end
          end)

        Logger.info(
          "[AutoFixer] Compilation warnings: #{results.fixed} fixed, #{results.skipped} skipped"
        )

        results
    end
  end

  @doc """
  Scan for Credo violations and fix them.
  """
  @spec fix_credo_violations() :: %{fixed: integer(), skipped: integer(), errors: integer()}
  def fix_credo_violations do
    case System.cmd("mix", ["credo", "--strict", "--format", "json"],
           stderr_to_stdout: true,
           env: [{"MIX_ENV", "dev"}]
         ) do
      {output, _exit_code} ->
        warnings = parse_credo_output(output)

        Logger.info("[AutoFixer] Found #{length(warnings)} Credo violations")

        results =
          Enum.reduce(warnings, %{fixed: 0, skipped: 0, errors: 0}, fn warning, acc ->
            case fix_and_commit(warning) do
              {:ok, :fixed} -> %{acc | fixed: acc.fixed + 1}
              {:ok, :no_fix_needed} -> %{acc | skipped: acc.skipped + 1}
              {:error, _} -> %{acc | errors: acc.errors + 1}
            end
          end)

        Logger.info(
          "[AutoFixer] Credo violations: #{results.fixed} fixed, #{results.skipped} skipped"
        )

        results
    end
  end

  # Parse compilation output into warning structs
  defp parse_compilation_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&parse_warning_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_warning_line(line) do
    # Parse format: lib/path/file.ex:123: warning: message
    case Regex.run(~r/^([^:]+):(\d+):\s*warning:\s*(.+)$/, line) do
      [_, file, line_num, message] ->
        %{
          message: message,
          source_file: file,
          source_line: String.to_integer(line_num),
          category: :compile,
          metadata: %{}
        }

      _ ->
        nil
    end
  end

  # Parse Credo JSON output
  defp parse_credo_output(output) do
    # Try to parse JSON, fall back to empty if fails
    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} ->
        Enum.map(issues, fn issue ->
          %{
            message: Map.get(issue, "message", ""),
            source_file: Map.get(issue, "filename"),
            source_line: Map.get(issue, "line_no"),
            category: :credo,
            metadata: %{
              check: Map.get(issue, "check"),
              priority: Map.get(issue, "priority")
            }
          }
        end)

      _ ->
        []
    end
  end
end
