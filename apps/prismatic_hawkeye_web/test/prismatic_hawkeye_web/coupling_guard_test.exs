defmodule PrismaticHawkeyeWeb.CouplingGuardTest do
  @moduledoc """
  Coupling Guard Test for Hard Isolation Enforcement

  Scans Hawkeye apps and fails if forbidden tokens found.
  Target: <= 80 lines
  """

  use ExUnit.Case, async: true

  @moduletag :coupling_guard

  # Directories to scan
  @hawkeye_apps ["apps/prismatic_hawkeye", "apps/prismatic_hawkeye_web"]

  # Forbidden tokens
  @forbidden_tokens ["PrismaticWeb.", "PrismaticWeb.Repo", "Prismatic.Repo", "PrismaticWeb.UserAuth"]

  # File extensions
  @extensions [".ex", ".exs", ".eex", ".leex", ".heex"]

  test "no forbidden tokens in hawkeye apps" do
    violations = scan_for_violations()

    if length(violations) > 0 do
      flunk("COUPLING VIOLATIONS:\n#{format_violations(violations)}")
    end
  end

  defp scan_for_violations do
    @hawkeye_apps
    |> Enum.filter(&File.exists?/1)
    |> Enum.flat_map(&scan_directory/1)
    |> Enum.flat_map(&scan_file/1)
  end

  defp scan_directory(dir) do
    dir
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.filter(&is_elixir_file?/1)
  end

  defp is_elixir_file?(path) do
    File.regular?(path) && Enum.any?(@extensions, &String.ends_with?(path, &1))
  end

  defp scan_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          find_tokens_in_line(file_path, line, line_num)
        end)

      {:error, _} ->
        []
    end
  end

  defp find_tokens_in_line(file_path, line, line_num) do
    @forbidden_tokens
    |> Enum.filter(&String.contains?(line, &1))
    |> Enum.map(&{file_path, line_num, String.trim(line), &1})
  end

  defp format_violations(violations) do
    violations
    |> Enum.map(fn {file, line_num, line_content, token} ->
      "#{file}:#{line_num} [#{token}] #{line_content}"
    end)
    |> Enum.join("\n")
  end
end
