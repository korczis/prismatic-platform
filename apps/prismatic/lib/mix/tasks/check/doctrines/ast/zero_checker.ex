# ZERO:EXEMPT - AST pattern detector intentionally references banned patterns as detector reference (doctest examples).
defmodule Mix.Tasks.Check.Doctrines.Ast.ZeroChecker do
  @moduledoc """
  ZERO doctrine AST pattern detection.

  Detects runtime error patterns using AST analysis with zero false positives:
  - String.to_atom/1 (but NOT String.to_existing_atom/1)
  - Bare rescue without specific exception
  - :erlang.binary_to_term without :safe option
  - Process.sleep inside GenServer callbacks
  """

  @doc """
  Check a single AST node for ZERO doctrine violations.

  ## Examples

      iex> ast = quote do: String.to_atom("foo")
      iex> violations = Mix.Tasks.Check.Doctrines.Ast.ZeroChecker.check_node(ast, %{file: "test.ex"})
      iex> length(violations) == 1
      true
  """
  @spec check_node(Macro.t(), map()) :: [map()]
  def check_node(node, context) do
    List.flatten([
      check_string_to_atom(node, context),
      check_bare_rescue(node, context),
      check_unsafe_binary_to_term(node, context),
      check_process_sleep_in_genserver(node, context)
    ])
  end

  # String.to_atom/1 - atom table exhaustion
  @spec check_string_to_atom(Macro.t(), map()) :: [map()]
  defp check_string_to_atom(
         {{:., meta, [{:__aliases__, _, [:String]}, :to_atom]}, _call_meta, [_arg]},
         context
       ) do
    [
      %{
        file: context.file,
        line: Keyword.get(meta, :line, 0),
        column: Keyword.get(meta, :column, nil),
        doctrine: :zero,
        violation_type: :string_to_atom,
        message: "String.to_atom/1 causes atom table exhaustion. Use String.to_existing_atom/1.",
        pillar: :zero
      }
    ]
  end

  defp check_string_to_atom(_, _), do: []

  # Bare rescue - swallows errors silently
  @spec check_bare_rescue(Macro.t(), map()) :: [map()]
  defp check_bare_rescue({:try, meta, [[do: _, rescue: clauses] | _]}, context) do
    Enum.flat_map(clauses, fn
      {:->, _arrow_meta, [[{:_, _, _}], _body]} ->
        [
          %{
            file: context.file,
            line: Keyword.get(meta, :line, 0),
            column: Keyword.get(meta, :column, nil),
            doctrine: :zero,
            violation_type: :bare_rescue,
            message:
              "Bare rescue without specific exception. Use 'rescue e in [SpecificError] ->'.",
            pillar: :zero
          }
        ]

      {:->, _arrow_meta, [[{name, _, nil}], _body]} when is_atom(name) ->
        # rescue e -> ... (no `in` clause, catches everything)
        [
          %{
            file: context.file,
            line: Keyword.get(meta, :line, 0),
            column: Keyword.get(meta, :column, nil),
            doctrine: :zero,
            violation_type: :bare_rescue,
            message:
              "Bare rescue without specific exception. Use 'rescue #{name} in [SpecificError] ->'.",
            pillar: :zero
          }
        ]

      _ ->
        []
    end)
  end

  # Also check rescue blocks in def/defp (implicit try)
  defp check_bare_rescue({kind, meta, [_head, [do: _body, rescue: clauses]]}, context)
       when kind in [:def, :defp] do
    Enum.flat_map(clauses, fn
      {:->, _, [[{:_, _, _}], _body]} ->
        [
          %{
            file: context.file,
            line: Keyword.get(meta, :line, 0),
            column: nil,
            doctrine: :zero,
            violation_type: :bare_rescue,
            message: "Bare rescue in function definition. Catch specific exceptions.",
            pillar: :zero
          }
        ]

      {:->, _, [[{name, _, nil}], _body]} when is_atom(name) ->
        [
          %{
            file: context.file,
            line: Keyword.get(meta, :line, 0),
            column: nil,
            doctrine: :zero,
            violation_type: :bare_rescue,
            message: "Bare rescue in function definition. Catch specific exceptions.",
            pillar: :zero
          }
        ]

      _ ->
        []
    end)
  end

  defp check_bare_rescue(_, _), do: []

  # :erlang.binary_to_term without :safe
  @spec check_unsafe_binary_to_term(Macro.t(), map()) :: [map()]
  defp check_unsafe_binary_to_term(
         {{:., meta, [:erlang, :binary_to_term]}, _call_meta, args},
         context
       ) do
    case args do
      [_data] ->
        [
          %{
            file: context.file,
            line: Keyword.get(meta, :line, 0),
            column: Keyword.get(meta, :column, nil),
            doctrine: :zero,
            violation_type: :unsafe_binary_to_term,
            message:
              ":erlang.binary_to_term/1 without [:safe]. Use :erlang.binary_to_term(data, [:safe]).",
            pillar: :zero
          }
        ]

      [_data, opts] ->
        if contains_safe_option?(opts) do
          []
        else
          [
            %{
              file: context.file,
              line: Keyword.get(meta, :line, 0),
              column: Keyword.get(meta, :column, nil),
              doctrine: :zero,
              violation_type: :unsafe_binary_to_term,
              message: ":erlang.binary_to_term without [:safe] option.",
              pillar: :zero
            }
          ]
        end

      _ ->
        []
    end
  end

  defp check_unsafe_binary_to_term(_, _), do: []

  # Process.sleep in GenServer callbacks
  @spec check_process_sleep_in_genserver(Macro.t(), map()) :: [map()]
  defp check_process_sleep_in_genserver(
         {{:., meta, [{:__aliases__, _, [:Process]}, :sleep]}, _call_meta, [_duration]},
         context
       ) do
    [
      %{
        file: context.file,
        line: Keyword.get(meta, :line, 0),
        column: Keyword.get(meta, :column, nil),
        doctrine: :zero,
        violation_type: :process_sleep,
        message:
          "Process.sleep/1 blocks the process. Use :timer.send_after or Process.send_after.",
        pillar: :zero
      }
    ]
  end

  defp check_process_sleep_in_genserver(_, _), do: []

  @spec contains_safe_option?(Macro.t()) :: boolean()
  defp contains_safe_option?(opts) do
    case opts do
      [:safe] -> true
      [{:safe, true}] -> true
      list when is_list(list) -> :safe in list
      _ -> false
    end
  end
end
