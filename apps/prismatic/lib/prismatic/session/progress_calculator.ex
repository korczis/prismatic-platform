defmodule Prismatic.Session.ProgressCalculator do
  @moduledoc """
  Real-time Progress Calculation for Mandatory Session Tracking

  Calculates session progress based on actions, milestones, and metadata.
  Used by the mandatory GitLab tracking system to provide accurate progress updates.

  AUTHORITY: COSMIC CLEARANCE - Progress Analytics
  """

  require Logger

  @type progress :: %{
          percentage: integer(),
          status: atom(),
          estimated_completion: DateTime.t() | nil,
          files_modified: [String.t()],
          quality_gates: String.t() | nil,
          notes: String.t() | nil
        }

  @doc """
  Calculate real-time progress based on session state and current action
  """
  def calculate_progress(session_state, action, metadata \\ %{}) do
    Logger.debug("[ProgressCalculator] Calculating progress for action: #{action}")

    base_percentage = calculate_base_percentage(session_state)
    action_bonus = calculate_action_bonus(action, metadata)
    quality_bonus = calculate_quality_bonus(metadata)

    total_percentage = min(base_percentage + action_bonus + quality_bonus, 100)

    progress = %{
      percentage: total_percentage,
      status: determine_status(total_percentage, action, metadata),
      estimated_completion: estimate_completion(session_state, total_percentage),
      files_modified: get_files_modified(metadata),
      quality_gates: get_quality_status(metadata),
      notes: generate_progress_notes(action, metadata)
    }

    Logger.debug(
      "[ProgressCalculator] Progress calculated: #{total_percentage}% (#{progress.status})"
    )

    progress
  end

  @doc """
  Calculate session efficiency metrics
  """
  def calculate_efficiency_metrics(session_state) do
    duration_minutes = DateTime.diff(DateTime.utc_now(), session_state.start_time, :minute)

    actions_per_minute =
      if duration_minutes > 0, do: session_state.total_actions / duration_minutes, else: 0

    files_per_action =
      if session_state.total_actions > 0 do
        files_count = Enum.count(session_state.files_modified)
        files_count / session_state.total_actions
      else
        0
      end

    %{
      duration_minutes: duration_minutes,
      actions_per_minute: Float.round(actions_per_minute, 2),
      files_per_action: Float.round(files_per_action, 2),
      efficiency_score:
        calculate_efficiency_score(
          actions_per_minute,
          files_per_action,
          session_state.progress_percentage
        )
    }
  end

  # Private functions

  defp calculate_base_percentage(session_state) do
    # Base calculation: 10% for starting + 1% per action up to 60%
    base = 10
    action_percentage = min(session_state.total_actions * 1, 60)
    base + action_percentage
  end

  defp calculate_action_bonus(action, _metadata) do
    case action do
      # High-value actions
      "Code Generation" -> 8
      "Test Creation" -> 8
      "Bug Fix" -> 10
      "Feature Implementation" -> 12
      # Medium-value actions
      "File Read" -> 2
      "File Write" -> 4
      "File Edit" -> 3
      "Command Execution" -> 3
      # Special AIAD actions
      "Agent Execution" -> 6
      "Pipeline Execution" -> 8
      "Workflow Coordination" -> 10
      # GitLab integration actions
      "GitLab Issue Creation" -> 5
      "GitLab Issue Update" -> 2
      # Quality actions
      "Quality Gate Check" -> 5
      "Test Execution" -> 6
      "Compilation" -> 4
      # Documentation actions
      "Documentation Update" -> 3
      "Context Save" -> 2
      # Default for unknown actions
      _ -> 1
    end
  end

  defp calculate_quality_bonus(metadata) do
    bonus = 0

    # Tests passing bonus
    bonus = if Map.get(metadata, :tests_passing, false), do: bonus + 5, else: bonus

    # Compilation success bonus
    bonus = if Map.get(metadata, :compilation_success, false), do: bonus + 5, else: bonus

    # Quality gates passing bonus
    bonus = if Map.get(metadata, :quality_gates_pass, false), do: bonus + 8, else: bonus

    # Zero warnings bonus
    bonus = if Map.get(metadata, :zero_warnings, false), do: bonus + 3, else: bonus

    bonus
  end

  defp determine_status(percentage, action, metadata) do
    cond do
      percentage >= 100 -> :completed
      percentage >= 90 -> :near_completion
      percentage >= 75 -> :advanced_progress
      percentage >= 50 -> :steady_progress
      percentage >= 25 -> :good_progress
      percentage >= 10 -> :initial_progress
      Map.get(metadata, :error, false) -> :error
      Map.get(metadata, :blocked, false) -> :blocked
      action =~ ~r/(wait|pause|delay)/i -> :waiting
      true -> :in_progress
    end
  end

  defp estimate_completion(session_state, current_percentage) do
    if current_percentage > 0 and current_percentage < 100 do
      duration_so_far = DateTime.diff(DateTime.utc_now(), session_state.start_time, :minute)
      estimated_total_duration = duration_so_far * (100 / current_percentage)
      remaining_duration = estimated_total_duration - duration_so_far

      DateTime.utc_now()
      |> DateTime.add(round(remaining_duration * 60), :second)
    else
      nil
    end
  end

  defp get_files_modified(metadata) do
    Map.get(metadata, :files_modified, [])
  end

  defp get_quality_status(metadata) do
    cond do
      Map.get(metadata, :quality_gates_pass, false) -> "✅ All quality gates passing"
      Map.get(metadata, :compilation_success, false) -> "✅ Compilation successful"
      Map.get(metadata, :tests_passing, false) -> "✅ Tests passing"
      Map.get(metadata, :has_warnings, false) -> "⚠️ Compilation warnings present"
      Map.get(metadata, :has_errors, false) -> "❌ Errors detected"
      true -> nil
    end
  end

  defp generate_progress_notes(_action, metadata) do
    notes = []

    # Add error information
    notes =
      if error = Map.get(metadata, :error_message) do
        ["❌ Error: #{error}" | notes]
      else
        notes
      end

    # Add performance information
    notes =
      if duration = Map.get(metadata, :duration_ms) do
        ["⏱️ Duration: #{duration}ms" | notes]
      else
        notes
      end

    # Add success information
    notes =
      if success_message = Map.get(metadata, :success_message) do
        ["✅ #{success_message}" | notes]
      else
        notes
      end

    # Add file count information
    notes =
      if files_count = Map.get(metadata, :files_count) do
        ["📁 Files processed: #{files_count}" | notes]
      else
        notes
      end

    case notes do
      [] -> nil
      _ -> Enum.join(notes, " | ")
    end
  end

  defp calculate_efficiency_score(actions_per_minute, files_per_action, progress_percentage) do
    # Weighted efficiency score (0-100)
    # Max 40 points
    action_score = min(actions_per_minute * 10, 40)
    # Max 30 points
    file_score = min(files_per_action * 20, 30)
    # Max 30 points
    progress_score = min(progress_percentage * 0.3, 30)

    round(action_score + file_score + progress_score)
  end
end
