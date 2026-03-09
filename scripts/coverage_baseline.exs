# Coverage Baseline Tracking
# Prevents coverage regressions by maintaining historical baselines

defmodule CoverageBaseline do
  def track do
    # Generate coverage report
    {output, _} = System.cmd("mix", ["coveralls", "--export"], stderr_to_stdout: true)

    coverage_data = %{
      timestamp: DateTime.utc_now(),
      coverage_percentage: parse_coverage(output),
      git_commit: get_git_commit()
    }

    # Store baseline
    baseline_file = "coverage_baseline.json"
    baselines = load_baselines(baseline_file)
    updated_baselines = [coverage_data | baselines] |> Enum.take(100)

    File.write!(baseline_file, Jason.encode!(updated_baselines))

    IO.puts("✅ Coverage baseline tracked: " <> Float.to_string(coverage_data.coverage_percentage) <> "%")
  end

  defp parse_coverage(output) do
    # Extract coverage percentage from coveralls output
    case Regex.run(~r/TOTAL\s+(\d+\.\d+)%/, output) do
      [_, percentage] -> String.to_float(percentage)
      _ -> 0.0
    end
  end

  defp get_git_commit do
    {commit, 0} = System.cmd("git", ["rev-parse", "HEAD"])
    String.trim(commit)
  end

  defp load_baselines(file) do
    if File.exists?(file) do
      file |> File.read!() |> Jason.decode!()
    else
      []
    end
  end
end

CoverageBaseline.track()
