defmodule Mix.Tasks.Prismatic.Claude.Diff.Preview do
  @moduledoc """
  Previews semantic diff between BASE, CURRENT, and PATCH.

  ## Usage

      # Preview diff with JSON files
      mix prismatic.claude.diff.preview --base base.json --current current.json --patch patch.json

      # Preview diff with YAML files
      mix prismatic.claude.diff.preview --base base.yaml --current current.yaml --patch patch.yaml

      # Use stdin for base (useful for piping)
      cat base.json | mix prismatic.claude.diff.preview --current current.json --patch patch.json

  ## Options

    * `--base` - Path to base file (or reads from stdin if omitted)
    * `--current` - Path to current file (defaults to base if omitted)
    * `--patch` - Path to patch file (required)
    * `--format` - Output format: text (default), json, yaml

  ## Exit Codes

    * 0 - Success, no conflicts
    * 1 - Conflicts detected
    * 2 - Invalid input or parsing error
  """

  use Mix.Task

  alias PrismaticClaude.Diff.Semantic

  @shortdoc "Preview semantic diff (3-way merge)"

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Prismatic.Claude.Diff.Preview.run(arg_1)
    result

    iex> Mix.Tasks.Prismatic.Claude.Diff.Preview.run(arg_2)
    result

    iex> Mix.Tasks.Prismatic.Claude.Diff.Preview.run(arg_3)
    result
  """
  def run(args) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        switches: [base: :string, current: :string, patch: :string, format: :string],
        aliases: [b: :base, c: :current, p: :patch, f: :format]
      )

    base_path = Keyword.get(opts, :base)
    current_path = Keyword.get(opts, :current)
    patch_path = Keyword.get(opts, :patch)
    format = Keyword.get(opts, :format) || "text"

    unless patch_path do
      Mix.shell().error("Error: --patch is required")
      exit({:shutdown, 2})
    end

    with {:ok, base} <- load_file_or_stdin(base_path),
         {:ok, current} <- load_file_or_default(current_path, base),
         {:ok, patch} <- load_file(patch_path) do
      case Semantic.merge(base, current, patch) do
        {:ok, merged} ->
          output_preview(format, base, merged, [])
          exit({:shutdown, 0})

        {:conflict, conflict_paths, partial} ->
          output_preview(format, base, partial, conflict_paths)
          Mix.shell().error("\nConflicts detected at: #{Enum.join(conflict_paths, ", ")}")
          exit({:shutdown, 1})

        {:error, reason} ->
          Mix.shell().error("Merge failed: #{inspect(reason)}")
          exit({:shutdown, 2})
      end
    else
      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  # Private helpers

  defp load_file_or_stdin(nil) do
    # Read from stdin
    case IO.read(:stdio, :eof) do
      :eof -> {:error, :empty_stdin}
      content when is_binary(content) -> parse_content(content)
    end
  end

  defp load_file_or_stdin(path), do: load_file(path)

  defp load_file_or_default(nil, default), do: {:ok, default}
  defp load_file_or_default(path, _default), do: load_file(path)

  defp load_file(path) do
    case File.read(path) do
      {:ok, content} -> parse_content(content)
      {:error, reason} -> {:error, {:file_read, path, reason}}
    end
  end

  defp parse_content(content) do
    trimmed = String.trim(content)

    cond do
      trimmed == "" ->
        {:ok, %{}}

      String.starts_with?(trimmed, "{") or String.starts_with?(trimmed, "[") ->
        Jason.decode(trimmed)

      true ->
        case YamlElixir.read_from_string(trimmed) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, _} = err -> err
        end
    end
  end

  defp output_preview("json", base, merged, conflicts) do
    output = %{
      diff: Semantic.diff(base, merged),
      conflicts: conflicts,
      merged: merged
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp output_preview("yaml", base, merged, conflicts) do
    # YamlElixir doesn't support write_to_string, fallback to JSON
    output_preview("json", base, merged, conflicts)
  end

  defp output_preview("text", base, merged, conflicts) do
    diff_text = Semantic.preview(base, Semantic.diff(base, merged))
    Mix.shell().info("=== DIFF PREVIEW ===\n")
    Mix.shell().info(diff_text)

    if conflicts != [] do
      Mix.shell().info("\n=== CONFLICTS ===")
      Enum.each(conflicts, fn path -> Mix.shell().info("  - #{path}") end)
    end
  end

  defp output_preview(_format, base, merged, conflicts) do
    output_preview("text", base, merged, conflicts)
  end
end
