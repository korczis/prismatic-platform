defprotocol PrismaticMycelialNx.Core.Protocols.Composable do
  @moduledoc """
  Protocol for functional composition.

  Enables entities to be composed together following algebraic
  principles (monoid-like operations).

  ## Algebraic Properties

  Implementations should satisfy:

  1. **Associativity**: `compose(compose(a, b), c) == compose(a, compose(b, c))`
  2. **Identity**: `compose(a, identity(a)) == a`

  ## Usage

      defimpl PrismaticMycelialNx.Core.Protocols.Composable, for: MyApp.Transform do
        def compose(t1, t2) do
          %Transform{operations: t1.operations ++ t2.operations}
        end

        def identity(_t), do: %Transform{operations: []}

        def inverse(%Transform{operations: ops}) do
          %Transform{operations: Enum.map(ops, &invert_op/1) |> Enum.reverse()}
        end
      end

  ## Flow Integration

      transforms
      |> Flow.from_enumerable()
      |> Flow.reduce(fn -> Composable.identity(hd(transforms)) end, &Composable.compose/2)
  """

  @doc """
  Composes two entities into one.

  ## Parameters

  - `entity1` - First entity
  - `entity2` - Second entity

  ## Returns

  Composed entity.

  ## Examples

      iex> Composable.compose(%Transform{ops: [:a]}, %Transform{ops: [:b]})
      %Transform{ops: [:a, :b]}
  """
  @spec compose(t(), t()) :: t()
  def compose(entity1, entity2)

  @doc """
  Returns the identity element for this type.

  The identity element, when composed with any other element,
  returns that element unchanged.

  ## Returns

  Identity element of the same type.

  ## Examples

      iex> t = %Transform{ops: [:a]}
      iex> Composable.compose(t, Composable.identity(t))
      %Transform{ops: [:a]}
  """
  @spec identity(t()) :: t()
  def identity(entity)

  @doc """
  Returns the inverse element, if it exists.

  The inverse, when composed with the original, produces the identity.

  ## Returns

  Inverse element, or `nil` if no inverse exists.

  ## Examples

      iex> t = %Transform{ops: [:rotate_90]}
      iex> inv = Composable.inverse(t)
      iex> Composable.compose(t, inv)
      %Transform{ops: []}  # identity
  """
  @spec inverse(t()) :: t() | nil
  def inverse(entity)
end

# Default implementation for Map
defimpl PrismaticMycelialNx.Core.Protocols.Composable, for: Map do
  def compose(map1, map2) do
    Map.merge(map1, map2)
  end

  def identity(_map), do: %{}

  def inverse(_map), do: nil
end

# Implementation for List
defimpl PrismaticMycelialNx.Core.Protocols.Composable, for: List do
  def compose(list1, list2) do
    list1 ++ list2
  end

  def identity(_list), do: []

  def inverse(_list), do: nil
end

# Implementation for Function (1-arity)
defimpl PrismaticMycelialNx.Core.Protocols.Composable, for: Function do
  def compose(f1, f2) do
    fn x -> f2.(f1.(x)) end
  end

  def identity(_f), do: fn x -> x end

  def inverse(_f), do: nil
end
