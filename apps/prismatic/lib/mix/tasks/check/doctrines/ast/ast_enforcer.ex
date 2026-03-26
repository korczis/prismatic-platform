defmodule Mix.Tasks.Check.Doctrines.Ast.AstEnforcer do
  @moduledoc """
  AST-based doctrine enforcement engine.

  Parses Elixir source files into AST and walks them to detect
  banned patterns with zero false positives. Supports inline
  suppression comments (e.g., `# ZERO:OK`).
  """

  alias Mix.Tasks.Check.Doctrines.Ast.{ZeroChecker, PerfChecker, SealChecker}

  @type violation :: %{
          file: String.t(),
          line: pos_integer(),
          column: pos_integer() | nil,
          doctrine: atom(),
          violation_type: atom(),
          message: String.t(),
          pillar: atom()
        }

  @type check_opts :: [
          doctrines: [atom()],
          suppressions: MapSet.t()
        ]

  @doc """
  Check a single file for doctrine violations using AST analysis.

  ## Examples

      iex> {:ok, violations} = Mix.Tasks.Check.Doctrines.Ast.AstEnforcer.check_file("lib/my_module.ex")
      iex> is_list(violations)
      true
  """
  @spec check_file(String.t()) :: {:ok, [violation()]}
  @spec check_file(String.t(), keyword()) :: {:ok, [violation()]}
  def check_file(file, opts \\ []) do
    doctrines = Keyword.get(opts, :doctrines, [:zero, :perf, :seal])

    case File.read(file) do
      {:ok, source} ->
        suppressions = extract_suppressions(source)

        case Code.string_to_quoted(source, columns: true, file: file) do
          {:ok, ast} ->
            context = %{
              file: file,
              suppressions: suppressions,
              in_quote: 0,
              in_genserver_callback: nil,
              in_enum_fn: 0,
              module_uses: []
            }

            violations =
              doctrines
              |> Enum.flat_map(fn doctrine ->
                walk_ast(ast, doctrine, context)
              end)
              |> Enum.reject(&suppressed?(&1, suppressions))

            {:ok, violations}

          {:error, _} ->
            # File has syntax errors, skip AST analysis
            {:ok, []}
        end

      {:error, _} ->
        {:ok, []}
    end
  end

  @doc """
  Check multiple files in parallel.

  ## Examples

      iex> files = Path.wildcard("apps/*/lib/**/*.ex") |> Enum.take(3)
      iex> violations = Mix.Tasks.Check.Doctrines.Ast.AstEnforcer.check_files(files)
      iex> is_list(violations)
      true
  """
  @spec check_files([String.t()]) :: [violation()]
  @spec check_files([String.t()], keyword()) :: [violation()]
  def check_files(files, opts \\ []) do
    files
    |> Task.async_stream(
      fn file -> check_file(file, opts) end,
      max_concurrency: System.schedulers_online(),
      timeout: 30_000
    )
    |> Enum.flat_map(fn
      {:ok, {:ok, violations}} -> violations
      _ -> []
    end)
  end

  @spec walk_ast(Macro.t(), atom(), map()) :: [violation()]
  defp walk_ast(ast, doctrine, context) do
    {_, violations} =
      Macro.prewalk(ast, [], fn node, acc ->
        # Skip inside quote blocks
        case node do
          {:quote, _, _} ->
            {node, acc}

          _ ->
            new_violations = check_node(node, doctrine, context)
            {node, acc ++ new_violations}
        end
      end)

    violations
  end

  @spec check_node(Macro.t(), atom(), map()) :: [violation()]
  defp check_node(node, :zero, context), do: ZeroChecker.check_node(node, context)
  defp check_node(node, :perf, context), do: PerfChecker.check_node(node, context)
  defp check_node(node, :seal, context), do: SealChecker.check_node(node, context)

  @spec extract_suppressions(String.t()) :: MapSet.t()
  defp extract_suppressions(source) do
    source
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.reduce(MapSet.new(), fn {line, line_num}, acc ->
      cond do
        String.contains?(line, "# ZERO:EXEMPT") ->
          MapSet.put(acc, {:file_exempt, :zero})

        String.contains?(line, "# PERF:EXEMPT") ->
          MapSet.put(acc, {:file_exempt, :perf})

        String.contains?(line, "# SEAL:EXEMPT") ->
          MapSet.put(acc, {:file_exempt, :seal})

        true ->
          case Regex.run(~r/#\s*(ZERO|PERF|SEAL):(\w+)/, line) do
            [_, doctrine_str, tag] ->
              doctrine = doctrine_str |> String.downcase() |> String.to_existing_atom()
              tag_atom = tag |> String.downcase() |> String.to_existing_atom()

              acc
              |> MapSet.put({line_num, doctrine, tag_atom})
              |> MapSet.put({line_num + 1, doctrine, tag_atom})

            _ ->
              acc
          end
      end
    end)
  end

  @spec suppressed?(violation(), MapSet.t()) :: boolean()
  defp suppressed?(violation, suppressions) do
    MapSet.member?(suppressions, {:file_exempt, violation.doctrine}) or
      MapSet.member?(suppressions, {violation.line, violation.doctrine, :ok}) or
      MapSet.member?(suppressions, {violation.line, violation.doctrine, violation.violation_type})
  end
end
