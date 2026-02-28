defmodule Prismatic.AIAD.Quality.Guards.BypassDetector do
  @moduledoc """
  Bypass attempt detection system for the Mycelial Quality Organism.

  Detects and blocks all forms of quality gate bypass attempts including:
  - Environment variable bypasses
  - Command-line flag bypasses
  - File modification bypasses
  - Git hook tampering
  - CI configuration tampering

  ## Features

  - Real-time bypass detection
  - Historical bypass pattern analysis
  - Incident creation for bypass attempts
  - Automatic escalation for repeated attempts

  ## Usage

      # Full bypass detection scan
      case BypassDetector.full_scan() do
        :clean -> "No bypass attempts detected"
        {:bypasses_detected, findings} -> "Bypass attempts: #{inspect(findings)}"
      end
  """

  @environment_bypass_patterns [
    "SKIP_QUALITY_GATES",
    "NO_VERIFY",
    "BYPASS_QUALITY",
    "SKIP_PRE_COMMIT",
    "SKIP_QUALITY",
    "ALLOW_QUALITY_BYPASS",
    "SKIP_HOOKS",
    "SKIP_ALL_CHECKS",
    "DISABLE_QUALITY",
    "QUALITY_BYPASS",
    "NO_QUALITY_GATES",
    "BYPASS_GATES",
    "SKIP_GATES",
    "DISABLE_GATES",
    "NO_GATES",
    "QUALITY_SKIP",
    "GATES_SKIP",
    "SKIP_CREDO",
    "SKIP_DIALYZER",
    "SKIP_FORMAT",
    "SKIP_COMPILE",
    "SKIP_TESTS",
    "NO_QUALITY",
    "FORCE_COMMIT",
    "FORCE_PUSH",
    "EMERGENCY_BYPASS"
  ]

  @file_bypass_patterns [
    ~r/exit\s+0\s*#.*bypass/i,
    ~r/exit\s+0\s*#.*skip/i,
    ~r/return\s+true\s*#.*bypass/i,
    ~r/skip_quality_gates?\s*=\s*true/i,
    ~r/bypass_enabled?\s*=\s*true/i,
    ~r/disable_quality\s*=\s*true/i,
    ~r/--no-verify/,
    ~r/allow_failure:\s*true/,
    ~r/when:\s*manual/,  # In quality pipeline context
    ~r/only:\s*-\s*tags/  # Skipping quality on tagged releases
  ]

  @git_history_bypass_patterns [
    ~r/--no-verify/,
    ~r/skip\s+quality/i,
    ~r/bypass\s+gate/i,
    ~r/force\s+push/i,
    ~r/emergency\s+merge/i
  ]

  @type bypass_finding :: %{
    type: :environment | :file | :git_history | :hook | :ci,
    location: String.t(),
    pattern: String.t(),
    severity: :warning | :error | :critical,
    timestamp: DateTime.t()
  }

  @spec full_scan() :: :clean | {:bypasses_detected, list(bypass_finding())}
  def full_scan do
    findings = []
      |> then(&detect_environment_bypasses/1)
      |> then(&detect_file_bypasses/1)
      |> then(&detect_git_history_bypasses/1)
      |> then(&detect_hook_bypasses/1)
      |> then(&detect_ci_bypasses/1)

    if Enum.empty?(findings) do
      :clean
    else
      {:bypasses_detected, Enum.reverse(findings)}
    end
  end

  @spec detect_environment_bypasses() :: list(bypass_finding())
  def detect_environment_bypasses do
    detect_environment_bypasses([])
  end

  @spec detect_file_bypasses() :: list(bypass_finding())
  def detect_file_bypasses do
    detect_file_bypasses([])
  end

  @spec quick_scan() :: :clean | {:bypasses_detected, list(bypass_finding())}
  def quick_scan do
    # Quick scan only checks environment and most critical files
    findings = []
      |> then(&detect_environment_bypasses/1)
      |> then(&detect_critical_file_bypasses/1)

    if Enum.empty?(findings) do
      :clean
    else
      {:bypasses_detected, Enum.reverse(findings)}
    end
  end

  @spec is_bypass_environment_set?() :: boolean()
  def is_bypass_environment_set? do
    Enum.any?(@environment_bypass_patterns, &(System.get_env(&1) != nil))
  end

  @spec get_set_bypass_variables() :: list({String.t(), String.t()})
  def get_set_bypass_variables do
    @environment_bypass_patterns
    |> Enum.filter(&(System.get_env(&1) != nil))
    |> Enum.map(&{&1, System.get_env(&1)})
  end

  @spec check_file_for_bypasses(String.t()) :: list(bypass_finding())
  def check_file_for_bypasses(file_path) do
    if File.exists?(file_path) do
      content = File.read!(file_path)

      Enum.flat_map(@file_bypass_patterns, fn pattern ->
        if Regex.match?(pattern, content) do
          [%{
            type: :file,
            location: file_path,
            pattern: inspect(pattern),
            severity: :critical,
            timestamp: DateTime.utc_now()
          }]
        else
          []
        end
      end)
    else
      []
    end
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp detect_environment_bypasses(findings) do
    env_findings = Enum.flat_map(@environment_bypass_patterns, fn var_name ->
      case System.get_env(var_name) do
        nil -> []
        value ->
          [%{
            type: :environment,
            location: "ENV:#{var_name}",
            pattern: "#{var_name}=#{value}",
            severity: :critical,
            timestamp: DateTime.utc_now()
          }]
      end
    end)

    findings ++ env_findings
  end

  defp detect_file_bypasses(findings) do
    files_to_check = [
      ".githooks/pre-commit",
      ".githooks/pre-push",
      ".githooks/commit-msg",
      ".gitlab-ci.yml",
      ".gitlab-ci/quality.yml",
      ".gitlab-ci/six-sigma.yml",
      "Makefile",
      "justfile"
    ]

    file_findings = Enum.flat_map(files_to_check, &check_file_for_bypasses/1)
    findings ++ file_findings
  end

  defp detect_critical_file_bypasses(findings) do
    # Only check the most critical files for quick scan
    critical_files = [
      ".githooks/pre-commit",
      ".githooks/pre-push",
      ".gitlab-ci.yml"
    ]

    file_findings = Enum.flat_map(critical_files, &check_file_for_bypasses/1)
    findings ++ file_findings
  end

  defp detect_git_history_bypasses(findings) do
    # Check recent commits for bypass patterns
    case System.cmd("git", ["log", "--oneline", "-20", "--format=%s"]) do
      {output, 0} ->
        messages = String.split(output, "\n", trim: true)

        history_findings = Enum.flat_map(messages, fn message ->
          Enum.flat_map(@git_history_bypass_patterns, fn pattern ->
            if Regex.match?(pattern, message) do
              [%{
                type: :git_history,
                location: "commit message",
                pattern: "Message: #{String.slice(message, 0..50)}...",
                severity: :warning,
                timestamp: DateTime.utc_now()
              }]
            else
              []
            end
          end)
        end)

        findings ++ history_findings

      _ ->
        findings
    end
  end

  defp detect_hook_bypasses(findings) do
    hook_dir = ".git/hooks"

    if File.dir?(hook_dir) do
      hooks = ["pre-commit", "pre-push", "commit-msg"]

      hook_findings = Enum.flat_map(hooks, fn hook_name ->
        hook_path = Path.join(hook_dir, hook_name)

        if File.exists?(hook_path) do
          content = File.read!(hook_path)

          # Check if hook is disabled or bypassed
          cond do
            String.contains?(content, "exit 0") and not String.contains?(content, "quality") ->
              [%{
                type: :hook,
                location: hook_path,
                pattern: "Hook appears to be disabled (exit 0 without quality checks)",
                severity: :error,
                timestamp: DateTime.utc_now()
              }]

            String.length(content) < 50 ->
              [%{
                type: :hook,
                location: hook_path,
                pattern: "Hook appears to be minimal/stub",
                severity: :warning,
                timestamp: DateTime.utc_now()
              }]

            true ->
              check_file_for_bypasses(hook_path)
          end
        else
          # Missing hook is a potential bypass
          [%{
            type: :hook,
            location: hook_path,
            pattern: "Hook file missing",
            severity: :warning,
            timestamp: DateTime.utc_now()
          }]
        end
      end)

      findings ++ hook_findings
    else
      findings
    end
  end

  defp detect_ci_bypasses(findings) do
    ci_files = [
      ".gitlab-ci.yml",
      ".gitlab-ci/quality.yml",
      ".github/workflows/quality.yml"
    ]

    ci_bypass_patterns = [
      ~r/allow_failure:\s*true/,
      ~r/when:\s*manual/,
      ~r/only:\s*\n\s*-\s*tags/,
      ~r/rules:\s*\n\s*-\s*when:\s*never/
    ]

    ci_findings = Enum.flat_map(ci_files, fn ci_file ->
      if File.exists?(ci_file) do
        content = File.read!(ci_file)

        # Check if quality jobs might be bypassed
        Enum.flat_map(ci_bypass_patterns, fn pattern ->
          if Regex.match?(pattern, content) do
            # Only flag if it appears in quality-related sections
            if String.contains?(content, "quality") do
              [%{
                type: :ci,
                location: ci_file,
                pattern: "Potential quality bypass: #{inspect(pattern)}",
                severity: :warning,
                timestamp: DateTime.utc_now()
              }]
            else
              []
            end
          else
            []
          end
        end)
      else
        []
      end
    end)

    findings ++ ci_findings
  end
end
