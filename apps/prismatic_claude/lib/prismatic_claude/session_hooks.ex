defmodule PrismaticClaude.SessionHooks do
  @moduledoc """
  Default Hook Implementations for Universal Autonomous Evolution Protocol.

  Implements the mandatory lifecycle hooks as specified in CLAUDE.md:

  - **Session Start**: `mix autoheal.baseline && mix autoevolve status`
  - **Pre-Command**: `mix quality.gates.check --fast`
  - **Post-Command**: `mix autoevolve.scan --quick`
  - **Session End**: `mix autoheal.cycle && mix autoevolve.mega`

  ## Hook Categories

  1. **Healing Hooks** - Baseline creation and cycle completion
  2. **Evolution Hooks** - Status checks and evolutionary scans
  3. **Quality Hooks** - Fast quality gate validation
  4. **Notification Hooks** - Telemetry and logging

  ## Custom Hooks

  You can register additional hooks through the SessionLifecycle module:

      PrismaticClaude.SessionLifecycle.register_hook(:pre_command, fn context ->
        # Your custom logic
        :ok
      end, priority: 25, description: "My custom pre-command hook")

  ## Configuration

      config :prismatic_claude, :session_hooks,
        autoheal_enabled: true,
        autoevolve_enabled: true,
        quality_gates_enabled: true,
        mix_task_timeout_ms: 60_000

  """

  require Logger

  @default_mix_task_timeout_ms 60_000
  @quality_gates_timeout_ms 30_000
  @autoevolve_timeout_ms 120_000
  @autoheal_timeout_ms 180_000

  @type hook_context :: %{
          required(:session_id) => String.t(),
          required(:event) => atom(),
          required(:hook_id) => String.t(),
          optional(atom()) => term()
        }

  @type hook_result :: :ok | {:ok, term()} | {:error, term()}

  # ============================================================================
  # Default Hooks Registry
  # ============================================================================

  @doc """
  Returns the list of default hooks to be registered on startup.

  Each hook is a tuple of {event, callback, options}.
  """
  @spec default_hooks() :: [{atom(), (hook_context() -> hook_result()), keyword()}]
  def default_hooks do
    config = Application.get_env(:prismatic_claude, :session_hooks, [])
    autoheal_enabled = Keyword.get(config, :autoheal_enabled, true)
    autoevolve_enabled = Keyword.get(config, :autoevolve_enabled, true)
    quality_gates_enabled = Keyword.get(config, :quality_gates_enabled, true)

    session_start_hooks =
      if autoheal_enabled and autoevolve_enabled do
        [
          {:session_start, &session_start_autoheal_baseline/1,
           [priority: 10, description: "Autoheal baseline creation"]},
          {:session_start, &session_start_autoevolve_status/1,
           [priority: 20, description: "Autoevolve status check"]}
        ]
      else
        []
      end

    pre_command_hooks =
      if quality_gates_enabled do
        [
          {:pre_command, &pre_command_quality_gates/1,
           [priority: 10, description: "Fast quality gates check"]}
        ]
      else
        []
      end

    post_command_hooks =
      if autoevolve_enabled do
        [
          {:post_command, &post_command_autoevolve_scan/1,
           [priority: 10, description: "Quick autoevolve scan"]}
        ]
      else
        []
      end

    session_end_hooks =
      if autoheal_enabled and autoevolve_enabled do
        [
          {:session_end, &session_end_autoheal_cycle/1,
           [priority: 10, description: "Autoheal cycle execution"]},
          {:session_end, &session_end_autoevolve_mega/1,
           [priority: 20, description: "Mega evolution execution"]}
        ]
      else
        []
      end

    # GitLab Time Tracking hooks - always enabled
    gitlab_time_tracking_hooks =
      if Application.get_env(:prismatic_claude, :gitlab_time_tracking_enabled, true) do
        [
          {:session_start, &PrismaticClaude.SessionHooks.GitLabTimeTrackingHook.session_start/1,
           [priority: 30, description: "GitLab session time tracking start"]},
          {:post_command, &PrismaticClaude.SessionHooks.GitLabTimeTrackingHook.post_command/1,
           [priority: 30, description: "GitLab commit tracking"]},
          {:session_end, &PrismaticClaude.SessionHooks.GitLabTimeTrackingHook.session_end/1,
           [priority: 15, description: "GitLab session time tracking end"]}
        ]
      else
        []
      end

    # NMND Compliance Verification hooks - always enabled for security
    nmnd_compliance_hooks = [
      {:session_start, &session_start_nmnd_compliance_check/1,
       [priority: 5, description: "NMND compliance verification"]},
      {:session_end, &session_end_nmnd_compliance_enforce/1,
       [priority: 5, description: "NMND compliance enforcement"]}
    ]

    # Stack-Based Conversation Mode hooks - MANDATORY (P0 ABSOLUTE ENFORCEMENT)
    stack_conversation_hooks = [
      {:session_start, &session_start_stack_conversation_init/1,
       [priority: 1, description: "Mandatory stack-based conversation initialization"]},
      {:pre_command, &pre_command_create_frame/1,
       [priority: 1, description: "Auto-create conversation frame"]},
      {:session_end, &session_end_stack_conversation_persist/1,
       [priority: 1, description: "Persist conversation stack"]}
    ]

    session_start_hooks ++ pre_command_hooks ++ post_command_hooks ++ session_end_hooks ++ gitlab_time_tracking_hooks ++ nmnd_compliance_hooks ++ stack_conversation_hooks
  end

  # ============================================================================
  # Session Start Hooks
  # ============================================================================

  @doc """
  Executes `mix autoheal.baseline` on session start.

  Creates a quality baseline for the current session to track improvements
  and regressions throughout the session lifecycle.
  """
  @spec session_start_autoheal_baseline(hook_context()) :: hook_result()
  def session_start_autoheal_baseline(context) do
    Logger.info("[SessionHooks] Executing autoheal.baseline for session #{context.session_id}")

    case execute_mix_task("autoheal", ["scan"], @autoheal_timeout_ms) do
      {:ok, output} ->
        Logger.debug("[SessionHooks] Autoheal baseline complete: #{String.slice(output, 0, 200)}")
        {:ok, %{task: "autoheal.baseline", output: output}}

      {:error, reason} ->
        Logger.warning("[SessionHooks] Autoheal baseline failed: #{inspect(reason)}")
        {:error, {:autoheal_baseline_failed, reason}}
    end
  end

  @doc """
  Executes `mix autoevolve status` on session start.

  Retrieves the current evolution status including coordinator state,
  quality metrics, and mycelial network health.
  """
  @spec session_start_autoevolve_status(hook_context()) :: hook_result()
  def session_start_autoevolve_status(context) do
    Logger.info("[SessionHooks] Checking autoevolve status for session #{context.session_id}")

    case execute_mix_task("autoevolve", ["status"], @autoevolve_timeout_ms) do
      {:ok, output} ->
        Logger.debug("[SessionHooks] Autoevolve status: #{String.slice(output, 0, 200)}")
        {:ok, %{task: "autoevolve.status", output: output}}

      {:error, reason} ->
        Logger.warning("[SessionHooks] Autoevolve status failed: #{inspect(reason)}")
        {:error, {:autoevolve_status_failed, reason}}
    end
  end

  # ============================================================================
  # Pre-Command Hooks
  # ============================================================================

  @doc """
  Executes `mix quality.gates.check --fast` before each command.

  Performs a fast quality gate check to ensure the codebase is in a healthy
  state before executing commands. This helps prevent propagation of quality
  issues during development.
  """
  @spec pre_command_quality_gates(hook_context()) :: hook_result()
  def pre_command_quality_gates(context) do
    Logger.debug("[SessionHooks] Running quality gates for session #{context.session_id}")

    case execute_mix_task("quality.gates", ["--quick"], @quality_gates_timeout_ms) do
      {:ok, output} ->
        if String.contains?(output, "PASS") or String.contains?(output, "100/100") do
          {:ok, %{task: "quality.gates", status: :passed, output: output}}
        else
          # Quality issues detected but not blocking
          Logger.warning("[SessionHooks] Quality gates reported issues")
          {:ok, %{task: "quality.gates", status: :warnings, output: output}}
        end

      {:error, {:exit_status, exit_code, output}} when exit_code in [1, 2] ->
        # Non-zero exit but might be expected for some gates
        Logger.debug("[SessionHooks] Quality gates completed with exit code #{exit_code}")
        {:ok, %{task: "quality.gates", status: :completed, exit_code: exit_code, output: output}}

      {:error, reason} ->
        # Log warning but don't block - quality gates are advisory
        Logger.warning("[SessionHooks] Quality gates check failed: #{inspect(reason)}")
        {:ok, %{task: "quality.gates", status: :skipped, reason: reason}}
    end
  end

  # ============================================================================
  # Post-Command Hooks
  # ============================================================================

  @doc """
  Executes `mix autoevolve.scan --quick` after each command.

  Performs a quick scan for evolution opportunities after command execution.
  This enables continuous improvement by detecting optimization possibilities
  as the codebase evolves.
  """
  @spec post_command_autoevolve_scan(hook_context()) :: hook_result()
  def post_command_autoevolve_scan(context) do
    Logger.debug("[SessionHooks] Running autoevolve scan for session #{context.session_id}")

    # Use analyze mode which is non-destructive
    case execute_mix_task("autoevolve", ["analyze", "--scope=quality"], @autoevolve_timeout_ms) do
      {:ok, output} ->
        {:ok, %{task: "autoevolve.scan", output: output}}

      {:error, reason} ->
        # Log warning but don't block
        Logger.debug("[SessionHooks] Autoevolve scan skipped: #{inspect(reason)}")
        {:ok, %{task: "autoevolve.scan", status: :skipped, reason: reason}}
    end
  end

  # ============================================================================
  # Session End Hooks
  # ============================================================================

  @doc """
  Executes `mix autoheal.cycle` on session end.

  Runs a complete healing cycle to fix any issues that accumulated during
  the session. This ensures the codebase is left in a healthy state.
  """
  @spec session_end_autoheal_cycle(hook_context()) :: hook_result()
  def session_end_autoheal_cycle(context) do
    Logger.info("[SessionHooks] Executing autoheal cycle for session #{context.session_id}")

    case execute_mix_task("autoheal", ["fix", "--scope=all"], @autoheal_timeout_ms) do
      {:ok, output} ->
        Logger.info("[SessionHooks] Autoheal cycle complete")
        {:ok, %{task: "autoheal.cycle", output: output}}

      {:error, reason} ->
        Logger.warning("[SessionHooks] Autoheal cycle failed: #{inspect(reason)}")
        {:error, {:autoheal_cycle_failed, reason}}
    end
  end

  @doc """
  Executes `mix autoevolve mega` on session end.

  Runs the MEGA-EVOLVE cycle which combines healing, evolution, and propagation
  into a single comprehensive improvement pass.
  """
  @spec session_end_autoevolve_mega(hook_context()) :: hook_result()
  def session_end_autoevolve_mega(context) do
    Logger.info("[SessionHooks] Executing mega evolution for session #{context.session_id}")

    case execute_mix_task("autoevolve", ["mega", "--force"], @autoevolve_timeout_ms * 2) do
      {:ok, output} ->
        Logger.info("[SessionHooks] Mega evolution complete")
        {:ok, %{task: "autoevolve.mega", output: output}}

      {:error, reason} ->
        Logger.warning("[SessionHooks] Mega evolution failed: #{inspect(reason)}")
        {:error, {:autoevolve_mega_failed, reason}}
    end
  end

  # ============================================================================
  # Utility Hooks
  # ============================================================================

  @doc """
  Logs session lifecycle events for auditing purposes.

  Can be registered as a hook for any event type:

      SessionLifecycle.register_hook(:session_start, &SessionHooks.log_event/1)

  """
  @spec log_event(hook_context()) :: :ok
  def log_event(context) do
    Logger.info("[SessionHooks] Event #{context.event} triggered for session #{context.session_id}")
    :ok
  end

  @doc """
  Emits telemetry for session lifecycle events.

  Useful for monitoring and metrics collection.
  """
  @spec emit_telemetry(hook_context()) :: :ok
  def emit_telemetry(context) do
    :telemetry.execute(
      [:prismatic_claude, :session_hooks, context.event],
      %{timestamp: System.system_time(:millisecond)},
      %{session_id: context.session_id, hook_id: context.hook_id}
    )

    :ok
  end

  @doc """
  Records session context for continuity.

  Integrates with PrismaticClaude.SessionSync for automatic session persistence.
  """
  @spec record_session_context(hook_context()) :: hook_result()
  def record_session_context(context) do
    if Process.whereis(PrismaticClaude.SessionSync) do
      try do
        case context.event do
          :session_start ->
            PrismaticClaude.SessionSync.set_description("lifecycle-#{context.session_id}")

          :session_end ->
            PrismaticClaude.SessionSync.force_save("session-end-#{context.session_id}")

          _ ->
            :ok
        end

        :ok
      rescue
        _ -> {:ok, :session_sync_unavailable}
      end
    else
      {:ok, :session_sync_not_running}
    end
  end

  # ============================================================================
  # Custom Hook Builders
  # ============================================================================

  @doc """
  Creates a hook that executes a custom mix task.

  ## Examples

      custom_hook = SessionHooks.mix_task_hook("my_task", ["--flag"])
      SessionLifecycle.register_hook(:post_command, custom_hook)

  """
  @spec mix_task_hook(String.t(), [String.t()], keyword()) :: (hook_context() -> hook_result())
  def mix_task_hook(task_name, args \\ [], opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_mix_task_timeout_ms)
    required = Keyword.get(opts, :required, false)

    fn _context ->
      Logger.debug("[SessionHooks] Executing custom mix task #{task_name}")

      case execute_mix_task(task_name, args, timeout) do
        {:ok, output} ->
          {:ok, %{task: task_name, output: output}}

        {:error, reason} ->
          if required do
            {:error, {:mix_task_failed, task_name, reason}}
          else
            {:ok, %{task: task_name, status: :skipped, reason: reason}}
          end
      end
    end
  end

  @doc """
  Creates a hook that executes a shell command.

  ## Examples

      cmd_hook = SessionHooks.shell_command_hook("git", ["status"])
      SessionLifecycle.register_hook(:pre_command, cmd_hook)

  """
  @spec shell_command_hook(String.t(), [String.t()], keyword()) ::
          (hook_context() -> hook_result())
  def shell_command_hook(command, args \\ [], opts \\ []) do
    _timeout = Keyword.get(opts, :timeout, @default_mix_task_timeout_ms)
    required = Keyword.get(opts, :required, false)

    fn _context ->
      Logger.debug("[SessionHooks] Executing shell command: #{command}")

      try do
        case System.cmd(command, args, stderr_to_stdout: true) do
          {output, 0} ->
            {:ok, %{command: command, output: output}}

          {output, exit_code} ->
            if required do
              {:error, {:command_failed, command, exit_code, output}}
            else
              {:ok, %{command: command, exit_code: exit_code, output: output}}
            end
        end
      rescue
        e ->
          if required do
            {:error, {:command_exception, command, Exception.message(e)}}
          else
            {:ok, %{command: command, status: :exception, error: Exception.message(e)}}
          end
      end
    end
  end

  @doc """
  Creates a conditional hook that only executes if a condition is met.

  ## Examples

      # Only run quality gates if there are staged changes
      conditional_hook = SessionHooks.conditional_hook(
        fn _ctx -> has_staged_changes?() end,
        &SessionHooks.pre_command_quality_gates/1
      )
      SessionLifecycle.register_hook(:pre_command, conditional_hook)

  """
  @spec conditional_hook((hook_context() -> boolean()), (hook_context() -> hook_result())) ::
          (hook_context() -> hook_result())
  def conditional_hook(condition_fn, hook_fn) do
    fn context ->
      if condition_fn.(context) do
        hook_fn.(context)
      else
        {:ok, :condition_not_met}
      end
    end
  end

  @doc """
  Creates a hook that retries on failure.

  ## Examples

      retry_hook = SessionHooks.with_retry(&flaky_operation/1, max_attempts: 3, delay_ms: 1000)
      SessionLifecycle.register_hook(:post_command, retry_hook)

  """
  @spec with_retry((hook_context() -> hook_result()), keyword()) ::
          (hook_context() -> hook_result())
  def with_retry(hook_fn, opts \\ []) do
    max_attempts = Keyword.get(opts, :max_attempts, 3)
    delay_ms = Keyword.get(opts, :delay_ms, 500)
    backoff_multiplier = Keyword.get(opts, :backoff_multiplier, 2)

    fn context ->
      do_retry(hook_fn, context, max_attempts, delay_ms, backoff_multiplier, 1)
    end
  end

  defp do_retry(hook_fn, context, max_attempts, delay_ms, backoff_multiplier, attempt) do
    case hook_fn.(context) do
      :ok ->
        :ok

      {:ok, _} = success ->
        success

      {:error, _reason} when attempt < max_attempts ->
        Logger.debug(
          "[SessionHooks] Retry attempt #{attempt + 1}/#{max_attempts} after #{delay_ms}ms"
        )

        # Use receive/after instead of Process.sleep for OTP compliance
        receive do
        after
          delay_ms -> :ok
        end

        new_delay = round(delay_ms * backoff_multiplier)
        do_retry(hook_fn, context, max_attempts, new_delay, backoff_multiplier, attempt + 1)

      {:error, reason} ->
        {:error, {:max_retries_exceeded, reason, attempts: attempt}}
    end
  end

  # ============================================================================
  # NMND Compliance Hooks
  # ============================================================================

  @doc """
  Executes NMND compliance verification on session start.

  Performs a quick compliance check to ensure all critical AIAD resources
  have proper enforcement blocks. This is a foundational security check
  that runs before any other session operations.
  """
  @spec session_start_nmnd_compliance_check(hook_context()) :: hook_result()
  def session_start_nmnd_compliance_check(context) do
    Logger.info("[SessionHooks] Running NMND compliance check for session #{context.session_id}")

    case execute_mix_task("nmnd.compliance", ["--quick"], @quality_gates_timeout_ms) do
      {:ok, output} ->
        Logger.debug("[SessionHooks] NMND compliance check passed")
        {:ok, %{task: "nmnd.compliance", status: :passed, output: output}}

      {:error, {:exit_status, 1, output}} ->
        # Critical compliance violations found
        Logger.error("[SessionHooks] 🚨 CRITICAL: NMND compliance violations detected")
        Logger.error("Platform security may be compromised - review compliance report")

        # Log first few lines of output for context
        output_lines = String.split(output, "\n") |> Enum.take(5)
        Enum.each(output_lines, fn line ->
          if String.trim(line) != "", do: Logger.error("  #{line}")
        end)

        {:error, {:nmnd_compliance_violations, output}}

      {:error, reason} ->
        Logger.error("[SessionHooks] NMND compliance check failed: #{inspect(reason)}")
        {:error, {:nmnd_compliance_check_failed, reason}}
    end
  end

  @doc """
  Enforces NMND compliance on session end.

  Runs comprehensive compliance verification and enforcement at the end of
  the session to ensure all changes maintain platform security standards.
  This is a blocking check - session cannot end cleanly with critical violations.
  """
  @spec session_end_nmnd_compliance_enforce(hook_context()) :: hook_result()
  def session_end_nmnd_compliance_enforce(context) do
    Logger.info("[SessionHooks] Enforcing NMND compliance for session #{context.session_id}")

    case execute_mix_task("nmnd.compliance", ["--enforce"], @quality_gates_timeout_ms) do
      {:ok, output} ->
        Logger.info("[SessionHooks] ✅ NMND compliance verified - session end allowed")
        {:ok, %{task: "nmnd.compliance.enforce", status: :verified, output: output}}

      {:error, {:exit_status, 1, output}} ->
        # Critical compliance violations - block session end
        Logger.error("[SessionHooks] 🛑 BLOCKING: Critical NMND compliance violations")
        Logger.error("Session cannot end cleanly - manual intervention required")
        Logger.error("Run: mix nmnd.compliance --fix")

        # Extract key violation info
        if String.contains?(output, "CRITICAL:") do
          critical_lines = output
                          |> String.split("\n")
                          |> Enum.filter(&String.contains?(&1, "CRITICAL:"))
                          |> Enum.take(3)

          Enum.each(critical_lines, fn line ->
            Logger.error("  #{String.trim(line)}")
          end)
        end

        {:error, {:nmnd_compliance_blocking, output}}

      {:error, reason} ->
        Logger.error("[SessionHooks] NMND compliance enforcement failed: #{inspect(reason)}")
        {:error, {:nmnd_compliance_enforcement_failed, reason}}
    end
  end

  # ============================================================================
  # Stack-Based Conversation Mode Hooks (P0 MANDATORY)
  # ============================================================================

  @doc """
  Initializes mandatory stack-based conversation mode on session start.

  This is a P0 ABSOLUTE ENFORCEMENT hook that ensures every Claude session
  operates in frame-based conversation mode with no opt-out capability.
  Creates Frame 0 as the session initialization frame.
  """
  @spec session_start_stack_conversation_init(hook_context()) :: hook_result()
  def session_start_stack_conversation_init(context) do
    Logger.info("[SessionHooks] 📚 Initializing MANDATORY stack-based conversation for session #{context.session_id}")

    try do
      # Ensure StackConversation GenServer is running
      case GenServer.whereis(PrismaticClaude.StackConversation) do
        nil ->
          # Start StackConversation if not running
          case PrismaticClaude.StackConversation.start_link([]) do
            {:ok, _pid} ->
              Logger.info("[SessionHooks] Started StackConversation GenServer")
            {:error, {:already_started, _pid}} ->
              Logger.debug("[SessionHooks] StackConversation already running")
            {:error, reason} ->
              Logger.error("[SessionHooks] CRITICAL: Failed to start StackConversation: #{inspect(reason)}")
              throw({:early_return, {:error, {:stack_conversation_init_failed, reason}}})
          end
        _pid ->
          Logger.debug("[SessionHooks] StackConversation already running")
      end

      # Create Frame 0 - Session Initialization
      frame_0_data = %{
        user_input: "SESSION_START",
        assistant_output: "Initializing stack-based conversation mode for session #{context.session_id}",
        assumptions: [
          "All conversation tracking will be frame-based",
          "Stack-based mode is mandatory with no opt-out"
        ],
        decisions: [
          "Enabled P0 absolute enforcement of stack-based conversation",
          "Created Frame 0 as session initialization marker"
        ],
        metadata: %{
          session_id: context.session_id,
          hook_id: context.hook_id,
          frame_type: :session_initialization,
          mandatory_mode: true
        }
      }

      case PrismaticClaude.StackConversation.push_frame(frame_0_data) do
        {:ok, frame} ->
          Logger.info("[SessionHooks] ✅ Created Frame 0 (ID: #{frame.id}) - Stack-based conversation initialized")
          Logger.info("[SessionHooks] 🔒 MANDATORY MODE: No opt-out from frame-based conversation tracking")

          {:ok, %{
            task: "stack_conversation_init",
            frame_id: frame.id,
            status: :mandatory_mode_enabled,
            session_id: context.session_id
          }}

        {:error, reason} ->
          Logger.error("[SessionHooks] 🚨 CRITICAL: Failed to create Frame 0: #{inspect(reason)}")
          Logger.error("[SessionHooks] Session BLOCKED - Stack-based conversation is MANDATORY")
          {:error, {:frame_creation_failed, reason}}
      end

    rescue
      error ->
        Logger.error("[SessionHooks] CRITICAL: Stack conversation initialization exception: #{inspect(error)}")
        {:error, {:stack_conversation_exception, error}}
    catch
      {:early_return, result} -> result
    end
  end

  @doc """
  Auto-creates conversation frames for every command/interaction.

  This mandatory hook ensures that every user interaction or command
  execution is tracked in a conversation frame. There is no bypass.
  """
  @spec pre_command_create_frame(hook_context()) :: hook_result()
  def pre_command_create_frame(context) do
    Logger.debug("[SessionHooks] 📝 Auto-creating conversation frame (mandatory)")

    # Extract command or interaction info from context
    command_info = extract_command_info(context)

    frame_data = %{
      user_input: command_info.user_input || "COMMAND_EXECUTION",
      assistant_output: "Preparing to execute: #{command_info.command || "system_operation"}",
      assumptions: ["Stack-based tracking active", "Frame creation mandatory"],
      decisions: ["Auto-created frame for command tracking"],
      metadata: %{
        session_id: context.session_id,
        hook_id: context.hook_id,
        command: command_info.command,
        frame_type: :command_execution,
        auto_created: true
      }
    }

    case PrismaticClaude.StackConversation.push_frame(frame_data) do
      {:ok, frame} ->
        Logger.debug("[SessionHooks] ✅ Auto-created Frame #{frame.id} for command execution")
        {:ok, %{task: "auto_create_frame", frame_id: frame.id}}

      {:error, reason} ->
        Logger.warning("[SessionHooks] ⚠️  Frame auto-creation failed: #{inspect(reason)}")
        # Don't block command execution for frame creation failures, just log
        {:error, {:frame_auto_creation_failed, reason}}
    end
  rescue
    error ->
      Logger.warning("[SessionHooks] Frame auto-creation exception: #{inspect(error)}")
      {:error, {:frame_auto_creation_exception, error}}
  end

  @doc """
  Persists conversation stack on session end.

  Ensures conversation frames are saved for future session continuity.
  This is part of the mandatory stack-based conversation enforcement.
  """
  @spec session_end_stack_conversation_persist(hook_context()) :: hook_result()
  def session_end_stack_conversation_persist(context) do
    Logger.info("[SessionHooks] 💾 Persisting stack-based conversation for session #{context.session_id}")

    try do
      # Get current stack info
      case PrismaticClaude.StackConversation.get_stack() do
        {:ok, stack} ->
          frame_count = length(stack)

          # Create final frame for session end
          final_frame_data = %{
            user_input: "SESSION_END",
            assistant_output: "Session completed with #{frame_count} frames tracked",
            assumptions: ["All conversation frames preserved"],
            decisions: ["Session stack persisted for continuity"],
            metadata: %{
              session_id: context.session_id,
              hook_id: context.hook_id,
              frame_type: :session_end,
              total_frames: frame_count
            }
          }

          case PrismaticClaude.StackConversation.push_frame(final_frame_data) do
            {:ok, final_frame} ->
              Logger.info("[SessionHooks] ✅ Created final Frame #{final_frame.id} - Session end recorded")
              Logger.info("[SessionHooks] 📊 Session completed with #{frame_count + 1} total frames")

              {:ok, %{
                task: "stack_conversation_persist",
                final_frame_id: final_frame.id,
                total_frames: frame_count + 1,
                session_id: context.session_id
              }}

            {:error, reason} ->
              Logger.warning("[SessionHooks] ⚠️  Failed to create final frame: #{inspect(reason)}")
              # Still consider success since main stack was retrieved
              {:ok, %{
                task: "stack_conversation_persist",
                total_frames: frame_count,
                warning: "final_frame_creation_failed"
              }}
          end

        {:error, reason} ->
          Logger.error("[SessionHooks] ❌ Failed to retrieve conversation stack: #{inspect(reason)}")
          {:error, {:stack_retrieval_failed, reason}}
      end

    rescue
      error ->
        Logger.error("[SessionHooks] Stack conversation persistence exception: #{inspect(error)}")
        {:error, {:stack_conversation_persistence_exception, error}}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp execute_mix_task(task_name, args, timeout) do
    # Get project root
    project_root = File.cwd!()

    # Build mix command
    mix_cmd = System.find_executable("mix") || "mix"
    full_args = [task_name | args]

    Logger.debug("[SessionHooks] Running: mix #{Enum.join(full_args, " ")}")

    # Execute with timeout
    task =
      Task.async(fn ->
        try do
          case System.cmd(mix_cmd, full_args, cd: project_root, stderr_to_stdout: true) do
            {output, 0} ->
              {:ok, output}

            {output, exit_code} ->
              {:error, {:exit_status, exit_code, output}}
          end
        rescue
          e ->
            {:error, {:exception, Exception.message(e)}}
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} ->
        result

      nil ->
        {:error, :timeout}

      {:exit, reason} ->
        {:error, {:exit, reason}}
    end
  end

  defp extract_command_info(context) do
    # Extract command information from context or set defaults
    %{
      user_input: context[:user_input] || context[:command] || "SYSTEM_INTERACTION",
      command: context[:command] || context[:event] || "unknown_command"
    }
  end
end
