defmodule Prismatic.AIAD.Quality.Guards.PermissionEnforcer do
  @moduledoc """
  Permission enforcement engine for the Mycelial Quality Organism.

  Enforces file-level and operation-level permissions for quality
  infrastructure modifications. Integrates with git hooks and CI/CD
  pipelines to prevent unauthorized changes.

  ## Features

  - Pre-commit permission validation
  - Pre-push authority verification
  - CI pipeline permission gates
  - Bypass attempt detection and blocking

  ## Usage

      # Check if staged changes are permitted
      case PermissionEnforcer.validate_staged_changes() do
        :ok -> "All changes permitted"
        {:blocked, violations} -> "Changes blocked: #{inspect(violations)}"
      end
  """

  alias Prismatic.AIAD.Quality.Guards.AuthorityValidator
  alias Prismatic.AIAD.Quality.TamperDetector

  @bypass_patterns [
    ~r/SKIP_QUALITY/i,
    ~r/NO_VERIFY/i,
    ~r/BYPASS_QUALITY/i,
    ~r/DISABLE_QUALITY/i,
    ~r/ALLOW_FAILURE/i,
    ~r/--no-verify/,
    ~r/exit\s+0\s*#.*bypass/i,
    ~r/SKIP_GATES/i,
    ~r/DISABLE_GATES/i,
    ~r/NO_GATES/i
  ]

  @type violation :: %{
    file: String.t(),
    type: :unauthorized | :bypass_attempt | :tamper_detected,
    reason: String.t(),
    severity: :warning | :error | :critical
  }

  @spec validate_staged_changes() :: :ok | {:blocked, list(violation())}
  def validate_staged_changes do
    with {:ok, staged_files} <- get_staged_files(),
         {:ok, user} <- AuthorityValidator.get_user_from_git(),
         :ok <- validate_authority(staged_files, user),
         :ok <- detect_bypass_attempts(staged_files),
         :ok <- validate_no_tamper() do
      :ok
    else
      {:blocked, violations} -> {:blocked, violations}
      {:error, reason} -> {:blocked, [%{file: "system", type: :error, reason: reason, severity: :error}]}
    end
  end

  @spec validate_push_changes(String.t()) :: :ok | {:blocked, list(violation())}
  def validate_push_changes(target_branch) do
    with {:ok, commits} <- get_commits_to_push(target_branch),
         {:ok, changed_files} <- get_files_in_commits(commits),
         {:ok, user} <- AuthorityValidator.get_user_from_git(),
         :ok <- validate_authority(changed_files, user),
         :ok <- detect_bypass_attempts_in_commits(commits),
         :ok <- validate_no_tamper() do
      :ok
    else
      {:blocked, violations} -> {:blocked, violations}
      {:error, reason} -> {:blocked, [%{file: "system", type: :error, reason: reason, severity: :error}]}
    end
  end

  @spec enforce_ci_permissions(list(String.t())) :: :ok | {:blocked, list(violation())}
  def enforce_ci_permissions(changed_files) do
    # In CI, we assume the merge request author has appropriate permissions
    # based on CODEOWNERS approval rules
    protected_files = Enum.filter(changed_files, &AuthorityValidator.is_protected_file?/1)

    if Enum.empty?(protected_files) do
      :ok
    else
      # Check if MR has required approvals (placeholder for GitLab API integration)
      validate_mr_approvals(protected_files)
    end
  end

  @spec detect_bypass_attempts(list(String.t())) :: :ok | {:blocked, list(violation())}
  def detect_bypass_attempts(file_paths) do
    violations = Enum.flat_map(file_paths, fn file_path ->
      if File.exists?(file_path) do
        content = File.read!(file_path)
        detect_bypass_patterns(file_path, content)
      else
        []
      end
    end)

    if Enum.empty?(violations) do
      :ok
    else
      {:blocked, violations}
    end
  end

  @spec generate_permission_report(list(String.t())) :: map()
  def generate_permission_report(file_paths) do
    {:ok, user} = AuthorityValidator.get_user_from_git()

    file_analysis = Enum.map(file_paths, fn path ->
      required_authority = AuthorityValidator.get_required_authority(path)
      permitted = case AuthorityValidator.validate_modification(path, user) do
        :ok -> true
        _ -> false
      end

      %{
        path: path,
        required_authority: required_authority,
        required_authority_name: AuthorityValidator.authority_name(required_authority),
        permitted: permitted,
        protected: AuthorityValidator.is_protected_file?(path)
      }
    end)

    %{
      user: %{
        username: user.username,
        email: user.email,
        authority: user.authority,
        authority_name: AuthorityValidator.authority_name(user.authority)
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      total_files: length(file_paths),
      protected_files: Enum.count(file_analysis, & &1.protected),
      permitted_files: Enum.count(file_analysis, & &1.permitted),
      blocked_files: Enum.count(file_analysis, &(not &1.permitted)),
      files: file_analysis
    }
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp get_staged_files do
    case System.cmd("git", ["diff", "--cached", "--name-only"]) do
      {output, 0} ->
        files = output |> String.trim() |> String.split("\n", trim: true)
        {:ok, files}
      _ ->
        {:error, "Could not get staged files"}
    end
  end

  defp get_commits_to_push(target_branch) do
    case System.cmd("git", ["log", "#{target_branch}..HEAD", "--pretty=format:%H"]) do
      {output, 0} ->
        commits = output |> String.trim() |> String.split("\n", trim: true)
        {:ok, commits}
      _ ->
        {:error, "Could not get commits to push"}
    end
  end

  defp get_files_in_commits(commits) do
    files = Enum.flat_map(commits, fn commit ->
      case System.cmd("git", ["diff-tree", "--no-commit-id", "--name-only", "-r", commit]) do
        {output, 0} ->
          output |> String.trim() |> String.split("\n", trim: true)
        _ ->
          []
      end
    end)

    {:ok, Enum.uniq(files)}
  end

  defp validate_authority(file_paths, user) do
    case AuthorityValidator.validate_modifications(file_paths, user) do
      {:ok, _} -> :ok
      {:unauthorized, violations} ->
        {:blocked, Enum.map(violations, fn %{path: path, reason: reason} ->
          %{file: path, type: :unauthorized, reason: reason, severity: :error}
        end)}
    end
  end

  defp detect_bypass_patterns(file_path, content) do
    Enum.flat_map(@bypass_patterns, fn pattern ->
      if Regex.match?(pattern, content) do
        [%{
          file: file_path,
          type: :bypass_attempt,
          reason: "Bypass pattern detected: #{inspect(pattern)}",
          severity: :critical
        }]
      else
        []
      end
    end)
  end

  defp detect_bypass_attempts_in_commits(commits) do
    violations = Enum.flat_map(commits, fn commit ->
      case System.cmd("git", ["show", "--format=%B", "-s", commit]) do
        {message, 0} ->
          detect_bypass_in_message(commit, message)
        _ ->
          []
      end
    end)

    if Enum.empty?(violations) do
      :ok
    else
      {:blocked, violations}
    end
  end

  defp detect_bypass_in_message(commit, message) do
    Enum.flat_map(@bypass_patterns, fn pattern ->
      if Regex.match?(pattern, message) do
        [%{
          file: "commit:#{String.slice(commit, 0..7)}",
          type: :bypass_attempt,
          reason: "Bypass pattern in commit message: #{inspect(pattern)}",
          severity: :critical
        }]
      else
        []
      end
    end)
  end

  defp validate_no_tamper do
    case TamperDetector.detect_contract_tamper(".aiad/quality/contract.yml") do
      :ok -> :ok
      {:tampered, reason} ->
        {:blocked, [%{
          file: ".aiad/quality/contract.yml",
          type: :tamper_detected,
          reason: reason,
          severity: :critical
        }]}
    end
  end

  defp validate_mr_approvals(protected_files) do
    # Placeholder for GitLab API integration
    # In production, would check:
    # 1. MR has required number of approvals
    # 2. Approvers have sufficient authority level
    # 3. CODEOWNERS rules are satisfied

    # For now, log protected files and pass
    IO.puts("[PermissionEnforcer] Protected files require CODEOWNERS approval:")
    Enum.each(protected_files, &IO.puts("  - #{&1}"))
    :ok
  end
end
