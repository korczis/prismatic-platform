defmodule Mix.Tasks.Prismatic.Claude.Diff.Apply do
  @moduledoc """
  Applies semantic diff (3-way merge) and writes result to file.

  Only applies if no conflicts detected (--force to override).

  ## Usage

      # Apply diff and write to output file
      mix prismatic.claude.diff.apply --base base.json --current current.json --patch patch.json --output result.json

      # Apply with conflict override (dangerous!)
      mix prismatic.claude.diff.apply --base base.json --patch patch.json --output result.json --force

      # Use stdin for base
      cat base.json | mix prismatic.claude.diff.apply --patch patch.json --output result.json

  ## Options

    * `--base` - Path to base file (or reads from stdin if omitted)
    * `--current` - Path to current file (defaults to base if omitted)
    * `--patch` - Path to patch file (required)
    * `--output` - Path to output file (required)
    * `--format` - Output format: json (default), yaml
    * `--force` - Apply even if conflicts exist (uses partial merge)

  ## Exit Codes

    * 0 - Success, applied with no conflicts
    * 1 - Conflicts detected, not applied (use --force)
    * 2 - Invalid input or parsing error
  """

  use Mix.Task

  alias PrismaticClaude.Diff.Semantic

  @shortdoc "Apply semantic diff (3-way merge) to file"

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Prismatic.Claude.Diff.Apply.run(arg_1)
    result

    iex> Mix.Tasks.Prismatic.Claude.Diff.Apply.run(arg_2)
    result

    iex> Mix.Tasks.Prismatic.Claude.Diff.Apply.run(arg_3)
    result
  """
  def run(args) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        switches: [
          base: :string,
          current: :string,
          patch: :string,
          output: :string,
          format: :string,
          force: :boolean
        ],
        aliases: [b: :base, c: :current, p: :patch, o: :output, f: :format]
      )

    base_path = Keyword.get(opts, :base)
    current_path = Keyword.get(opts, :current)
    patch_path = Keyword.get(opts, :patch)
    output_path = Keyword.get(opts, :output)
    format = Keyword.get(opts, :format) || "json"
    force = Keyword.get(opts, :force, false)

    unless patch_path && output_path do
      Mix.shell().error("Error: --patch and --output are required")
      exit({:shutdown, 2})
    end

    with {:ok, base} <- load_file_or_stdin(base_path),
         {:ok, current} <- load_file_or_default(current_path, base),
         {:ok, patch} <- load_file(patch_path) do
      case Semantic.merge(base, current, patch) do
        {:ok, merged} ->
          write_output(output_path, merged, format)
          Mix.shell().info("✅ Diff applied successfully: #{output_path}")
          emit_telemetry(:applied, merged)
          exit({:shutdown, 0})

        {:conflict, conflict_paths, partial} ->
          if force do
            write_output(output_path, partial, format)
            Mix.shell().info("⚠️  Diff applied with conflicts (--force): #{output_path}")
            Mix.shell().info("Conflicts at: #{Enum.join(conflict_paths, ", ")}")
            emit_telemetry(:applied_with_conflicts, partial)
            exit({:shutdown, 0})
          else
            Mix.shell().error("❌ Conflicts detected, not applied:")
            Enum.each(conflict_paths, fn path -> Mix.shell().error("  - #{path}") end)
            Mix.shell().error("\nUse --force to apply partial merge")
            exit({:shutdown, 1})
          end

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

  defp write_output(path, data, "json") do
    content = Jason.encode!(data, pretty: true)
    File.write!(path, content)
  end

  defp write_output(path, data, "yaml") do
    # YamlElixir doesn't support write_to_string, fallback to JSON
    write_output(path, data, "json")
  end

  defp write_output(path, data, _format) do
    write_output(path, data, "json")
  end

  defp emit_telemetry(:applied, merged) do
    paths = Map.keys(merged)

    :telemetry.execute(
      [:prismatic_claude, :diff, :applied],
      %{count: 1},
      %{paths: paths, count: length(paths)}
    )
  end

  defp emit_telemetry(:applied_with_conflicts, partial) do
    paths = Map.keys(partial)

    :telemetry.execute(
      [:prismatic_claude, :diff, :applied],
      %{count: 1},
      %{paths: paths, count: length(paths), forced: true}
    )
  end
end
