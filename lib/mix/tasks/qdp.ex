defmodule Mix.Tasks.Qdp do
  @moduledoc """
  QDP (Quality Debt Points) calculation and management tasks.

  ABSOLUTE ENFORCEMENT v5.0 - ARCHER SUPREME implementation

  ## Commands

    mix qdp.status        # Show current QDP status and session progress
    mix qdp.calculate     # Calculate total QDP from TODOs and Credo violations
    mix qdp.eliminate     # Interactive QDP elimination assistant
    mix qdp.session       # Manage session tracking

  ## QDP Calculation Formula

    Total QDP = TODO Points + Credo Points

    TODO Points:
    - TODO without ticket: 2 QDP
    - TODO with ticket: 1 QDP

    Credo Points:
    - Warning: 2 QDP
    - Refactoring Opportunity: 1.5 QDP
    - Readability Issue: 1 QDP
    - Consistency Issue: 1 QDP

  ## Phase Determination

    - >5000 QDP: CRISIS (50 QDP/session)
    - >500 QDP: Crisis (30 QDP/session)
    - 300-500 QDP: Aggressive (20 QDP/session)
    - 150-300 QDP: Accelerated (15 QDP/session)
    - 75-150 QDP: Standard (10 QDP/session)
    - <75 QDP: Final Push (eliminate all)
  """
  use Mix.Task

  @requirements ["app.config"]

  @doc "Show current QDP status and session progress"
  def run(["status"]) do
    session_date = Date.utc_today() |> Date.to_string()
    session_file = ".qdp-session-#{session_date}"

    # Get current QDP
    total_qdp = calculate_total_qdp()

    # Get session progress
    session_progress = case File.read(session_file) do
      {:ok, content} -> content |> String.trim() |> String.to_integer()
      {:error, _} -> 0
    end

    # Determine phase and quota
    {phase, quota} = determine_phase(total_qdp)

    # Display status
    Mix.shell().info("""

    📊 QDP STATUS (#{session_date})
    ================================

    Current QDP: #{total_qdp}
    Phase: #{phase}
    Required Quota: #{quota} QDP/session
    Session Progress: #{session_progress}/#{quota} QDP

    #{status_message(session_progress, quota, phase)}
    """)
  end

  @doc "Calculate total QDP from TODOs and Credo violations"
  def run(["calculate"]) do
    Mix.shell().info("📊 Calculating QDP...")

    # Count TODOs
    todo_count = count_todos()
    todo_qdp = todo_count * 2  # Assume all without tickets for safety

    # Get Credo violations
    credo_violations = get_credo_violations()

    credo_qdp = credo_violations[:warnings] * 2 +
                credo_violations[:readability] * 1 +
                round(credo_violations[:refactoring] * 1.5) +
                credo_violations[:consistency] * 1

    total_qdp = todo_qdp + credo_qdp

    # Determine phase
    {phase, quota} = determine_phase(total_qdp)

    Mix.shell().info("""

    📊 QDP CALCULATION BREAKDOWN
    ============================

    TODO Points:
      TODOs: #{todo_count} × 2 = #{todo_qdp} QDP

    Credo Points:
      Warnings: #{credo_violations[:warnings]} × 2 = #{credo_violations[:warnings] * 2} QDP
      Readability: #{credo_violations[:readability]} × 1 = #{credo_violations[:readability]} QDP
      Refactoring: #{credo_violations[:refactoring]} × 1.5 = #{round(credo_violations[:refactoring] * 1.5)} QDP
      Consistency: #{credo_violations[:consistency]} × 1 = #{credo_violations[:consistency]} QDP

    TOTAL QDP: #{total_qdp}

    Phase: #{phase}
    Required Quota: #{quota} QDP per session

    #{enforcement_message(phase)}
    """)
  end

  @doc "Interactive QDP elimination assistant"
  def run(["eliminate"]) do
    Mix.shell().info("🚀 QDP ELIMINATION ASSISTANT")
    Mix.shell().info("=============================")

    total_qdp = calculate_total_qdp()
    {phase, quota} = determine_phase(total_qdp)

    session_date = Date.utc_today() |> Date.to_string()
    session_file = ".qdp-session-#{session_date}"

    session_progress = case File.read(session_file) do
      {:ok, content} -> content |> String.trim() |> String.to_integer()
      {:error, _} -> 0
    end

    remaining = quota - session_progress

    if remaining <= 0 do
      Mix.shell().info("✅ QDP quota already satisfied (#{session_progress}/#{quota})")
    else
      Mix.shell().info("""
      Current QDP: #{total_qdp} (#{phase} phase)
      Required quota: #{quota} QDP
      Session progress: #{session_progress} QDP
      Remaining: #{remaining} QDP needed

      Suggested elimination strategy:
      """)

      suggest_elimination_strategy(remaining)
    end
  end

  @doc "Manage session tracking"
  def run(["session", action]) when action in ["reset", "show", "update"] do
    session_date = Date.utc_today() |> Date.to_string()
    session_file = ".qdp-session-#{session_date}"

    case action do
      "reset" ->
        File.write!(session_file, "0")
        Mix.shell().info("✅ Session progress reset to 0")

      "show" ->
        progress = case File.read(session_file) do
          {:ok, content} -> content |> String.trim()
          {:error, _} -> "0"
        end
        Mix.shell().info("Session progress: #{progress} QDP")

      "update" ->
        Mix.shell().info("Current progress:")
        run(["session", "show"])

        progress = Mix.shell().prompt("Enter new progress value: ") |> String.trim() |> String.to_integer()
        File.write!(session_file, "#{progress}")
        Mix.shell().info("✅ Session progress updated to #{progress} QDP")
    end
  end

  def run(_), do: run(["status"])

  # Private helper functions

  defp calculate_total_qdp do
    todo_qdp = count_todos() * 2
    credo_violations = get_credo_violations()

    credo_qdp = credo_violations[:warnings] * 2 +
                credo_violations[:readability] * 1 +
                round(credo_violations[:refactoring] * 1.5) +
                credo_violations[:consistency] * 1

    todo_qdp + credo_qdp
  end

  defp count_todos do
    case System.cmd("find", [".", "-name", "*.ex", "-o", "-name", "*.exs"]) do
      {files_output, 0} ->
        files = files_output |> String.split("\n") |> Enum.filter(&(&1 != ""))

        Enum.reduce(files, 0, fn file, acc ->
          case System.cmd("grep", ["-c", "# TODO", file]) do
            {count_str, 0} -> acc + String.to_integer(String.trim(count_str))
            _ -> acc
          end
        end)

      _ -> 0
    end
  end

  defp get_credo_violations do
    case System.cmd("mix", ["credo", "--format=json"], stderr_to_stdout: true) do
      {output, _} ->
        try do
          json = Jason.decode!(output)
          issues = Map.get(json, "issues", [])

          %{
            warnings: Enum.count(issues, &(Map.get(&1, "category") == "warning")),
            readability: Enum.count(issues, &(Map.get(&1, "category") == "readability")),
            refactoring: Enum.count(issues, &(Map.get(&1, "category") == "refactor")),
            consistency: Enum.count(issues, &(Map.get(&1, "category") == "consistency"))
          }
        rescue
          _ ->
            # Fallback: parse text output
            warnings = String.split(output, "\n") |> Enum.count(&String.contains?(&1, "warning"))
            readability = String.split(output, "\n") |> Enum.count(&String.contains?(&1, "readability"))
            refactoring = String.split(output, "\n") |> Enum.count(&String.contains?(&1, "refactor"))
            consistency = String.split(output, "\n") |> Enum.count(&String.contains?(&1, "consistency"))

            %{warnings: warnings, readability: readability, refactoring: refactoring, consistency: consistency}
        end

      _ ->
        %{warnings: 0, readability: 0, refactoring: 0, consistency: 0}
    end
  end

  defp determine_phase(total_qdp) do
    cond do
      total_qdp >= 5000 -> {"CRISIS", 50}
      total_qdp >= 500 -> {"Crisis", 30}
      total_qdp >= 300 -> {"Aggressive", 20}
      total_qdp >= 150 -> {"Accelerated", 15}
      total_qdp >= 75 -> {"Standard", 10}
      true -> {"Final Push", total_qdp}
    end
  end

  defp status_message(progress, quota, phase) do
    cond do
      progress >= quota ->
        "✅ QDP quota SATISFIED - commits allowed"

      phase == "CRISIS" ->
        "🚨 CRISIS PHASE - Pre-commit hooks BLOCK all commits"

      true ->
        "⚠️  QDP quota incomplete - #{quota - progress} QDP remaining"
    end
  end

  defp enforcement_message(phase) do
    case phase do
      "CRISIS" ->
        "🚨 ABSOLUTE ENFORCEMENT: Pre-commit hooks BLOCK all commits until quota met"

      "Crisis" ->
        "⚠️  Crisis enforcement: Pre-commit warnings active"

      _ ->
        "ℹ️  Standard enforcement: Session tracking active"
    end
  end

  defp suggest_elimination_strategy(remaining_qdp) do
    todo_fixes = div(remaining_qdp, 2)
    credo_warning_fixes = div(remaining_qdp, 2)
    credo_readability_fixes = remaining_qdp

    Mix.shell().info("""
    Option 1 - Fix TODOs:
      • Fix #{todo_fixes} TODO comments (2 QDP each)

    Option 2 - Fix Credo Warnings:
      • Fix #{credo_warning_fixes} Credo warnings (2 QDP each)

    Option 3 - Fix Readability:
      • Fix #{credo_readability_fixes} readability issues (1 QDP each)

    Option 4 - Mixed approach:
      • Fix #{div(todo_fixes, 2)} TODOs + #{div(credo_warning_fixes, 2)} warnings

    Run 'mix credo --strict' to see specific violations to fix.
    """)
  end
end
