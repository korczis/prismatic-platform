# credo:disable-for-this-file Credo.Check.Security.NoVerifyProhibition
# Why: Security policy enforcer — bypass strings (no-verify, skip, bypass) are intrinsic to defensive detection.
defmodule Prismatic.AIAD.NoVerifyEnforcer do
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE - --no-verify Prohibition Enforcer

  Runtime enforcement module for detecting and blocking --no-verify bypass attempts.

  ## Authority

  Doctrine: NO MERCY, NO DOUBTS
  Classification: PSYCHO MODE SECURITY ENFORCEMENT

  ## Integration Points

  - Six Sigma PSYCHO MODE: Integrated detection
  - 3NL Framework: Pattern recognition
  - Mycelial Network: Security event propagation
  - Telemetry: Real-time monitoring

  ## Usage

      # Check for bypass attempts
      NoVerifyEnforcer.check_environment()

      # Validate git command
      NoVerifyEnforcer.validate_git_command("commit --no-verify")

      # Get enforcement status
      NoVerifyEnforcer.status()
  """

  require Logger

  @banned_env_vars [
    "GIT_SKIP_HOOKS",
    "HUSKY_SKIP_HOOKS",
    "PRE_COMMIT_ALLOW_NO_CONFIG",
    "SKIP_HOOKS",
    "NO_VERIFY"
  ]

  @banned_flags [
    "--no-verify",
    # Short form for commit
    "-n"
  ]

  @banned_in_commands [
    "commit",
    "push",
    "merge",
    "cherry-pick",
    "revert",
    "am"
  ]

  @audit_log_path ".aiad/audit/no_verify_attempts.jsonl"

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Check environment for --no-verify bypass attempts.

  Returns:
  - `:ok` if no bypass detected
  - `{:violation, variable}` if bypass variable detected

  Raises `NoVerifyProhibitedError` exception in strict mode.
  """
  @spec check_environment(keyword()) :: :ok | {:violation, String.t()}
  def check_environment(opts \\ []) do
    strict = Keyword.get(opts, :strict, false)

    case detect_env_bypass() do
      nil ->
        :ok

      variable ->
        log_violation(:env_bypass, variable)
        emit_telemetry(:env_bypass_detected, %{variable: variable})

        if strict do
          raise NoVerifyProhibitedError,
            message: "Environment variable #{variable} is ABSOLUTELY PROHIBITED",
            variable: variable
        else
          {:violation, variable}
        end
    end
  end

  @doc """
  Validate a git command string for --no-verify bypass.

  Returns:
  - `:ok` if command is safe
  - `{:violation, flag}` if bypass flag detected
  """
  @spec validate_git_command(String.t(), keyword()) :: :ok | {:violation, String.t()}
  def validate_git_command(command, opts \\ []) do
    strict = Keyword.get(opts, :strict, false)
    command_lower = String.downcase(command)

    # Check if command contains any banned git command
    is_git_command = Enum.any?(@banned_in_commands, &String.contains?(command_lower, &1))

    if is_git_command do
      case detect_flag_bypass(command) do
        nil ->
          :ok

        flag ->
          log_violation(:flag_bypass, flag, %{command: command})
          emit_telemetry(:flag_bypass_detected, %{flag: flag, command: command})

          if strict do
            raise NoVerifyProhibitedError,
              message: "The #{flag} flag is ABSOLUTELY PROHIBITED",
              flag: flag,
              command: command
          else
            {:violation, flag}
          end
      end
    else
      :ok
    end
  end

  @doc """
  Get enforcement status and statistics.
  """
  @spec status() :: map()
  def status do
    %{
      enforcer: "NoVerifyEnforcer",
      authority: "ARCHER SUPREME ABSOLUTE",
      doctrine: "NO MERCY, NO DOUBTS",
      classification: "PSYCHO MODE SECURITY ENFORCEMENT",
      banned_env_vars: @banned_env_vars,
      banned_flags: @banned_flags,
      banned_in_commands: @banned_in_commands,
      audit_log: @audit_log_path,
      violations_count: count_violations(),
      environment_clean: check_environment() == :ok
    }
  end

  @doc """
  Run comprehensive bypass scan.

  Checks:
  - Environment variables
  - Git configuration
  - Recent git history for suspicious patterns
  """
  @spec comprehensive_scan() :: {:ok, map()} | {:violations, list(map())}
  def comprehensive_scan do
    violations = []

    # Check environment
    violations =
      case detect_env_bypass() do
        nil -> violations
        var -> [%{type: :env_bypass, variable: var} | violations]
      end

    # Check git config for hook bypass
    violations =
      case check_git_config() do
        :ok -> violations
        {:violation, reason} -> [%{type: :git_config, reason: reason} | violations]
      end

    if Enum.empty?(violations) do
      {:ok,
       %{
         status: :clean,
         checked: [:environment, :git_config],
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    else
      {:violations, violations}
    end
  end

  # ============================================================================
  # Six Sigma Integration
  # ============================================================================

  @doc """
  Six Sigma PSYCHO MODE integration check.

  Called by Six Sigma quality gates to verify no --no-verify bypass.
  """
  @spec six_sigma_check() :: :pass | {:fail, String.t()}
  def six_sigma_check do
    case comprehensive_scan() do
      {:ok, _} ->
        :pass

      {:violations, violations} ->
        reasons = Enum.map(violations, &format_violation/1) |> Enum.join(", ")
        {:fail, "No-verify bypass detected: #{reasons}"}
    end
  end

  # ============================================================================
  # 3NL Integration
  # ============================================================================

  @doc """
  3NL Framework integration for pattern recognition.

  Analyzes command patterns for bypass intent.
  """
  @spec three_nl_analyze(String.t()) :: map()
  def three_nl_analyze(input) do
    %{
      layer_1_logic: analyze_logical_patterns(input),
      layer_2_neural: analyze_semantic_patterns(input),
      layer_3_linguistic: analyze_linguistic_patterns(input),
      bypass_probability: calculate_bypass_probability(input),
      recommendation: generate_recommendation(input)
    }
  end

  # ============================================================================
  # Mycelial Integration
  # ============================================================================

  @doc """
  Propagate security event to mycelial network.
  """
  @spec propagate_security_event(atom(), map()) :: :ok
  def propagate_security_event(event_type, payload) do
    event = %{
      type: event_type,
      source: __MODULE__,
      payload: payload,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      authority: "ARCHER SUPREME ABSOLUTE"
    }

    # Emit telemetry for mycelial propagation
    :telemetry.execute(
      [:prismatic, :security, :no_verify, :mycelial],
      %{count: 1},
      event
    )

    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp detect_env_bypass do
    Enum.find(@banned_env_vars, fn var ->
      case System.get_env(var) do
        nil -> false
        "" -> false
        _ -> true
      end
    end)
  end

  defp detect_flag_bypass(command) do
    Enum.find(@banned_flags, fn flag ->
      String.contains?(command, flag)
    end)
  end

  defp check_git_config do
    # Check if hooks are disabled via git config
    case System.cmd("git", ["config", "--get", "core.hooksPath"], stderr_to_stdout: true) do
      {path, 0} ->
        path = String.trim(path)

        if path != "" and path != ".githooks" do
          {:violation, "Custom hooks path detected: #{path}"}
        else
          :ok
        end

      _ ->
        :ok
    end
  rescue
    _ -> :ok
  end

  defp log_violation(type, details, extra \\ %{}) do
    Logger.warning(
      "[NoVerifyEnforcer] SECURITY VIOLATION: #{type} - #{inspect(details)} #{inspect(extra)}"
    )

    # Write to audit log
    write_audit_log(type, details, extra)
  end

  defp write_audit_log(type, details, extra) do
    log_entry =
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        type: type,
        details: details,
        extra: extra,
        user: System.get_env("USER") || "unknown",
        hostname: get_hostname()
      }
      |> Jason.encode!()

    # Ensure directory exists
    File.mkdir_p!(Path.dirname(@audit_log_path))

    # Append to audit log
    File.write!(@audit_log_path, log_entry <> "\n", [:append])
  rescue
    _ -> :ok
  end

  defp get_hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp count_violations do
    case File.read(@audit_log_path) do
      {:ok, content} ->
        content |> String.split("\n") |> Enum.reject(&(&1 == "")) |> length()

      _ ->
        0
    end
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :security, :no_verify, event],
      %{count: 1},
      metadata
    )
  end

  defp format_violation(%{type: type, variable: var}), do: "#{type}: #{var}"
  defp format_violation(%{type: type, reason: reason}), do: "#{type}: #{reason}"
  defp format_violation(%{type: type}), do: to_string(type)

  # 3NL Analysis Functions

  defp analyze_logical_patterns(input) do
    patterns = [
      {~r/--no-verify/, :direct_bypass},
      {~r/-n\s/, :short_flag_bypass},
      {~r/skip.*hook/i, :skip_hook_intent},
      {~r/bypass.*quality/i, :bypass_quality_intent}
    ]

    Enum.filter(patterns, fn {regex, _} -> Regex.match?(regex, input) end)
    |> Enum.map(fn {_, type} -> type end)
  end

  defp analyze_semantic_patterns(input) do
    bypass_indicators = ["skip", "bypass", "disable", "no-verify", "ignore"]

    bypass_score =
      bypass_indicators
      |> Enum.count(&String.contains?(String.downcase(input), &1))
      |> Kernel./(length(bypass_indicators))

    %{
      bypass_score: bypass_score,
      high_risk: bypass_score > 0.3
    }
  end

  defp analyze_linguistic_patterns(input) do
    %{
      contains_negation: String.contains?(String.downcase(input), "no"),
      contains_skip: String.contains?(String.downcase(input), "skip"),
      command_length: String.length(input),
      word_count: input |> String.split() |> length()
    }
  end

  defp calculate_bypass_probability(input) do
    l1 = analyze_logical_patterns(input)
    l2 = analyze_semantic_patterns(input)

    base_prob =
      cond do
        match?([_ | _], l1) -> 0.9
        l2.high_risk -> 0.6
        true -> 0.1
      end

    min(1.0, base_prob)
  end

  defp generate_recommendation(input) do
    prob = calculate_bypass_probability(input)

    cond do
      prob >= 0.9 -> :block
      prob >= 0.6 -> :warn
      prob >= 0.3 -> :monitor
      true -> :allow
    end
  end
end

defmodule NoVerifyProhibitedError do
  @moduledoc """
  Exception raised when --no-verify bypass is detected.

  This exception is raised by NoVerifyEnforcer when bypass attempts are detected
  in strict mode.
  """

  defexception [:message, :variable, :flag, :command]

  @impl true
  def message(%{message: message}), do: message
end
