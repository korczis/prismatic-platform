defmodule PrismaticDevtools.PreCommitOrchestrator.AnsiContaminationCheck do
  @moduledoc """
  ANSI contamination prevention check for git commits.

  Prevents ANSI escape sequences from being committed to the repository,
  which can pollute git history and break tooling pipelines.

  Based on evidence from recent commits showing ANSI contamination issues
  requiring dedicated blocking scripts.
  """

  @behaviour PrismaticDevtools.PreCommitOrchestrator.Check

  @ansi_patterns [
    # Standard ANSI escape sequences
    ~r/\e\[\d+(?:;\d+)*m/,
    # 8-bit color sequences
    ~r/\e\[38;5;\d+m/,
    # 24-bit color sequences
    ~r/\e\[38;2;\d+;\d+;\d+m/,
    # Reset sequences
    ~r/\e\[0m/,
    # Cursor movement
    ~r/\e\[\d*[ABCD]/,
    # Clear sequences
    ~r/\e\[[JK]/
  ]

  @doc """
  Checks staged files for ANSI escape sequence contamination.

  Returns {:ok, message} if no contamination found, {:error, details} otherwise.
  """
  @spec run([String.t()]) :: {:ok, String.t()} | {:error, String.t()}
  def run(staged_files) do
    text_files = filter_text_files(staged_files)

    if Enum.empty?(text_files) do
      {:ok, "No text files to check"}
    else
      check_files_for_ansi(text_files)
    end
  end

  @spec filter_text_files([String.t()]) :: [String.t()]
  defp filter_text_files(files) do
    Enum.filter(files, fn file ->
      case Path.extname(file) do
        ext when ext in [".ex", ".exs", ".md", ".txt", ".yml", ".yaml", ".json", ".sh"] -> true
        "" -> String.contains?(file, ["README", "LICENSE", "CHANGELOG"])
        _ -> false
      end
    end)
  end

  @spec check_files_for_ansi([String.t()]) :: {:ok, String.t()} | {:error, String.t()}
  defp check_files_for_ansi(files) do
    contaminated_files =
      files
      |> Enum.map(&check_file_for_ansi/1)
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(contaminated_files) do
      {:ok, "#{length(files)} files clean of ANSI contamination"}
    else
      error_details = format_contamination_errors(contaminated_files)
      {:error, "ANSI contamination detected:\n#{error_details}"}
    end
  end

  @spec check_file_for_ansi(String.t()) :: {String.t(), [{non_neg_integer(), String.t()}]} | nil
  defp check_file_for_ansi(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        contaminated_lines = find_contaminated_lines(content)

        if Enum.empty?(contaminated_lines) do
          nil
        else
          {file_path, contaminated_lines}
        end

      {:error, _} ->
        nil
    end
  end

  @spec find_contaminated_lines(String.t()) :: [{non_neg_integer(), String.t()}]
  defp find_contaminated_lines(content) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _line_num} ->
      Enum.any?(@ansi_patterns, &Regex.match?(&1, line))
    end)
    |> Enum.map(fn {line, line_num} ->
      # Show visible representation of ANSI codes
      cleaned_line = String.replace(line, ~r/\e\[[0-9;]*m/, "\\e[ANSI]")
      {line_num, cleaned_line}
    end)
  end

  @spec format_contamination_errors([{String.t(), [{non_neg_integer(), String.t()}]}]) :: String.t()
  defp format_contamination_errors(contaminated_files) do
    contaminated_files
    |> Enum.map(fn {file_path, contaminated_lines} ->
      lines_summary =
        contaminated_lines
        |> Enum.take(3) # Show first 3 contaminated lines
        |> Enum.map(fn {line_num, line_preview} ->
          "    Line #{line_num}: #{String.slice(line_preview, 0, 80)}..."
        end)
        |> Enum.join("\n")

      total_lines = length(contaminated_lines)
      more_indicator = if total_lines > 3, do: "\n    ... and #{total_lines - 3} more lines", else: ""

      "  #{file_path} (#{total_lines} contaminated lines):\n#{lines_summary}#{more_indicator}"
    end)
    |> Enum.join("\n\n")
    |> then(&(&1 <> "\n\n💡 Use 'script -q /dev/null' to prevent ANSI codes in git commits"))
  end
end