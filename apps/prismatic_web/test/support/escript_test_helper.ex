defmodule PrismaticWeb.EscriptTestHelper do
  @moduledoc """
  Test helper for Escript file validation in auto-generated tests.

  This module provides stub implementations to prevent UndefinedFunctionError
  in auto-generated tests that reference non-existent Escript functionality.
  """

  import Bitwise

  @doc """
  Validates an Escript file format and executable permissions.

  ## Examples

      iex> PrismaticWeb.EscriptTestHelper.validate_escript_file("my_script")
      {:ok, %{executable: true, size: 1024}}

  """
  def validate_escript_file(file_path) when is_binary(file_path) do
    if File.exists?(file_path) do
      stat = File.stat!(file_path)

      {:ok,
       %{
         executable: executable?(stat),
         size: stat.size,
         path: file_path,
         type: detect_script_type(file_path)
       }}
    else
      {:error, "Escript file not found: #{file_path}"}
    end
  end

  @doc """
  Checks if a file has executable permissions.
  """
  def executable?(file_path) when is_binary(file_path) do
    case File.stat(file_path) do
      {:ok, stat} -> executable?(stat)
      {:error, _} -> false
    end
  end

  def executable?(%File.Stat{mode: mode}) do
    # Check if owner has execute permission (mode & 0o100 != 0)
    (mode &&& 0o100) != 0
  end

  @doc """
  Validates Escript shebang and basic structure.
  """
  def validate_shebang(file_path) when is_binary(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, "\n", parts: 3)
        first_line = List.first(lines) || ""

        cond do
          String.starts_with?(first_line, "#!/usr/bin/env escript") ->
            {:ok, "escript"}

          String.starts_with?(first_line, "#!/bin/bash") ->
            {:ok, "bash"}

          String.starts_with?(first_line, "#!/bin/sh") ->
            {:ok, "sh"}

          String.starts_with?(first_line, "#!") ->
            {:ok, "unknown"}

          true ->
            {:error, "No valid shebang found"}
        end

      {:error, reason} ->
        {:error, "Cannot read file: #{reason}"}
    end
  end

  @doc """
  Analyzes Escript dependencies and imports.
  """
  def analyze_dependencies(file_path) when is_binary(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        deps =
          content
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "require "))
          |> Enum.map(&extract_module_name/1)
          |> Enum.reject(&is_nil/1)

        {:ok, %{dependencies: deps, count: length(deps)}}

      {:error, reason} ->
        {:error, "Cannot analyze file: #{reason}"}
    end
  end

  # Private helpers
  defp detect_script_type(file_path) do
    case Path.extname(file_path) do
      ".exs" -> "elixir_script"
      ".ex" -> "elixir_module"
      "" -> "escript"
      ext -> "unknown_#{String.trim_leading(ext, ".")}"
    end
  end

  defp extract_module_name(line) do
    case Regex.run(~r/require\s+([A-Za-z][A-Za-z0-9.]*)/, line) do
      [_, module] -> module
      _ -> nil
    end
  end
end
