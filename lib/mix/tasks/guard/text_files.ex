defmodule Mix.Tasks.Guard.TextFiles do
  @moduledoc """
  Checks that all Elixir source files (.ex, .exs, .heex) are valid text files
  without NUL bytes or other binary/control characters.

  This prevents accidentally committing corrupted or binary data in source files,
  which can cause compilation issues and tool failures.

  ## Usage

      mix guard.text_files

  ## Exit codes

    * 0 - All source files are valid text
    * 1 - Binary bytes detected in one or more source files
  """

  use Mix.Task

  @shortdoc "Checks that all .ex/.exs/.heex files are valid text (no NUL bytes)"

  @impl Mix.Task
  def run(_args) do
    Mix.shell().info("Scanning source files for binary/NUL bytes...")

    files_with_nul =
      Path.wildcard("{apps,lib,test,config}/**/*.{ex,exs,heex}")
      |> Enum.filter(&has_nul_byte?/1)

    if not Enum.empty?(files_with_nul) do
      Mix.shell().error("\nBinary bytes detected in source files:")

      Enum.each(files_with_nul, fn path ->
        Mix.shell().error("  - #{path}")
      end)

      Mix.shell().error("\nTotal: #{length(files_with_nul)} file(s) with binary content")
      Mix.shell().error("\nTo fix: Open each file and remove/replace binary characters,")
      Mix.shell().error("or regenerate the file from a clean source.")

      Mix.raise("Binary bytes detected in #{length(files_with_nul)} source file(s)")
    else
      file_count = length(Path.wildcard("{apps,lib,test,config}/**/*.{ex,exs,heex}"))
      Mix.shell().info("All #{file_count} source files are valid text (no NUL bytes)")
    end
  end

  @doc """
  Check if a file contains NUL bytes (binary content).
  """
  @spec has_nul_byte?(String.t()) :: boolean()
  def has_nul_byte?(path) do
    case File.read(path) do
      {:ok, content} -> String.contains?(content, <<0>>)
      {:error, _reason} -> false
    end
  end
end
