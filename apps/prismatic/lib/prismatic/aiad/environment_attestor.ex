defmodule Prismatic.AIAD.EnvironmentAttestor do
  @moduledoc """
  AIAD Six Sigma PSYCHO MODE - Environment Attestation

  Captures comprehensive environment information for compliance verification.
  Prevents "works on my machine" issues by creating tamper-proof environment attestations.

  ## Authority

  ARCHER SUPREME ABSOLUTE - PSYCHO MODE ENFORCEMENT

  ## Features

  - Elixir/OTP version capture
  - Operating system details
  - Git state verification
  - Lockfile integrity checks
  - Service endpoint configuration digests
  - CI environment detection
  - Environment variable attestation
  """

  require Logger

  @type attestation :: %{
          timestamp: DateTime.t(),
          elixir_version: String.t(),
          erlang_version: String.t(),
          os_type: String.t(),
          os_version: String.t(),
          mix_env: String.t(),
          git_sha: String.t(),
          git_status: String.t(),
          git_branch: String.t(),
          lockfile_digest: String.t(),
          hostname: String.t(),
          user_id: String.t(),
          ci_environment: boolean(),
          ci_details: map(),
          endpoint_configs_digest: String.t(),
          environment_variables: map(),
          system_info: map(),
          attestation_digest: String.t()
        }

  @doc """
  Create comprehensive environment attestation.

  ## Options

  - `:mode` - Attestation mode (:precommit, :prepush, :ci, :release)
  - `:include_sensitive` - Include sensitive environment info (default: false)
  - `:verify_clean_tree` - Require clean git tree (default: false)
  - `:verify_lockfiles` - Verify lockfile integrity (default: true)

  ## Returns

  `{:ok, attestation}` or `{:error, reason}`
  """
  @spec create_attestation(keyword()) :: {:ok, attestation()} | {:error, String.t()}
  def create_attestation(opts \\ []) do
    mode = Keyword.get(opts, :mode, :unknown)
    include_sensitive = Keyword.get(opts, :include_sensitive, false)
    verify_clean_tree = Keyword.get(opts, :verify_clean_tree, false)
    verify_lockfiles = Keyword.get(opts, :verify_lockfiles, true)

    Logger.info("Creating environment attestation for mode: #{mode}")

    with {:ok, basic_info} <- collect_basic_environment(),
         {:ok, git_info} <- collect_git_information(),
         {:ok, lockfile_info} <- collect_lockfile_information(),
         {:ok, ci_info} <- collect_ci_information(),
         {:ok, endpoint_info} <- collect_endpoint_configuration(),
         {:ok, system_info} <- collect_system_information(),
         :ok <- validate_environment(mode, git_info, verify_clean_tree, verify_lockfiles) do
      attestation = %{
        timestamp: DateTime.utc_now(),
        mode: mode,
        elixir_version: basic_info.elixir_version,
        erlang_version: basic_info.erlang_version,
        os_type: basic_info.os_type,
        os_version: basic_info.os_version,
        mix_env: basic_info.mix_env,
        git_sha: git_info.sha,
        git_status: git_info.status,
        git_branch: git_info.branch,
        git_remote_url: git_info.remote_url,
        lockfile_digest: lockfile_info.digest,
        lockfile_files: lockfile_info.files,
        hostname: system_info.hostname,
        user_id: system_info.user_id,
        ci_environment: ci_info.is_ci,
        ci_details: ci_info.details,
        endpoint_configs_digest: endpoint_info.digest,
        environment_variables: collect_environment_variables(include_sensitive),
        system_info: system_info,
        validation_results: %{
          clean_tree_required: verify_clean_tree,
          clean_tree_actual: git_info.is_clean,
          lockfiles_verified: verify_lockfiles,
          lockfiles_valid: lockfile_info.valid
        }
      }

      # Add attestation digest (hash of entire attestation except this field)
      attestation_with_digest =
        Map.put(attestation, :attestation_digest, compute_attestation_digest(attestation))

      {:ok, attestation_with_digest}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Verify environment attestation against requirements.
  """
  @spec verify_attestation(attestation(), keyword()) :: {:ok, :valid} | {:error, String.t()}
  def verify_attestation(attestation, _opts \\ []) do
    mode = Map.get(attestation, :mode, :unknown)

    checks = [
      verify_attestation_integrity(attestation),
      verify_mode_requirements(attestation, mode),
      verify_environment_consistency(attestation),
      verify_forbidden_variables(attestation, mode),
      verify_lockfile_integrity(attestation),
      verify_git_requirements(attestation, mode)
    ]

    failed_checks =
      Enum.filter(checks, fn
        {:error, _} -> true
        _ -> false
      end)

    if Enum.empty?(failed_checks) do
      {:ok, :valid}
    else
      reasons = Enum.map(failed_checks, fn {:error, reason} -> reason end)
      {:error, "Attestation verification failed: #{Enum.join(reasons, ", ")}"}
    end
  end

  @doc """
  Save attestation to file.
  """
  @spec save_attestation(attestation(), String.t()) :: :ok | {:error, String.t()}
  def save_attestation(attestation, file_path) do
    case Jason.encode(attestation, pretty: true) do
      {:ok, json} ->
        case File.write(file_path, json) do
          :ok -> :ok
          {:error, reason} -> {:error, "Failed to write attestation: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to encode attestation: #{reason}"}
    end
  end

  @doc """
  Load attestation from file.
  """
  @spec load_attestation(String.t()) :: {:ok, attestation()} | {:error, String.t()}
  def load_attestation(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, attestation} -> {:ok, attestation}
          {:error, reason} -> {:error, "Failed to decode attestation: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read attestation: #{reason}"}
    end
  end

  # Private Functions

  defp collect_basic_environment do
    {:ok,
     %{
       elixir_version: System.version(),
       erlang_version: System.otp_release(),
       os_type: :os.type() |> Tuple.to_list() |> Enum.join("-"),
       os_version: get_os_version(),
       mix_env: Atom.to_string(Mix.env())
     }}
  end

  defp collect_git_information do
    with {:ok, sha} <- run_git_command(["rev-parse", "HEAD"]),
         {:ok, branch} <- run_git_command(["branch", "--show-current"]),
         {:ok, status_output} <- run_git_command(["status", "--porcelain"]),
         {:ok, remote_url} <- get_git_remote_url() do
      is_clean = String.trim(status_output) == ""
      status = if is_clean, do: "clean", else: "dirty"

      {:ok,
       %{
         sha: String.trim(sha),
         branch: String.trim(branch),
         status: status,
         is_clean: is_clean,
         remote_url: String.trim(remote_url),
         uncommitted_files: if(is_clean, do: [], else: parse_git_status(status_output))
       }}
    else
      {:error, reason} -> {:error, "Git information collection failed: #{reason}"}
    end
  end

  defp collect_lockfile_information do
    lockfiles = [
      "mix.lock",
      "package-lock.json",
      "yarn.lock",
      "Cargo.lock",
      "go.sum"
    ]

    existing_lockfiles = Enum.filter(lockfiles, &File.exists?/1)

    lockfile_digests =
      Enum.map(existing_lockfiles, fn file ->
        case File.read(file) do
          {:ok, content} ->
            digest = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
            {file, digest}

          {:error, _} ->
            {file, "error"}
        end
      end)

    combined_content =
      existing_lockfiles
      |> Enum.map(&File.read!/1)
      |> Enum.join("\n")

    combined_digest = :crypto.hash(:sha256, combined_content) |> Base.encode16(case: :lower)

    {:ok,
     %{
       files: lockfile_digests,
       digest: combined_digest,
       valid: Enum.all?(lockfile_digests, fn {_, digest} -> digest != "error" end)
     }}
  end

  defp collect_ci_information do
    ci_vars = %{
      "CI" => System.get_env("CI"),
      "GITLAB_CI" => System.get_env("GITLAB_CI"),
      "GITHUB_ACTIONS" => System.get_env("GITHUB_ACTIONS"),
      "JENKINS_URL" => System.get_env("JENKINS_URL"),
      "TRAVIS" => System.get_env("TRAVIS"),
      "CIRCLECI" => System.get_env("CIRCLECI")
    }

    is_ci = Enum.any?(ci_vars, fn {_, value} -> value not in [nil, ""] end)

    ci_details =
      if is_ci do
        %{
          detected_ci: detect_ci_provider(ci_vars),
          pipeline_id: System.get_env("CI_PIPELINE_ID") || System.get_env("GITHUB_RUN_ID"),
          job_id: System.get_env("CI_JOB_ID") || System.get_env("GITHUB_JOB"),
          build_number: System.get_env("CI_PIPELINE_IID") || System.get_env("GITHUB_RUN_NUMBER"),
          commit_ref: System.get_env("CI_COMMIT_REF_NAME") || System.get_env("GITHUB_REF"),
          variables: filter_ci_variables()
        }
      else
        %{}
      end

    {:ok,
     %{
       is_ci: is_ci,
       details: ci_details
     }}
  end

  defp collect_endpoint_configuration do
    # Collect digests of endpoint configurations (without exposing secrets)
    endpoint_vars = [
      "DATABASE_URL",
      "REDIS_URL",
      "ELASTICSEARCH_URL",
      "RABBITMQ_URL"
    ]

    config_digests =
      Enum.map(endpoint_vars, fn var ->
        case System.get_env(var) do
          nil ->
            {var, nil}

          url ->
            # Hash the URL to avoid exposing credentials
            digest = :crypto.hash(:sha256, url) |> Base.encode16(case: :lower)
            {var, digest}
        end
      end)

    combined_digest =
      config_digests
      |> Enum.filter(fn {_, digest} -> digest != nil end)
      |> Enum.map(fn {_, digest} -> digest end)
      |> Enum.join("")
      |> case do
        "" -> "no_endpoints"
        content -> :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
      end

    {:ok,
     %{
       digest: combined_digest,
       endpoints: config_digests
     }}
  end

  defp collect_system_information do
    {:ok,
     %{
       hostname: System.get_env("HOSTNAME") || get_hostname(),
       user_id: System.get_env("USER") || System.get_env("USERNAME") || "unknown",
       home_dir_digest: get_home_dir_digest(),
       system_arch: :erlang.system_info(:system_architecture) |> List.to_string(),
       beam_version: :erlang.system_info(:version) |> List.to_string(),
       schedulers: :erlang.system_info(:schedulers),
       total_memory: get_total_memory(),
       available_memory: get_available_memory()
     }}
  end

  defp collect_environment_variables(include_sensitive) do
    if include_sensitive do
      # For sensitive mode, include all environment variables (be careful!)
      System.get_env() |> Enum.into(%{})
    else
      # Safe mode - only include non-sensitive variables
      safe_vars = [
        "PATH",
        "HOME",
        "USER",
        "SHELL",
        "TERM",
        "LANG",
        "LC_ALL",
        "MIX_ENV",
        "NODE_ENV",
        "RAILS_ENV",
        "PYTHON_ENV",
        "CI",
        "GITLAB_CI",
        "GITHUB_ACTIONS"
      ]

      safe_vars
      |> Enum.map(fn var -> {var, System.get_env(var)} end)
      |> Enum.filter(fn {_, value} -> value != nil end)
      |> Enum.into(%{})
    end
  end

  defp validate_environment(mode, git_info, verify_clean_tree, _verify_lockfiles) do
    checks = []

    checks =
      if verify_clean_tree do
        if git_info.is_clean do
          checks
        else
          [{:error, "Clean git tree required for mode #{mode}, but tree is dirty"} | checks]
        end
      else
        checks
      end

    checks =
      if mode in [:ci, :release] and not git_info.is_clean do
        [{:error, "Mode #{mode} requires clean git tree"} | checks]
      else
        checks
      end

    failed_checks =
      Enum.filter(checks, fn
        {:error, _} -> true
        _ -> false
      end)

    if Enum.empty?(failed_checks) do
      :ok
    else
      reasons = Enum.map(failed_checks, fn {:error, reason} -> reason end)
      {:error, Enum.join(reasons, "; ")}
    end
  end

  defp verify_attestation_integrity(attestation) do
    stored_digest = Map.get(attestation, :attestation_digest)

    computed_digest =
      attestation
      |> Map.delete(:attestation_digest)
      |> compute_attestation_digest()

    if stored_digest == computed_digest do
      {:ok, :valid}
    else
      {:error, "Attestation integrity violation - digest mismatch"}
    end
  end

  defp verify_mode_requirements(attestation, mode) do
    case mode do
      :release ->
        if attestation.git_status == "clean" and attestation.mix_env in ["prod"] do
          {:ok, :valid}
        else
          {:error, "Release mode requires clean git tree and prod environment"}
        end

      :ci ->
        if attestation.ci_environment do
          {:ok, :valid}
        else
          {:error, "CI mode requires CI environment"}
        end

      _ ->
        {:ok, :valid}
    end
  end

  defp verify_environment_consistency(_attestation) do
    # Add environment consistency checks here
    {:ok, :valid}
  end

  defp verify_forbidden_variables(attestation, mode) do
    env_vars = attestation.environment_variables

    forbidden_vars =
      case mode do
        :ci -> ["AIAD_SIX_SIGMA_BYPASS"]
        :release -> ["AIAD_SIX_SIGMA_BYPASS", "MIX_ENV=dev"]
        _ -> []
      end

    found_forbidden =
      Enum.filter(forbidden_vars, fn var ->
        Map.has_key?(env_vars, var)
      end)

    if Enum.empty?(found_forbidden) do
      {:ok, :valid}
    else
      {:error, "Forbidden environment variables detected: #{Enum.join(found_forbidden, ", ")}"}
    end
  end

  defp verify_lockfile_integrity(attestation) do
    if attestation.validation_results.lockfiles_valid do
      {:ok, :valid}
    else
      {:error, "Lockfile integrity verification failed"}
    end
  end

  defp verify_git_requirements(attestation, mode) do
    case mode do
      mode when mode in [:ci, :release] ->
        if attestation.git_status == "clean" do
          {:ok, :valid}
        else
          {:error, "Mode #{mode} requires clean git tree"}
        end

      _ ->
        {:ok, :valid}
    end
  end

  defp compute_attestation_digest(attestation) do
    # Create canonical representation for hashing
    canonical =
      attestation
      |> Jason.encode!()
      |> String.replace(~r/\s+/, "")

    :crypto.hash(:sha256, canonical) |> Base.encode16(case: :lower)
  end

  # Utility Functions

  defp run_git_command(args) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {output, 0} -> {:ok, output}
      {error, _} -> {:error, "Git command failed: #{error}"}
    end
  end

  defp get_git_remote_url do
    case run_git_command(["remote", "get-url", "origin"]) do
      {:ok, url} -> {:ok, url}
      {:error, _} -> {:ok, "no_remote"}
    end
  end

  defp parse_git_status(status_output) do
    status_output
    |> String.trim()
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn line ->
      [status, file] = String.split(line, " ", parts: 2)
      %{status: status, file: file}
    end)
  end

  defp get_os_version do
    case :os.type() do
      {:unix, :darwin} ->
        case System.cmd("sw_vers", ["-productVersion"]) do
          {version, 0} -> String.trim(version)
          _ -> "unknown"
        end

      {:unix, :linux} ->
        case File.read("/etc/os-release") do
          {:ok, content} ->
            content
            |> String.split("\n")
            |> Enum.find(&String.starts_with?(&1, "VERSION_ID="))
            |> case do
              nil -> "unknown"
              line -> String.replace(line, ~r/VERSION_ID="?([^"]*)"?/, "\\1")
            end

          _ ->
            "unknown"
        end

      _ ->
        "unknown"
    end
  end

  defp detect_ci_provider(ci_vars) do
    cond do
      ci_vars["GITLAB_CI"] -> "gitlab"
      ci_vars["GITHUB_ACTIONS"] -> "github"
      ci_vars["JENKINS_URL"] -> "jenkins"
      ci_vars["TRAVIS"] -> "travis"
      ci_vars["CIRCLECI"] -> "circleci"
      ci_vars["CI"] -> "generic"
      true -> "none"
    end
  end

  defp filter_ci_variables do
    # Return only CI-specific environment variables (non-sensitive)
    ci_prefixes = ["CI_", "GITHUB_", "GITLAB_", "JENKINS_", "TRAVIS_"]

    System.get_env()
    |> Enum.filter(fn {key, _} ->
      Enum.any?(ci_prefixes, &String.starts_with?(key, &1))
    end)
    |> Enum.into(%{})
  end

  defp get_hostname do
    case System.cmd("hostname", []) do
      {hostname, 0} -> String.trim(hostname)
      _ -> "unknown"
    end
  end

  defp get_home_dir_digest do
    home = System.get_env("HOME") || System.get_env("USERPROFILE") || "/tmp"
    :crypto.hash(:sha256, home) |> Base.encode16(case: :lower)
  end

  defp get_total_memory do
    case :memsup.get_system_memory_data() do
      data when is_list(data) ->
        Keyword.get(data, :total_memory, 0)

      _ ->
        0
    end
  end

  defp get_available_memory do
    case :memsup.get_system_memory_data() do
      data when is_list(data) ->
        Keyword.get(data, :available_memory, 0)

      _ ->
        0
    end
  end
end
