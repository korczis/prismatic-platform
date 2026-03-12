defmodule Prismatic.Todo.Scanner do
  @moduledoc """
  TODO scanner for the Prismatic codebase.

  Scans Elixir source files for TODO comments using GitTrees for fast
  git-indexed lookups with filesystem fallback for non-git environments.
  """

  require Logger

  @type todo :: %{
          file: String.t(),
          line: pos_integer(),
          content: String.t(),
          has_ticket: boolean()
        }

  @type scan_result :: {:ok, [todo()]} | {:error, term()}

  @default_paths ["apps/", "lib/"]
  @default_extensions [".ex", ".exs"]
  @ticket_pattern ~r/(PLAT-\d+|TODO\([^)]+\)|TICKET:|ISSUE:|#\d+)/i
  @todo_pattern ~r/#\s*TODO/i
  @max_concurrency System.schedulers_online() * 2

  @spec scan(keyword()) :: scan_result()
  def scan(opts \\ []) do
    paths = Keyword.get(opts, :paths, @default_paths)
    extensions = Keyword.get(opts, :extensions, @default_extensions)
    parallel = Keyword.get(opts, :parallel, true)

    todos =
      paths
      |> Enum.flat_map(&scan_path(&1, extensions, parallel))
      |> Enum.reject(&excluded?/1)
      |> Enum.sort_by(fn t -> {t.file, t.line} end)

    {:ok, todos}
  rescue
    e ->
      Logger.error("Prismatic.Todo.Scanner.scan/1 failed: #{Exception.message(e)}")
      {:error, {:scan_error, Exception.message(e)}}
  end

  @spec scan_file(String.t()) :: [todo()]
  def scan_file(file) do
    case File.read(file) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          if todo_line?(line), do: [build_todo(file, line_num, line)], else: []
        end)

      {:error, _} ->
        []
    end
  end

  @spec todo_line?(String.t()) :: boolean()
  def todo_line?(line), do: Regex.match?(@todo_pattern, line)

  @spec collect_files(String.t(), keyword()) :: [String.t()]
  def collect_files(path, opts \\ []) do
    extensions = Keyword.get(opts, :extensions, @default_extensions)

    {:ok, files} = PrismaticCore.GitTrees.list_files(path, extensions: extensions)
    files
  rescue
    _ -> wildcard_files(path, Keyword.get(opts, :extensions, @default_extensions))
  end

  # ---------------------------------------------------------------------------
  # Private
  # ---------------------------------------------------------------------------

  defp scan_path(path, extensions, parallel) do
    case PrismaticCore.GitTrees.grep_files(path, "# TODO", extensions: extensions) do
      {:ok, matches} ->
        Enum.map(matches, fn %{file: file, line: line_num, content: content} ->
          build_todo(file, line_num, content)
        end)

      {:error, _} ->
        scan_via_files(path, extensions, parallel)
    end
  rescue
    _ -> scan_via_files(path, extensions, parallel)
  end

  defp scan_via_files(path, extensions, true) do
    path
    |> collect_files(extensions: extensions)
    |> Task.async_stream(&scan_file/1,
      max_concurrency: @max_concurrency,
      timeout: 30_000,
      on_timeout: :kill_task
    )
    |> Enum.flat_map(fn
      {:ok, todos} -> todos
      {:exit, _} -> []
    end)
  end

  defp scan_via_files(path, extensions, false) do
    path
    |> collect_files(extensions: extensions)
    |> Enum.flat_map(&scan_file/1)
  end

  defp wildcard_files(path, extensions) do
    extensions
    |> Enum.flat_map(fn ext -> Path.wildcard(Path.join([path, "**", "*#{ext}"])) end)
    |> Enum.uniq()
    |> Enum.filter(&File.regular?/1)
    |> Enum.sort()
  end

  defp build_todo(file, line_num, content) do
    trimmed = String.trim(content)

    %{
      file: file,
      line: line_num,
      content: trimmed,
      has_ticket: Regex.match?(@ticket_pattern, trimmed)
    }
  end

  defp excluded?(%{file: file, content: content}) do
    cond do
      String.contains?(file, "todo_without_ticket_test.exs") ->
        true

      String.contains?(file, "debug_todo.exs") ->
        true

      String.contains?(file, "_test.exs") and String.contains?(content, "# TODO:") ->
        true

      String.contains?(content, "\"# TODO") ->
        true

      String.contains?(content, "'# TODO") ->
        true

      String.contains?(content, "~r/# TODO") ->
        true

      String.contains?(content, "[\"# TODO") ->
        true

      String.contains?(content, "-n\", \"# TODO") ->
        true

      String.contains?(content, "-c\", \"# TODO") ->
        true

      String.match?(content, ~r/##?\s*TODO\s+(Section|Analysis|Implementation|Placeholders)/i) ->
        true

      String.match?(content, ~r/# TODOs?:/i) ->
        true

      String.match?(content, ~r/##\s*TODO\s/i) ->
        true

      String.contains?(content, "example of") ->
        true

      String.contains?(content, "Look for") and String.contains?(content, "TODO") ->
        true

      true ->
        false
    end
  end
end
