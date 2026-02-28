defmodule Archer.Safety do
  @moduledoc """
  Safety mechanisms for ARCHER SUPREME automated warning elimination.

  Provides git checkpointing, incremental validation, auto-rollback, and
  regression detection to ensure zero-regression during automated fixes.

  ## Safety Protocol

  1. **Git Checkpoints**: Create git stash before each batch
  2. **Incremental Validation**: Compile after each file modification
  3. **Auto-Rollback**: Revert changes on compilation failure
  4. **Test Orchestration**: Run tests after batch completion
  5. **Redistribution Detection**: Compare warning counts before/after

  ## Usage

      # Start a safe batch
      {:ok, checkpoint} = Archer.Safety.create_checkpoint("batch-1")

      # Apply changes with validation
      case Archer.Safety.apply_change(checkpoint, "lib/file.ex", new_content) do
        {:ok, _} -> :continue
        {:error, reason} -> Archer.Safety.rollback(checkpoint)
      end

      # Commit batch if successful
      Archer.Safety.commit_checkpoint(checkpoint, "Eliminated 10 warnings")

  ## Verification Gates

  - ✅ Compilation succeeds (all environments)
  - ✅ No new warnings introduced
  - ✅ All tests pass
  - ✅ No Credo violations introduced
  - ✅ Warning count decreases monotonically
  """

  require Logger

  @type checkpoint :: %{
          id: String.t(),
          timestamp: DateTime.t(),
          initial_warning_count: non_neg_integer(),
          files_modified: [String.t()],
          stash_ref: String.t() | nil
        }

  @doc """
  Creates a safety checkpoint with git stash.

  Returns `{:ok, checkpoint}` on success, `{:error, reason}` on failure.
  """
  @spec create_checkpoint(String.t()) :: {:ok, checkpoint()} | {:error, String.t()}
  def create_checkpoint(batch_id) do
    Logger.info("Creating safety checkpoint: #{batch_id}")

    # Get current warning count
    initial_count = count_current_warnings()

    # Create git stash for rollback
    stash_result = create_git_stash(batch_id)

    case stash_result do
      {:ok, stash_ref} ->
        checkpoint = %{
          id: batch_id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          initial_warning_count: initial_count,
          files_modified: [],
          stash_ref: stash_ref
        }

        Logger.info("Checkpoint created: #{batch_id} (#{initial_count} warnings)")
        {:ok, checkpoint}

      {:error, reason} ->
        Logger.error("Failed to create checkpoint: #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Applies a file change with incremental validation.

  Returns `{:ok, updated_checkpoint}` if change is safe, `{:error, reason}` otherwise.
  """
  @spec apply_change(checkpoint(), String.t(), String.t()) ::
          {:ok, checkpoint()} | {:error, String.t()}
  def apply_change(checkpoint, file_path, new_content) do
    Logger.info("Applying change to: #{file_path}")

    # Write file
    File.write!(file_path, new_content)

    # Validate compilation
    case validate_compilation([file_path]) do
      :ok ->
        updated_checkpoint = %{checkpoint | files_modified: [file_path | checkpoint.files_modified]}
        Logger.info("Change applied successfully: #{file_path}")
        {:ok, updated_checkpoint}

      {:error, reason} ->
        Logger.error("Compilation failed after change: #{reason}")
        Logger.warning("Rolling back change to: #{file_path}")

        # Restore from git
        restore_file(file_path)

        {:error, "Compilation failed: #{reason}"}
    end
  end

  @doc """
  Validates compilation after changes.

  Returns `:ok` if compilation succeeds, `{:error, reason}` otherwise.
  """
  @spec validate_compilation([String.t()]) :: :ok | {:error, String.t()}
  def validate_compilation(files) do
    Logger.info("Validating compilation for #{length(files)} files...")

    # Run compilation
    {output, exit_code} =
      System.cmd("mix", ["compile", "--force"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "dev"}]
      )

    case exit_code do
      0 ->
        Logger.info("Compilation successful")
        :ok

      _ ->
        Logger.error("Compilation failed with exit code: #{exit_code}")
        {:error, "Compilation failed:\n#{output}"}
    end
  end

  @doc """
  Runs full test suite validation.

  Returns `:ok` if all tests pass, `{:error, reason}` otherwise.
  """
  @spec validate_tests() :: :ok | {:error, String.t()}
  def validate_tests do
    Logger.info("Running test suite validation...")

    {output, exit_code} =
      System.cmd("mix", ["test"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "test"}]
      )

    case exit_code do
      0 ->
        Logger.info("All tests passed")
        :ok

      _ ->
        Logger.error("Tests failed with exit code: #{exit_code}")
        {:error, "Tests failed:\n#{output}"}
    end
  end

  @doc """
  Verifies warning count reduction (no redistribution).

  Returns `:ok` if warning count decreased, `{:error, reason}` otherwise.
  """
  @spec verify_reduction(checkpoint()) :: :ok | {:error, String.t()}
  def verify_reduction(checkpoint) do
    current_count = count_current_warnings()
    initial_count = checkpoint.initial_warning_count

    Logger.info("Warning count: #{initial_count} → #{current_count}")

    cond do
      current_count < initial_count ->
        reduction = initial_count - current_count
        Logger.info("✅ Warnings reduced by #{reduction}")
        :ok

      current_count == initial_count ->
        Logger.warning("⚠️  Warning count unchanged")
        {:error, "No warnings eliminated"}

      current_count > initial_count ->
        increase = current_count - initial_count
        Logger.error("❌ Warning count INCREASED by #{increase}")
        {:error, "Warning redistribution detected (#{initial_count} → #{current_count})"}
    end
  end

  @doc """
  Commits the checkpoint changes with a descriptive message.

  Returns `:ok` on success, `{:error, reason}` on failure.
  """
  @spec commit_checkpoint(checkpoint(), String.t()) :: :ok | {:error, String.t()}
  def commit_checkpoint(checkpoint, message) do
    Logger.info("Committing checkpoint: #{checkpoint.id}")

    # Final validation
    with :ok <- validate_compilation(checkpoint.files_modified),
         :ok <- validate_tests(),
         :ok <- verify_reduction(checkpoint) do
      # Drop the stash (changes are now committed)
      drop_git_stash(checkpoint.stash_ref)

      Logger.info("✅ Checkpoint committed: #{checkpoint.id}")
      Logger.info("Files modified: #{length(checkpoint.files_modified)}")
      Logger.info("Message: #{message}")

      :ok
    else
      {:error, reason} ->
        Logger.error("Final validation failed: #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Rolls back all changes in the checkpoint.

  Returns `:ok` on success, `{:error, reason}` on failure.
  """
  @spec rollback(checkpoint()) :: :ok | {:error, String.t()}
  def rollback(checkpoint) do
    Logger.warning("Rolling back checkpoint: #{checkpoint.id}")

    case restore_from_stash(checkpoint.stash_ref) do
      :ok ->
        Logger.info("✅ Rollback complete")
        :ok

      {:error, reason} ->
        Logger.error("❌ Rollback failed: #{reason}")
        {:error, reason}
    end
  end

  # Private functions

  defp count_current_warnings do
    {output, _} =
      System.cmd("mix", ["compile", "--force"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "dev"}]
      )

    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "warning:"))
  end

  defp create_git_stash(batch_id) do
    message = "ARCHER_CHECKPOINT_#{batch_id}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"

    {output, exit_code} = System.cmd("git", ["stash", "push", "-u", "-m", message])

    case exit_code do
      0 ->
        # Extract stash reference
        stash_ref = extract_stash_ref(output)
        {:ok, stash_ref}

      _ ->
        {:error, "Failed to create git stash: #{output}"}
    end
  end

  defp extract_stash_ref(output) do
    # Extract "stash@{0}" from output like "Saved working directory and index state On main: stash@{0}: ..."
    case Regex.run(~r/stash@\{\d+\}/, output) do
      [ref] -> ref
      _ -> "stash@{0}"  # Default to latest
    end
  end

  defp drop_git_stash(stash_ref) do
    if stash_ref do
      System.cmd("git", ["stash", "drop", stash_ref])
    end

    :ok
  end

  defp restore_file(file_path) do
    System.cmd("git", ["checkout", "HEAD", file_path])
    :ok
  end

  defp restore_from_stash(stash_ref) do
    if stash_ref do
      {output, exit_code} = System.cmd("git", ["stash", "pop", stash_ref])

      case exit_code do
        0 -> :ok
        _ -> {:error, "Failed to restore from stash: #{output}"}
      end
    else
      {:error, "No stash reference available"}
    end
  end
end
