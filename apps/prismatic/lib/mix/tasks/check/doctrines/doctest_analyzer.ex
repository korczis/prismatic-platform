# TACH:EXEMPT - Enforcement infrastructure
# DOCS:NO_DOCTEST_OK - Analyzer itself, not business logic
defmodule Mix.Tasks.Check.Doctrines.DoctestAnalyzer do
  @moduledoc """
  AST-based public function analyzer with doctest detection.

  Parses Elixir source files to discover public functions, check for @doc
  blocks, and verify iex> doctest presence. Auto-exempts OTP, Phoenix,
  Ecto, and Mix callbacks that don't need doctests.

  ## Usage

      functions = DoctestAnalyzer.analyze(source_code)
      # => [%{name: :foo, arity: 2, line: 10, has_doc: true, has_doctest: false, ...}]
  """

  @type public_fn :: %{
          name: atom(),
          arity: non_neg_integer(),
          line: non_neg_integer(),
          has_doc: boolean(),
          has_doctest: boolean(),
          is_callback: boolean(),
          is_delegate: boolean(),
          doc_is_false: boolean()
        }

  @otp_callbacks ~w(
    init start_link start child_spec
    handle_call handle_cast handle_info handle_continue
    terminate code_change format_status
  )a

  @phoenix_callbacks ~w(
    mount render handle_event handle_params handle_async
    update on_mount action
  )a

  @plug_callbacks ~w(init call)a
  @ecto_callbacks ~w(changeset)a
  @mix_callbacks ~w(run)a

  @all_callbacks @otp_callbacks ++
                   @phoenix_callbacks ++ @plug_callbacks ++ @ecto_callbacks ++ @mix_callbacks

  @doc """
  Analyzes source code to extract public functions with documentation metadata.

  Returns a list of `public_fn` maps, one per unique `{name, arity}` pair.
  """
  @spec analyze(String.t()) :: [public_fn()]
  def analyze(source_code) do
    lines = String.split(source_code, "\n")

    case Code.string_to_quoted(source_code,
           warn_on_unnecessary_quotes: false,
           columns: false,
           token_metadata: true
         ) do
      {:ok, ast} ->
        uses = detect_uses(ast)
        impl_lines = detect_impl_lines(lines)

        ast
        |> extract_public_defs()
        |> Enum.uniq_by(fn {name, arity, _line} -> {name, arity} end)
        |> Enum.map(fn {name, arity, line} ->
          %{
            name: name,
            arity: arity,
            line: line,
            has_doc: has_doc?(lines, line),
            has_doctest: has_doctest?(lines, line),
            is_callback: is_callback?(name, uses, impl_lines, line),
            is_delegate: is_delegate?(ast, name),
            doc_is_false: has_doc_false?(lines, line)
          }
        end)

      _ ->
        []
    end
  end

  # Extract all `def name(args)` from AST with line numbers
  defp extract_public_defs(ast) do
    extract_public_defs_acc(ast, [])
    |> Enum.reverse()
  end

  defp extract_public_defs_acc({:def, meta, [{name, _, args} | _]}, acc)
       when is_atom(name) and not is_nil(args) do
    line = Keyword.get(meta, :line, 0)
    arity = length(args)
    [{name, arity, line} | acc]
  end

  defp extract_public_defs_acc({:def, meta, [{name, _, nil} | _]}, acc)
       when is_atom(name) do
    line = Keyword.get(meta, :line, 0)
    [{name, 0, line} | acc]
  end

  defp extract_public_defs_acc({:defdelegate, meta, [{name, _, args} | _]}, acc)
       when is_atom(name) do
    line = Keyword.get(meta, :line, 0)
    arity = if is_list(args), do: length(args), else: 0
    [{name, arity, line} | acc]
  end

  defp extract_public_defs_acc({_op, _meta, children}, acc) when is_list(children) do
    Enum.reduce(children, acc, &extract_public_defs_acc/2)
  end

  defp extract_public_defs_acc({left, right}, acc) do
    acc
    |> then(&extract_public_defs_acc(left, &1))
    |> then(&extract_public_defs_acc(right, &1))
  end

  defp extract_public_defs_acc(list, acc) when is_list(list) do
    Enum.reduce(list, acc, &extract_public_defs_acc/2)
  end

  defp extract_public_defs_acc(_, acc), do: acc

  # Detect `use` declarations to auto-exempt framework callbacks
  defp detect_uses(ast) do
    detect_uses_acc(ast, [])
  end

  defp detect_uses_acc({:use, _, [{:__aliases__, _, parts} | _]}, acc) when is_list(parts) do
    module = Enum.map_join(parts, ".", &to_string/1)
    [module | acc]
  end

  defp detect_uses_acc({_op, _meta, children}, acc) when is_list(children) do
    Enum.reduce(children, acc, &detect_uses_acc/2)
  end

  defp detect_uses_acc({left, right}, acc) do
    acc
    |> then(&detect_uses_acc(left, &1))
    |> then(&detect_uses_acc(right, &1))
  end

  defp detect_uses_acc(list, acc) when is_list(list) do
    Enum.reduce(list, acc, &detect_uses_acc/2)
  end

  defp detect_uses_acc(_, acc), do: acc

  # Detect lines with @impl true
  defp detect_impl_lines(lines) do
    lines
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _idx} -> Regex.match?(~r/@impl\s+true/, line) end)
    |> Enum.map(fn {_line, idx} -> idx end)
    |> MapSet.new()
  end

  # Check if function name is a known callback
  defp is_callback?(name, uses, impl_lines, def_line) do
    # Check explicit @impl true within 3 lines above def
    impl_nearby =
      Enum.any?((def_line - 3)..max(def_line - 1, 1)//1, fn l ->
        MapSet.member?(impl_lines, l)
      end)

    cond do
      impl_nearby ->
        true

      name in @all_callbacks ->
        true

      String.starts_with?(to_string(name), "__") ->
        true

      uses_phoenix_controller?(uses) and name not in ~w(index show new create edit update delete)a ->
        false

      uses_phoenix_controller?(uses) ->
        true

      true ->
        false
    end
  end

  defp uses_phoenix_controller?(uses) when is_list(uses) do
    Enum.any?(uses, fn
      u when is_binary(u) -> String.contains?(u, "Controller")
      _ -> false
    end)
  end

  defp uses_phoenix_controller?(_), do: false

  # Check if function is a defdelegate
  defp is_delegate?(ast, name) do
    is_delegate_acc?(ast, name)
  end

  defp is_delegate_acc?({:defdelegate, _, [{name, _, _} | _]}, name), do: true

  defp is_delegate_acc?({_op, _meta, children}, name) when is_list(children) do
    Enum.any?(children, &is_delegate_acc?(&1, name))
  end

  defp is_delegate_acc?({left, right}, name) do
    is_delegate_acc?(left, name) or is_delegate_acc?(right, name)
  end

  defp is_delegate_acc?(list, name) when is_list(list) do
    Enum.any?(list, &is_delegate_acc?(&1, name))
  end

  defp is_delegate_acc?(_, _name), do: false

  # Scan backwards from def line to find @doc (up to 30 lines for long docstrings)
  defp has_doc?(lines, def_line) do
    scan_backwards_for(lines, def_line, ~r/@doc\s/, 30)
  end

  # Check if @doc is @doc false
  defp has_doc_false?(lines, def_line) do
    scan_backwards_for(lines, def_line, ~r/@doc\s+false/, 30)
  end

  # Scan backwards from def line, find @doc block, check for iex>
  # Stops at another def/defp boundary to avoid cross-contamination
  defp has_doctest?(lines, def_line) do
    doc_start =
      (def_line - 2)..max(0, def_line - 50)//-1
      |> Enum.reduce_while(nil, fn idx, _acc ->
        case Enum.at(lines, idx) do
          nil ->
            {:halt, nil}

          line ->
            cond do
              Regex.match?(~r/@doc\s+~[sS]?"""|\s*@doc\s+"""/, line) ->
                {:halt, idx}

              Regex.match?(~r/^\s+(def|defp|defmacro)\s+[a-z]/, line) ->
                {:halt, nil}

              true ->
                {:cont, nil}
            end
        end
      end)

    if doc_start do
      doc_start..min(def_line - 1, length(lines) - 1)
      |> Enum.any?(fn idx ->
        case Enum.at(lines, idx) do
          nil -> false
          line -> String.contains?(line, "iex>")
        end
      end)
    else
      false
    end
  end

  defp scan_backwards_for(lines, def_line, pattern, window) do
    (def_line - 2)..max(0, def_line - window - 1)//-1
    |> Enum.reduce_while(false, fn idx, _acc ->
      case Enum.at(lines, idx) do
        nil ->
          {:halt, false}

        line ->
          cond do
            Regex.match?(pattern, line) -> {:halt, true}
            # Stop at another def/defp/defmacro (avoid matching previous function's @doc)
            Regex.match?(~r/^\s+(def|defp|defmacro)\s+[a-z]/, line) -> {:halt, false}
            true -> {:cont, false}
          end
      end
    end)
  end
end
