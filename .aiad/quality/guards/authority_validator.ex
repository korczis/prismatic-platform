defmodule Prismatic.AIAD.Quality.Guards.AuthorityValidator do
  @moduledoc """
  Authority validation system for the Mycelial Quality Organism.

  Validates that modifications to quality infrastructure files are
  performed by users with appropriate authority levels.

  Authority Levels:
    L1: Regular developers      - Cannot modify quality infrastructure
    L2: Quality engineers       - Can modify gates but not enforcement
    L3: Platform architects     - Can modify contracts and enforcement
    L4: Supreme authority       - Can modify core tamper detection

  ## Usage

      # Validate modification authority
      case AuthorityValidator.validate_modification("contract.yml", user) do
        :ok -> "Modification allowed"
        {:unauthorized, reason} -> "Access denied: #{reason}"
      end
  """

  @authority_levels %{
    l1: 1,  # Regular developers
    l2: 2,  # Quality engineers
    l3: 3,  # Platform architects
    l4: 4   # Supreme authority
  }

  @file_authority_requirements %{
    # L4: Supreme Authority Required
    ".aiad/quality/contract.yml" => :l4,
    ".aiad/quality/contract.sha256" => :l4,
    ".aiad/quality/lib/prismatic/aiad/quality/tamper_detector.ex" => :l4,
    ".aiad/quality/lib/prismatic/aiad/quality/digest_calculator.ex" => :l4,
    ".github/CODEOWNERS" => :l4,

    # L3: Platform Architects Required
    ".aiad/quality/guards/" => :l3,
    ".githooks/pre-commit" => :l3,
    ".githooks/pre-push" => :l3,
    ".gitlab-ci.yml" => :l3,
    ".gitlab-ci/quality.yml" => :l3,
    ".gitlab-ci/six-sigma.yml" => :l3,
    ".aiad/quality/lib/prismatic/aiad/quality/lockdown_coordinator.ex" => :l3,
    ".aiad/quality/lib/prismatic/aiad/quality/evidence_generator.ex" => :l3,
    ".aiad/quality/lib/prismatic/aiad/quality/incident_engine.ex" => :l3,

    # L2: Quality Engineers Required
    ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex" => :l2,
    ".aiad/quality/lib/prismatic/aiad/quality/adaptive_strictness_engine.ex" => :l2,
    ".aiad/quality/lib/prismatic/aiad/quality/historical_analyzer.ex" => :l2,
    ".aiad/quality/lib/prismatic/aiad/quality/explainability_engine.ex" => :l2,
    ".aiad/quality/lib/mix/tasks/" => :l2
  }

  @type authority_level :: :l1 | :l2 | :l3 | :l4
  @type user :: %{authority: authority_level, username: String.t(), email: String.t()}
  @type validation_result :: :ok | {:unauthorized, String.t()}

  @spec validate_modification(String.t(), user()) :: validation_result()
  def validate_modification(file_path, user) do
    required_level = get_required_authority(file_path)
    user_level = Map.get(user, :authority, :l1)

    if authority_sufficient?(user_level, required_level) do
      :ok
    else
      {:unauthorized,
        "File '#{file_path}' requires #{authority_name(required_level)} authority. " <>
        "User '#{user.username}' has #{authority_name(user_level)} authority."}
    end
  end

  @spec validate_modifications(list(String.t()), user()) :: {:ok, list()} | {:unauthorized, list()}
  def validate_modifications(file_paths, user) do
    results = Enum.map(file_paths, fn path ->
      {path, validate_modification(path, user)}
    end)

    unauthorized = Enum.filter(results, fn
      {_path, {:unauthorized, _}} -> true
      _ -> false
    end)

    if Enum.empty?(unauthorized) do
      {:ok, file_paths}
    else
      {:unauthorized, Enum.map(unauthorized, fn {path, {:unauthorized, reason}} ->
        %{path: path, reason: reason}
      end)}
    end
  end

  @spec get_required_authority(String.t()) :: authority_level()
  def get_required_authority(file_path) do
    # First check for exact match
    case Map.get(@file_authority_requirements, file_path) do
      nil ->
        # Check for prefix matches (directories)
        find_prefix_match(file_path)
      level ->
        level
    end
  end

  @spec authority_name(authority_level()) :: String.t()
  def authority_name(:l1), do: "L1 (Regular Developer)"
  def authority_name(:l2), do: "L2 (Quality Engineer)"
  def authority_name(:l3), do: "L3 (Platform Architect)"
  def authority_name(:l4), do: "L4 (Supreme Authority)"

  @spec authority_level_value(authority_level()) :: integer()
  def authority_level_value(level), do: Map.get(@authority_levels, level, 1)

  @spec get_user_from_git() :: {:ok, user()} | {:error, String.t()}
  def get_user_from_git do
    with {username, 0} <- System.cmd("git", ["config", "user.name"]),
         {email, 0} <- System.cmd("git", ["config", "user.email"]) do
      user = %{
        username: String.trim(username),
        email: String.trim(email),
        authority: determine_authority_from_email(String.trim(email))
      }
      {:ok, user}
    else
      _ -> {:error, "Could not determine git user"}
    end
  end

  @spec is_protected_file?(String.t()) :: boolean()
  def is_protected_file?(file_path) do
    get_required_authority(file_path) != :l1
  end

  @spec list_protected_files() :: list(%{path: String.t(), authority: authority_level()})
  def list_protected_files do
    @file_authority_requirements
    |> Enum.map(fn {path, authority} ->
      %{path: path, authority: authority, authority_name: authority_name(authority)}
    end)
    |> Enum.sort_by(fn %{authority: auth} -> authority_level_value(auth) end, :desc)
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp authority_sufficient?(user_level, required_level) do
    Map.get(@authority_levels, user_level, 1) >= Map.get(@authority_levels, required_level, 1)
  end

  defp find_prefix_match(file_path) do
    match = @file_authority_requirements
    |> Enum.find(fn {pattern, _level} ->
      String.ends_with?(pattern, "/") and String.starts_with?(file_path, pattern)
    end)

    case match do
      {_pattern, level} -> level
      nil -> :l1  # Default to L1 (no special protection)
    end
  end

  defp determine_authority_from_email(email) do
    # This is a placeholder - in production, would integrate with
    # team management system to determine actual authority level
    cond do
      String.contains?(email, "+supreme@") -> :l4
      String.contains?(email, "+architect@") -> :l3
      String.contains?(email, "+quality@") -> :l2
      true -> :l1
    end
  end
end
