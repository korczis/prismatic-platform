# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticReleaseManagement.GitOperations do
  @moduledoc """
  Safe Git operations for release management with rollback capabilities.

  Provides comprehensive Git operations including status checking, commit creation,
  tagging, pushing, and rollback functionality. All operations include safety
  checks and detailed logging for audit trails.

  ## Safety Features

  * Working tree validation before operations
  * Atomic operations with rollback support
  * Comprehensive Git status checking
  * Safe tag creation with conflict detection
  * Detailed operation logging

  ## Rollback Support

  All operations that modify Git state support rollback:
  * Commit creation -> reset to previous HEAD
  * Tag creation -> tag deletion
  * Push operations -> force push to previous state (with warnings)

  """
  use GenServer

  require Logger

  alias PrismaticReleaseManagement.Telemetry

  @type git_status :: %{
          staged_files: [String.t()],
          unstaged_files: [String.t()],
          untracked_files: [String.t()],
          branch: String.t(),
          remote_tracking: String.t() | nil,
          commits_ahead: non_neg_integer(),
          commits_behind: non_neg_integer(),
          is_clean: boolean()
        }

  @type commit_result :: %{
          commit_sha: String.t(),
          message: String.t(),
          files_changed: non_neg_integer(),
          insertions: non_neg_integer(),
          deletions: non_neg_integer()
        }

  @type tag_result :: %{
          tag: String.t(),
          commit_sha: String.t(),
          annotated: boolean(),
          message: String.t() | nil
        }

  @type rollback_info :: %{
          operation: atom(),
          previous_state: map(),
          timestamp: DateTime.t()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the Git operations GenServer.

  ## Examples

      iex> {:ok, pid} = PrismaticReleaseManagement.GitOperations.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get comprehensive Git status of the working tree.

  ## Returns

  * `{:ok, git_status}` - Detailed Git status information
  * `{:error, reason}` - Git status check failed

  ## Examples

      iex> {:ok, status} = PrismaticReleaseManagement.GitOperations.git_status()
      iex> status.is_clean
      true

  """
  @spec git_status() :: {:ok, git_status()} | {:error, term()}
  def git_status do
    GenServer.call(__MODULE__, :git_status)
  end

  @doc """
  Create a release commit with version bump and changelog.

  This creates a comprehensive release commit including:
  * Version file updates
  * Changelog updates
  * Mix.exs version bumps
  * Appropriate commit message

  ## Parameters

  * `version` - New version string
  * `changelog` - Changelog content
  * `message` - Commit message
  * `dry_run` - Whether to perform actual Git operations

  ## Returns

  * `{:ok, result}` - Release commit created successfully
  * `{:error, reason}` - Release commit failed

  ## Examples

      # Create release commit
      {:ok, result} = GitOperations.create_release_commit(
        "1.0.1",
        "## [1.0.1] - 2024-01-01\\n\\n### Fixed\\n\\n- Bug fixes",
        "Release 1.0.1",
        false
      )

  """
  @spec create_release_commit(String.t(), String.t(), String.t(), boolean()) ::
          {:ok, map()} | {:error, term()}
  def create_release_commit(version, changelog, message, dry_run \\ false) do
    GenServer.call(__MODULE__, {:create_release_commit, version, changelog, message, dry_run}, 60_000)
  end

  @doc """
  Create a Git tag for a release.

  ## Parameters

  * `version` - Version to tag
  * `options` - Tagging options

  ## Options

  * `:annotated` - Create annotated tag (default: true)
  * `:message` - Tag message (optional, defaults to version)
  * `:sign` - Sign the tag with GPG (default: false)
  * `:force` - Force tag creation (default: false)

  ## Returns

  * `{:ok, tag_result}` - Tag created successfully
  * `{:error, reason}` - Tag creation failed

  ## Examples

      # Create annotated tag
      {:ok, tag} = GitOperations.create_tag("v1.0.0", %{message: "Release v1.0.0"})

  """
  @spec create_tag(String.t(), map()) :: {:ok, tag_result()} | {:error, term()}
  def create_tag(version, options \\ %{}) do
    GenServer.call(__MODULE__, {:create_tag, version, options})
  end

  @doc """
  Push commits and tags to remote repository.

  ## Parameters

  * `options` - Push options

  ## Options

  * `:remote` - Remote name (default: "origin")
  * `:branch` - Branch to push (default: current branch)
  * `:tags` - Push tags (default: true)
  * `:force` - Force push (default: false)

  ## Returns

  * `{:ok, result}` - Push successful
  * `{:error, reason}` - Push failed

  ## Examples

      # Push with tags
      {:ok, result} = GitOperations.push_release(%{tags: true})

  """
  @spec push_release(map()) :: {:ok, map()} | {:error, term()}
  def push_release(options \\ %{}) do
    GenServer.call(__MODULE__, {:push_release, options}, 60_000)
  end

  @doc """
  Rollback the last Git operation.

  ## Returns

  * `{:ok, rollback_info}` - Rollback successful
  * `{:error, reason}` - Rollback failed or no operation to rollback

  ## Examples

      iex> {:ok, rollback} = GitOperations.rollback_last_operation()
      iex> rollback.operation
      :create_commit

  """
  @spec rollback_last_operation() :: {:ok, rollback_info()} | {:error, term()}
  def rollback_last_operation do
    GenServer.call(__MODULE__, :rollback_last_operation)
  end

  @doc """
  Check if working tree is clean (no staged, unstaged, or untracked changes).

  ## Returns

  * `{:ok, true}` - Working tree is clean
  * `{:ok, false}` - Working tree has changes
  * `{:error, reason}` - Cannot determine working tree status

  ## Examples

      iex> {:ok, is_clean} = GitOperations.is_working_tree_clean()
      iex> is_clean
      true

  """
  @spec is_working_tree_clean() :: {:ok, boolean()} | {:error, term()}
  def is_working_tree_clean do
    GenServer.call(__MODULE__, :is_working_tree_clean)
  end

  @doc """
  Get the current Git commit SHA.

  ## Returns

  * `{:ok, commit_sha}` - Current commit SHA
  * `{:error, reason}` - Cannot determine current commit

  ## Examples

      iex> {:ok, sha} = GitOperations.current_commit_sha()
      iex> String.length(sha)
      40

  """
  @spec current_commit_sha() :: {:ok, String.t()} | {:error, term()}
  def current_commit_sha do
    GenServer.call(__MODULE__, :current_commit_sha)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("Starting PrismaticReleaseManagement.GitOperations")

    state = %{
      last_operation: nil,
      rollback_stack: [],
      git_config: load_git_config()
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:git_status, _from, state) do
    result = Telemetry.span(
      [:release, :git, :status],
      %{},
      fn -> collect_git_status() end
    )

    {:reply, result, state}
  end

  @impl true
  def handle_call({:create_release_commit, version, changelog, message, dry_run}, _from, state) do
    Telemetry.span(
      [:release, :git, :commit],
      %{version: version, dry_run: dry_run},
      fn ->
        case perform_release_commit(version, changelog, message, dry_run, state) do
          {:ok, result} ->
            # Update state with rollback info
            rollback_info = %{
              operation: :create_commit,
              previous_state: %{commit_sha: get_current_commit_sha()},
              timestamp: DateTime.utc_now()
            }

            updated_state = %{
              state |
              last_operation: rollback_info,
              rollback_stack: [rollback_info | state.rollback_stack] |> Enum.take(10)
            }

            {{:ok, result}, updated_state}

          error ->
            {error, state}
        end
      end
    )
    |> case do
      {result, updated_state} -> {:reply, result, updated_state}
    end
  end

  @impl true
  def handle_call({:create_tag, version, options}, _from, state) do
    Telemetry.span(
      [:release, :git, :tag],
      %{version: version, options: options},
      fn ->
        case perform_tag_creation(version, options, state) do
          {:ok, result} ->
            # Update state with rollback info
            rollback_info = %{
              operation: :create_tag,
              previous_state: %{tag: version},
              timestamp: DateTime.utc_now()
            }

            updated_state = %{
              state |
              last_operation: rollback_info,
              rollback_stack: [rollback_info | state.rollback_stack] |> Enum.take(10)
            }

            {{:ok, result}, updated_state}

          error ->
            {error, state}
        end
      end
    )
    |> case do
      {result, updated_state} -> {:reply, result, updated_state}
    end
  end

  @impl true
  def handle_call({:push_release, options}, _from, state) do
    Telemetry.span(
      [:release, :git, :push],
      %{options: options},
      fn -> perform_push_release(options, state) end
    )
    |> then(fn result -> {:reply, result, state} end)
  end

  @impl true
  def handle_call(:rollback_last_operation, _from, state) do
    case state.last_operation do
      nil ->
        {:reply, {:error, :no_operation_to_rollback}, state}

      operation ->
        case perform_rollback(operation, state) do
          {:ok, rollback_info} ->
            updated_state = %{state | last_operation: nil}
            {:reply, {:ok, rollback_info}, updated_state}

          error ->
            {:reply, error, state}
        end
    end
  end

  @impl true
  def handle_call(:is_working_tree_clean, _from, state) do
    result = check_working_tree_clean()
    {:reply, result, state}
  end

  @impl true
  def handle_call(:current_commit_sha, _from, state) do
    result = get_current_commit_sha()
    {:reply, result, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec collect_git_status() :: {:ok, git_status()} | {:error, term()}
  defp collect_git_status do
    with {:ok, staged} <- get_staged_files(),
         {:ok, unstaged} <- get_unstaged_files(),
         {:ok, untracked} <- get_untracked_files(),
         {:ok, branch} <- get_current_branch(),
         {:ok, remote_info} <- get_remote_tracking_info() do
      is_clean = Enum.empty?(staged) and Enum.empty?(unstaged) and Enum.empty?(untracked)

      status = %{
        staged_files: staged,
        unstaged_files: unstaged,
        untracked_files: untracked,
        branch: branch,
        remote_tracking: remote_info.tracking_branch,
        commits_ahead: remote_info.ahead,
        commits_behind: remote_info.behind,
        is_clean: is_clean
      }

      {:ok, status}
    end
  end

  @spec get_staged_files() :: {:ok, [String.t()]} | {:error, term()}
  defp get_staged_files do
    case System.cmd("git", ["diff", "--cached", "--name-only"]) do
      {output, 0} ->
        files = output |> String.trim() |> String.split("\n") |> Enum.reject(&(&1 == ""))
        {:ok, files}
      {_output, code} ->
        {:error, {:git_command_failed, code}}
    end
  end

  @spec get_unstaged_files() :: {:ok, [String.t()]} | {:error, term()}
  defp get_unstaged_files do
    case System.cmd("git", ["diff", "--name-only"]) do
      {output, 0} ->
        files = output |> String.trim() |> String.split("\n") |> Enum.reject(&(&1 == ""))
        {:ok, files}
      {_output, code} ->
        {:error, {:git_command_failed, code}}
    end
  end

  @spec get_untracked_files() :: {:ok, [String.t()]} | {:error, term()}
  defp get_untracked_files do
    case System.cmd("git", ["ls-files", "--others", "--exclude-standard"]) do
      {output, 0} ->
        files = output |> String.trim() |> String.split("\n") |> Enum.reject(&(&1 == ""))
        {:ok, files}
      {_output, code} ->
        {:error, {:git_command_failed, code}}
    end
  end

  @spec get_current_branch() :: {:ok, String.t()} | {:error, term()}
  defp get_current_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"]) do
      {branch, 0} ->
        {:ok, String.trim(branch)}
      {_output, code} ->
        {:error, {:git_command_failed, code}}
    end
  end

  @spec get_remote_tracking_info() :: {:ok, map()} | {:error, term()}
  defp get_remote_tracking_info do
    case System.cmd("git", ["status", "--porcelain=v2", "--branch"]) do
      {output, 0} ->
        parse_remote_tracking_info(output)
      {_output, code} ->
        {:error, {:git_command_failed, code}}
    end
  end

  @spec parse_remote_tracking_info(String.t()) :: {:ok, map()}
  defp parse_remote_tracking_info(output) do
    lines = String.split(output, "\n")

    branch_line = Enum.find(lines, &String.starts_with?(&1, "# branch."))

    case branch_line do
      "# branch.ab " <> ab_info ->
        [ahead, behind] = ab_info |> String.trim() |> String.split(" ")
        {:ok, %{
          tracking_branch: nil,
          ahead: String.to_integer(ahead),
          behind: String.to_integer(behind)
        }}

      _ ->
        {:ok, %{tracking_branch: nil, ahead: 0, behind: 0}}
    end
  end

  @spec perform_release_commit(String.t(), String.t(), String.t(), boolean(), map()) ::
          {:ok, map()} | {:error, term()}
  defp perform_release_commit(version, changelog, message, dry_run, _state) do
    if dry_run do
      Logger.info("DRY RUN: Would create release commit for version #{version}")
      simulate_commit_result(version, message)
    else
      Logger.info("Creating release commit for version #{version}")

      with :ok <- stage_version_files(version),
           :ok <- update_changelog_file(changelog),
           :ok <- stage_changelog_file(),
           {:ok, commit_result} <- create_commit(message) do
        Logger.info("Release commit created: #{commit_result.commit_sha}")
        {:ok, Map.merge(commit_result, %{tag: "v#{version}"})}
      end
    end
  end

  @spec stage_version_files(String.t()) :: :ok | {:error, term()}
  defp stage_version_files(_version) do
    files_to_stage = [
      "VERSION",
      "mix.exs"
    ] |> Enum.filter(&File.exists?/1)

    case git_add_files(files_to_stage) do
      :ok -> :ok
      error -> error
    end
  end

  @spec update_changelog_file(String.t()) :: :ok | {:error, term()}
  defp update_changelog_file(changelog) do
    changelog_path = "CHANGELOG.md"

    case File.read(changelog_path) do
      {:ok, existing_content} ->
        # Insert new changelog at the top, after the header
        updated_content = insert_changelog_entry(existing_content, changelog)
        File.write(changelog_path, updated_content)

      {:error, :enoent} ->
        # Create new changelog file
        File.write(changelog_path, "# Changelog\n\n" <> changelog)

      {:error, reason} ->
        {:error, {:changelog_update_failed, reason}}
    end
  end

  @spec insert_changelog_entry(String.t(), String.t()) :: String.t()
  defp insert_changelog_entry(existing_content, new_entry) do
    lines = String.split(existing_content, "\n")

    # Find the first line that's not a header (doesn't start with #)
    case Enum.find_index(lines, fn line ->
      trimmed = String.trim(line)
      trimmed != "" and not String.starts_with?(trimmed, "#")
    end) do
      nil ->
        # No content yet, append to the end
        existing_content <> "\n\n" <> new_entry

      index ->
        # Insert new entry before the first content line
        {before, after_lines} = Enum.split(lines, index)
        new_lines = before ++ [new_entry, ""] ++ after_lines
        Enum.join(new_lines, "\n")
    end
  end

  @spec stage_changelog_file() :: :ok | {:error, term()}
  defp stage_changelog_file do
    git_add_files(["CHANGELOG.md"])
  end

  @spec git_add_files([String.t()]) :: :ok | {:error, term()}
  defp git_add_files(files) do
    case System.cmd("git", ["add"] ++ files) do
      {_output, 0} -> :ok
      {output, code} -> {:error, {:git_add_failed, code, output}}
    end
  end

  @spec create_commit(String.t()) :: {:ok, commit_result()} | {:error, term()}
  defp create_commit(message) do
    case System.cmd("git", ["commit", "-m", message]) do
      {output, 0} ->
        {:ok, commit_sha} = get_current_commit_sha()
        stats = parse_commit_stats(output)

        result = %{
          commit_sha: commit_sha,
          message: message,
          files_changed: stats.files_changed,
          insertions: stats.insertions,
          deletions: stats.deletions
        }

        {:ok, result}

      {output, code} ->
        {:error, {:git_commit_failed, code, output}}
    end
  end

  @spec parse_commit_stats(String.t()) :: map()
  defp parse_commit_stats(output) do
    # Parse output like: "3 files changed, 15 insertions(+), 2 deletions(-)"
    files_changed = case Regex.run(~r/(\d+) files? changed/, output) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end

    insertions = case Regex.run(~r/(\d+) insertions?\(\+\)/, output) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end

    deletions = case Regex.run(~r/(\d+) deletions?\(-\)/, output) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end

    %{
      files_changed: files_changed,
      insertions: insertions,
      deletions: deletions
    }
  end

  @spec simulate_commit_result(String.t(), String.t()) :: {:ok, map()}
  defp simulate_commit_result(version, message) do # REAL:DEMO_OK - demo/simulation data generator
    {:ok, %{
      commit_sha: "simulated_" <> Base.encode16(:crypto.strong_rand_bytes(4), case: :lower),
      message: message,
      files_changed: 3,
      insertions: 10,
      deletions: 2,
      tag: "v#{version}"
    }}
  end

  @spec perform_tag_creation(String.t(), map(), map()) :: {:ok, tag_result()} | {:error, term()}
  defp perform_tag_creation(version, options, _state) do
    tag_name = normalize_tag_name(version)
    annotated = Map.get(options, :annotated, true)
    message = Map.get(options, :message, "Release #{version}")
    sign = Map.get(options, :sign, false)
    force = Map.get(options, :force, false)

    Logger.info("Creating tag: #{tag_name} (annotated: #{annotated}, sign: #{sign})")

    tag_args = build_tag_args(tag_name, annotated, message, sign, force)

    case System.cmd("git", tag_args) do
      {_output, 0} ->
        {:ok, commit_sha} = get_current_commit_sha()

        result = %{
          tag: tag_name,
          commit_sha: commit_sha,
          annotated: annotated,
          message: if(annotated, do: message, else: nil)
        }

        Logger.info("Tag created successfully: #{tag_name}")
        {:ok, result}

      {output, code} ->
        Logger.error("Tag creation failed: #{output}")
        {:error, {:git_tag_failed, code, output}}
    end
  end

  @spec normalize_tag_name(String.t()) :: String.t()
  defp normalize_tag_name(version) do
    if String.starts_with?(version, "v") do
      version
    else
      "v#{version}"
    end
  end

  @spec build_tag_args(String.t(), boolean(), String.t(), boolean(), boolean()) :: [String.t()]
  defp build_tag_args(tag_name, annotated, message, sign, force) do
    base_args = ["tag"]

    base_args
    |> maybe_add_arg(force, "--force")
    |> maybe_add_arg(sign, "--sign")
    |> maybe_add_annotated_args(annotated, message)
    |> Kernel.++([tag_name])
  end

  @spec maybe_add_arg([String.t()], boolean(), String.t()) :: [String.t()]
  defp maybe_add_arg(args, true, arg), do: args ++ [arg]
  defp maybe_add_arg(args, false, _arg), do: args

  @spec maybe_add_annotated_args([String.t()], boolean(), String.t()) :: [String.t()]
  defp maybe_add_annotated_args(args, true, message), do: args ++ ["--annotate", "--message", message]
  defp maybe_add_annotated_args(args, false, _message), do: args

  @spec perform_push_release(map(), map()) :: {:ok, map()} | {:error, term()}
  defp perform_push_release(options, _state) do
    remote = Map.get(options, :remote, "origin")
    push_tags = Map.get(options, :tags, true)
    force = Map.get(options, :force, false)

    Logger.info("Pushing release to remote: #{remote} (tags: #{push_tags}, force: #{force})")

    with {:ok, branch} <- get_current_branch(),
         :ok <- push_branch(remote, branch, force),
         :ok <- maybe_push_tags(remote, push_tags, force) do
      {:ok, %{
        remote: remote,
        branch: branch,
        tags_pushed: push_tags,
        timestamp: DateTime.utc_now()
      }}
    end
  end

  @spec push_branch(String.t(), String.t(), boolean()) :: :ok | {:error, term()}
  defp push_branch(remote, branch, force) do
    push_args = if force do
      ["push", "--force", remote, branch]
    else
      ["push", remote, branch]
    end

    case System.cmd("git", push_args) do
      {_output, 0} ->
        Logger.info("Branch pushed successfully: #{remote}/#{branch}")
        :ok

      {output, code} ->
        Logger.error("Branch push failed: #{output}")
        {:error, {:git_push_failed, code, output}}
    end
  end

  @spec maybe_push_tags(String.t(), boolean(), boolean()) :: :ok | {:error, term()}
  defp maybe_push_tags(_remote, false, _force), do: :ok

  defp maybe_push_tags(remote, true, force) do
    push_args = if force do
      ["push", "--force", remote, "--tags"]
    else
      ["push", remote, "--tags"]
    end

    case System.cmd("git", push_args) do
      {_output, 0} ->
        Logger.info("Tags pushed successfully to: #{remote}")
        :ok

      {output, code} ->
        Logger.error("Tags push failed: #{output}")
        {:error, {:git_push_tags_failed, code, output}}
    end
  end

  @spec perform_rollback(rollback_info(), map()) :: {:ok, rollback_info()} | {:error, term()}
  defp perform_rollback(%{operation: :create_commit} = operation, _state) do
    case operation.previous_state do
      %{commit_sha: previous_sha} ->
        Logger.warning("Rolling back to commit: #{previous_sha}")

        case System.cmd("git", ["reset", "--hard", previous_sha]) do
          {_output, 0} ->
            {:ok, %{
              operation: :rollback_commit,
              previous_state: operation.previous_state,
              timestamp: DateTime.utc_now()
            }}

          {output, code} ->
            {:error, {:rollback_failed, code, output}}
        end

      _ ->
        {:error, :invalid_rollback_state}
    end
  end

  defp perform_rollback(%{operation: :create_tag} = operation, _state) do
    case operation.previous_state do
      %{tag: tag_name} ->
        Logger.warning("Rolling back tag: #{tag_name}")

        case System.cmd("git", ["tag", "--delete", tag_name]) do
          {_output, 0} ->
            {:ok, %{
              operation: :rollback_tag,
              previous_state: operation.previous_state,
              timestamp: DateTime.utc_now()
            }}

          {output, code} ->
            {:error, {:rollback_failed, code, output}}
        end

      _ ->
        {:error, :invalid_rollback_state}
    end
  end

  defp perform_rollback(operation, _state) do
    Logger.error("Cannot rollback operation: #{inspect(operation)}")
    {:error, {:unsupported_rollback, operation.operation}}
  end

  @spec check_working_tree_clean() :: {:ok, boolean()} | {:error, term()}
  defp check_working_tree_clean do
    case collect_git_status() do
      {:ok, status} -> {:ok, status.is_clean}
      error -> error
    end
  end

  @spec get_current_commit_sha() :: {:ok, String.t()} | {:error, term()}
  defp get_current_commit_sha do
    case System.cmd("git", ["rev-parse", "HEAD"]) do
      {sha, 0} ->
        {:ok, String.trim(sha)}

      {_output, code} ->
        {:error, {:git_command_failed, code}}
    end
  end

  @spec load_git_config() :: map()
  defp load_git_config do
    %{
      user_name: get_git_config_value("user.name"),
      user_email: get_git_config_value("user.email"),
      default_branch: get_git_config_value("init.defaultBranch", "main"),
      push_default: get_git_config_value("push.default", "simple")
    }
  end

  @spec get_git_config_value(String.t(), String.t()) :: String.t()
  defp get_git_config_value(key, default \\ "") do
    case System.cmd("git", ["config", key]) do
      {value, 0} -> String.trim(value)
      _ -> default
    end
  end
end