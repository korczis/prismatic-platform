defmodule PrismaticLogicProlog.Term do
  @moduledoc """
  Prolog term representation and manipulation.

  Supports atoms, variables, numbers, compound terms, lists, and the cut operator.

  ## Term Types

  - **Atoms**: Simple identifiers like `:tom`, `:parent`
  - **Variables**: Pattern variables like `{:var, "X"}`
  - **Numbers**: Integers and floats like `42`, `3.14`
  - **Compounds**: Function-like structures like `{:parent, [:tom, :bob]}`
  - **Lists**: Elixir lists `[1, 2, 3]` or cons cells `[{:var, "H"} | {:var, "T"}]`
  - **Cut**: The cut operator `{:cut}` or `:cut` for pruning the search space

  ## Examples

      iex> alias PrismaticLogicProlog.Term
      iex> Term.atom(:tom)
      {:atom, :tom}

      iex> alias PrismaticLogicProlog.Term
      iex> Term.variable("X")
      {:var, "X"}

      iex> alias PrismaticLogicProlog.Term
      iex> Term.compound(:parent, [:tom, :bob])
      {:compound, :parent, [:tom, :bob]}

      iex> alias PrismaticLogicProlog.Term
      iex> Term.is_variable?({:var, "X"})
      true

      iex> alias PrismaticLogicProlog.Term
      iex> Term.is_variable?({:atom, :tom})
      false

      iex> alias PrismaticLogicProlog.Term
      iex> Term.is_ground?({:atom, :tom})
      true

      iex> alias PrismaticLogicProlog.Term
      iex> Term.is_ground?({:var, "X"})
      false

      iex> alias PrismaticLogicProlog.Term
      iex> Term.variables({:compound, :parent, [{:var, "X"}, {:atom, :bob}]})
      ["X"]

      iex> alias PrismaticLogicProlog.Term
      iex> Term.variables({:compound, :grandparent, [{:var, "X"}, {:var, "Y"}]})
      ["X", "Y"]
  """

  @type atom_term :: {:atom, atom()}
  @type variable :: {:var, String.t()}
  @type number_term :: {:number, number()}
  @type compound :: {:compound, atom(), [t()]}
  @type list_term :: [t()]
  @type cut_term :: {:cut}
  @type t ::
          atom_term()
          | variable()
          | number_term()
          | compound()
          | list_term()
          | cut_term()
          | atom()
          | number()

  @doc """
  Creates an atom term.

  ## Examples

      iex> PrismaticLogicProlog.Term.atom(:tom)
      {:atom, :tom}

      iex> PrismaticLogicProlog.Term.atom(:parent)
      {:atom, :parent}
  """
  @spec atom(atom()) :: atom_term()
  def atom(value) when is_atom(value), do: {:atom, value}

  @doc """
  Creates a variable term.

  ## Examples

      iex> PrismaticLogicProlog.Term.variable("X")
      {:var, "X"}

      iex> PrismaticLogicProlog.Term.variable("Person")
      {:var, "Person"}
  """
  @spec variable(String.t()) :: variable()
  def variable(name) when is_binary(name), do: {:var, name}

  @doc """
  Creates a number term.

  ## Examples

      iex> PrismaticLogicProlog.Term.number(42)
      {:number, 42}

      iex> PrismaticLogicProlog.Term.number(3.14)
      {:number, 3.14}
  """
  @spec number(number()) :: number_term()
  def number(value) when is_number(value), do: {:number, value}

  @doc """
  Creates a compound term.

  ## Examples

      iex> PrismaticLogicProlog.Term.compound(:parent, [:tom, :bob])
      {:compound, :parent, [:tom, :bob]}

      iex> PrismaticLogicProlog.Term.compound(:grandparent, [{:var, "X"}, {:var, "Z"}])
      {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}
  """
  @spec compound(atom(), [t()]) :: compound()
  def compound(functor, args) when is_atom(functor) and is_list(args) do
    {:compound, functor, args}
  end

  @doc """
  Creates a list term.

  ## Examples

      iex> PrismaticLogicProlog.Term.list([1, 2, 3])
      [1, 2, 3]

      iex> PrismaticLogicProlog.Term.list([{:var, "H"}, {:var, "T"}])
      [{:var, "H"}, {:var, "T"}]
  """
  @spec list([t()]) :: list_term()
  def list(elements) when is_list(elements), do: elements

  @doc """
  Creates a cut term.

  The cut operator (!) prunes the search space during SLD resolution,
  preventing backtracking past the clause that contains the cut.

  ## Examples

      iex> PrismaticLogicProlog.Term.cut()
      {:cut}
  """
  @spec cut() :: cut_term()
  def cut, do: {:cut}

  @doc """
  Checks if a term is the cut operator.

  ## Examples

      iex> PrismaticLogicProlog.Term.is_cut?({:cut})
      true

      iex> PrismaticLogicProlog.Term.is_cut?({:atom, :tom})
      false

      iex> PrismaticLogicProlog.Term.is_cut?(:cut)
      true
  """
  @spec is_cut?(t()) :: boolean()
  def is_cut?({:cut}), do: true
  def is_cut?(:cut), do: true
  def is_cut?(_term), do: false

  @doc """
  Checks if a term is a variable.

  ## Examples

      iex> PrismaticLogicProlog.Term.is_variable?({:var, "X"})
      true

      iex> PrismaticLogicProlog.Term.is_variable?({:atom, :tom})
      false

      iex> PrismaticLogicProlog.Term.is_variable?({:number, 42})
      false
  """
  @spec is_variable?(t()) :: boolean()
  def is_variable?({:var, _name}), do: true
  def is_variable?(_term), do: false

  @doc """
  Checks if a term is ground (contains no variables).

  ## Examples

      iex> PrismaticLogicProlog.Term.is_ground?({:atom, :tom})
      true

      iex> PrismaticLogicProlog.Term.is_ground?({:var, "X"})
      false

      iex> PrismaticLogicProlog.Term.is_ground?({:compound, :parent, [:tom, :bob]})
      true

      iex> PrismaticLogicProlog.Term.is_ground?({:compound, :parent, [{:var, "X"}, :bob]})
      false
  """
  @spec is_ground?(t()) :: boolean()
  def is_ground?({:var, _}), do: false
  def is_ground?({:atom, _}), do: true
  def is_ground?({:number, _}), do: true
  def is_ground?({:cut}), do: true
  def is_ground?({:compound, _, args}), do: Enum.all?(args, &is_ground?/1)
  def is_ground?(list) when is_list(list), do: Enum.all?(list, &is_ground?/1)
  def is_ground?(atom) when is_atom(atom), do: true
  def is_ground?(num) when is_number(num), do: true

  @doc """
  Extracts all variable names from a term.

  ## Examples

      iex> PrismaticLogicProlog.Term.variables({:var, "X"})
      ["X"]

      iex> PrismaticLogicProlog.Term.variables({:compound, :parent, [{:var, "X"}, {:atom, :bob}]})
      ["X"]

      iex> PrismaticLogicProlog.Term.variables({:compound, :grandparent, [{:var, "X"}, {:var, "Y"}]})
      ["X", "Y"]

      iex> PrismaticLogicProlog.Term.variables({:atom, :tom})
      []
  """
  @spec variables(t()) :: [String.t()]
  def variables(term) do
    term
    |> collect_variables()
    |> Enum.uniq()
  end

  # Private helper to collect variables recursively
  defp collect_variables({:var, name}), do: [name]
  defp collect_variables({:atom, _}), do: []
  defp collect_variables({:number, _}), do: []
  defp collect_variables({:cut}), do: []
  defp collect_variables({:compound, _, args}), do: Enum.flat_map(args, &collect_variables/1)
  defp collect_variables(list) when is_list(list), do: Enum.flat_map(list, &collect_variables/1)
  defp collect_variables(atom) when is_atom(atom), do: []
  defp collect_variables(num) when is_number(num), do: []

  @doc """
  Normalizes a term to canonical form.

  Converts bare atoms and numbers to tagged form.

  ## Examples

      iex> PrismaticLogicProlog.Term.normalize(:tom)
      {:atom, :tom}

      iex> PrismaticLogicProlog.Term.normalize(42)
      {:number, 42}

      iex> PrismaticLogicProlog.Term.normalize({:var, "X"})
      {:var, "X"}
  """
  @spec normalize(t()) :: t()
  def normalize({:cut} = term), do: term
  def normalize({:atom, _} = term), do: term
  def normalize({:var, _} = term), do: term
  def normalize({:number, _} = term), do: term

  def normalize({:compound, functor, args}),
    do: {:compound, functor, Enum.map(args, &normalize/1)}

  # Handle improper lists (cons cells) - e.g., [H|T] where T is a variable
  # This pattern MUST come before the proper list pattern to catch cons cells
  def normalize([head | tail]) when not is_list(tail) do
    [normalize(head) | normalize(tail)]
  end

  # Handle proper lists with standard Enum.map
  def normalize(list) when is_list(list), do: Enum.map(list, &normalize/1)
  def normalize(:cut), do: {:cut}
  def normalize(atom) when is_atom(atom), do: {:atom, atom}
  def normalize(num) when is_number(num), do: {:number, num}

  @doc """
  Compares two terms for structural equality.

  ## Examples

      iex> PrismaticLogicProlog.Term.equal?({:atom, :tom}, {:atom, :tom})
      true

      iex> PrismaticLogicProlog.Term.equal?({:atom, :tom}, {:atom, :bob})
      false

      iex> PrismaticLogicProlog.Term.equal?({:var, "X"}, {:var, "X"})
      true
  """
  @spec equal?(t(), t()) :: boolean()
  def equal?(term1, term2), do: normalize(term1) == normalize(term2)
end
