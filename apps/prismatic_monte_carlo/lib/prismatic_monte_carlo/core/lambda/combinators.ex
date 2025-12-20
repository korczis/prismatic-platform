defmodule PrismaticMonteCarlo.Core.Lambda.Combinators do
  @moduledoc """
  Pure function combinators for Monte Carlo simulations.

  Lambda-calculus inspired composition primitives that enable building
  complex transformations from simple, reusable building blocks.

  ## Overview

  This module provides classic combinators from lambda calculus:

  - **I (Identity)**: `Ix = x` - Returns input unchanged
  - **K (Constant)**: `Kxy = x` - Returns first argument, ignores second
  - **B (Compose)**: `Bfgx = f(g(x))` - Function composition
  - **C (Flip)**: `Cfxy = fyx` - Flips argument order
  - **S (Starling)**: `Sfgx = fx(gx)` - Applies two functions to same input
  - **W (Duplicate)**: `Wfx = fxx` - Duplicates argument

  ## Usage

      iex> alias PrismaticMonteCarlo.Core.Lambda.Combinators, as: C
      iex> id = C.identity()
      iex> id.(42)
      42

      iex> always_five = C.constant(5)
      iex> always_five.(:anything)
      5

      iex> double = fn x -> x * 2 end
      iex> add_one = fn x -> x + 1 end
      iex> double_then_add = C.compose(add_one, double)
      iex> double_then_add.(5)
      11

  ## Theoretical Background

  These combinators form a complete basis for computation (SK calculus).
  In Monte Carlo context, they enable:

  - Building transformation pipelines declaratively
  - Composing sampling and analysis functions
  - Creating reusable statistical function factories
  """

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Unary function type"
  @type unary :: (any() -> any())

  @typedoc "Binary function type"
  @type binary_fun :: (any(), any() -> any())

  @typedoc "Curried binary function type"
  @type curried_binary :: (any() -> (any() -> any()))

  # ===========================================================================
  # Core Combinators
  # ===========================================================================

  @doc """
  Identity combinator: I = \\x.x

  Returns a function that returns its input unchanged.
  Useful as a default transformation or placeholder.

  ## Examples

      iex> id = PrismaticMonteCarlo.Core.Lambda.Combinators.identity()
      iex> id.(42)
      42

      iex> id = PrismaticMonteCarlo.Core.Lambda.Combinators.identity()
      iex> id.(:anything)
      :anything
  """
  @spec identity() :: unary()
  def identity, do: fn x -> x end

  @doc """
  Constant combinator: K = \\x.\\y.x

  Returns a function that always returns the given value,
  ignoring its input. Useful for default values in pipelines.

  ## Examples

      iex> always_zero = PrismaticMonteCarlo.Core.Lambda.Combinators.constant(0)
      iex> always_zero.(:ignored)
      0

      iex> default_stats = PrismaticMonteCarlo.Core.Lambda.Combinators.constant(%{mean: 0, variance: 1})
      iex> default_stats.(nil)
      %{mean: 0, variance: 1}
  """
  @spec constant(any()) :: unary()
  def constant(x), do: fn _ -> x end

  @doc """
  Compose combinator: B = \\f.\\g.\\x.f(g(x))

  Composes two functions, applying the second function first.
  The bread and butter of functional composition.

  ## Examples

      iex> double = fn x -> x * 2 end
      iex> square = fn x -> x * x end
      iex> double_square = PrismaticMonteCarlo.Core.Lambda.Combinators.compose(double, square)
      iex> double_square.(3)
      18

      iex> log = &:math.log/1
      iex> abs_fn = &abs/1
      iex> log_abs = PrismaticMonteCarlo.Core.Lambda.Combinators.compose(log, abs_fn)
      iex> log_abs.(-10) |> Float.round(4)
      2.3026
  """
  @spec compose(unary(), unary()) :: unary()
  def compose(f, g), do: fn x -> f.(g.(x)) end

  @doc """
  Flip combinator: C = \\f.\\x.\\y.f(y)(x)

  Flips the order of arguments to a binary function.
  Useful for partial application with the "wrong" argument.

  ## Examples

      iex> subtract = fn a, b -> a - b end
      iex> reverse_subtract = PrismaticMonteCarlo.Core.Lambda.Combinators.flip(subtract)
      iex> reverse_subtract.(3, 10)
      7

      iex> divide = fn a, b -> a / b end
      iex> flipped_divide = PrismaticMonteCarlo.Core.Lambda.Combinators.flip(divide)
      iex> flipped_divide.(2, 10)
      5.0
  """
  @spec flip(binary_fun()) :: binary_fun()
  def flip(f), do: fn x, y -> f.(y, x) end

  @doc """
  Starling combinator: S = \\f.\\g.\\x.f(x)(g(x))

  Applies two functions to the same input, then combines results.
  The curried function `f` receives `x` and then `g(x)`.

  ## Examples

      iex> f = fn x -> fn y -> x + y end end
      iex> g = fn x -> x * 2 end
      iex> s = PrismaticMonteCarlo.Core.Lambda.Combinators.apply_s(f, g)
      iex> s.(5)  # f(5)(g(5)) = f(5)(10) = 5 + 10
      15
  """
  @spec apply_s(curried_binary(), unary()) :: unary()
  def apply_s(f, g), do: fn x -> f.(x).(g.(x)) end

  @doc """
  Duplicate combinator: W = \\f.\\x.f(x)(x)

  Applies a curried function to the same argument twice.
  Useful for functions that need the same value in both positions.

  ## Examples

      iex> add_curried = fn x -> fn y -> x + y end end
      iex> double = PrismaticMonteCarlo.Core.Lambda.Combinators.duplicate(add_curried)
      iex> double.(5)  # add_curried(5)(5) = 5 + 5
      10

      iex> mul_curried = fn x -> fn y -> x * y end end
      iex> square = PrismaticMonteCarlo.Core.Lambda.Combinators.duplicate(mul_curried)
      iex> square.(7)
      49
  """
  @spec duplicate(curried_binary()) :: unary()
  def duplicate(f), do: fn x -> f.(x).(x) end

  # ===========================================================================
  # Higher-Order Combinators
  # ===========================================================================

  @doc """
  Chain multiple functions into a single composed function.

  Applies functions from left to right (first function in list
  is applied first). This is the reverse of traditional
  mathematical composition order.

  ## Examples

      iex> add_one = fn x -> x + 1 end
      iex> double = fn x -> x * 2 end
      iex> square = fn x -> x * x end
      iex> pipeline = PrismaticMonteCarlo.Core.Lambda.Combinators.chain([add_one, double, square])
      iex> pipeline.(3)  # ((3 + 1) * 2)^2 = 64
      64

      iex> empty = PrismaticMonteCarlo.Core.Lambda.Combinators.chain([])
      iex> empty.(42)
      42
  """
  @spec chain([unary()]) :: unary()
  def chain([]), do: identity()
  def chain([f]), do: f
  def chain([f | rest]), do: compose(chain(rest), f)

  @doc """
  Chain functions in reverse order (mathematical composition order).

  Applies functions from right to left (last function in list
  is applied first). This matches the traditional `f . g . h`
  mathematical notation.

  ## Examples

      iex> add_one = fn x -> x + 1 end
      iex> double = fn x -> x * 2 end
      iex> square = fn x -> x * x end
      iex> composed = PrismaticMonteCarlo.Core.Lambda.Combinators.chain_reverse([add_one, double, square])
      iex> composed.(3)  # (3^2 * 2) + 1 = 19
      19
  """
  @spec chain_reverse([unary()]) :: unary()
  def chain_reverse([]), do: identity()
  def chain_reverse(funs), do: chain(Enum.reverse(funs))

  @doc """
  Fork: apply two functions to the same input, return both results.

  Creates a function that applies both `f` and `g` to its input
  and returns the results as a tuple.

  ## Examples

      iex> add_one = fn x -> x + 1 end
      iex> square = fn x -> x * x end
      iex> both = PrismaticMonteCarlo.Core.Lambda.Combinators.fork(add_one, square)
      iex> both.(5)
      {6, 25}

      iex> mean = fn samples -> Enum.sum(samples) / length(samples) end
      iex> count = fn samples -> length(samples) end
      iex> stats = PrismaticMonteCarlo.Core.Lambda.Combinators.fork(mean, count)
      iex> stats.([1, 2, 3, 4, 5])
      {3.0, 5}
  """
  @spec fork(unary(), unary()) :: (any() -> {any(), any()})
  def fork(f, g), do: fn x -> {f.(x), g.(x)} end

  @doc """
  Fork with multiple functions, returning a list of results.

  ## Examples

      iex> fns = [fn x -> x + 1 end, fn x -> x * 2 end, fn x -> x * x end]
      iex> multi = PrismaticMonteCarlo.Core.Lambda.Combinators.fork_all(fns)
      iex> multi.(5)
      [6, 10, 25]
  """
  @spec fork_all([unary()]) :: (any() -> [any()])
  def fork_all(funs), do: fn x -> Enum.map(funs, fn f -> f.(x) end) end

  @doc """
  Join: apply two functions to same input, combine results with binary function.

  A more powerful version of fork that allows custom combination
  of the two results.

  ## Examples

      iex> sum_fn = fn samples -> Enum.sum(samples) end
      iex> count_fn = fn samples -> length(samples) end
      iex> divide = fn a, b -> a / b end
      iex> mean = PrismaticMonteCarlo.Core.Lambda.Combinators.join(sum_fn, count_fn, divide)
      iex> mean.([1, 2, 3, 4, 5])
      3.0

      iex> min_fn = fn samples -> Enum.min(samples) end
      iex> max_fn = fn samples -> Enum.max(samples) end
      iex> range_fn = fn min, max -> max - min end
      iex> range = PrismaticMonteCarlo.Core.Lambda.Combinators.join(min_fn, max_fn, range_fn)
      iex> range.([1, 5, 3, 9, 2])
      8
  """
  @spec join(unary(), unary(), binary_fun()) :: unary()
  def join(f, g, combine), do: fn x -> combine.(f.(x), g.(x)) end

  # ===========================================================================
  # Conditional Combinators
  # ===========================================================================

  @doc """
  Conditional combinator: applies different functions based on predicate.

  ## Examples

      iex> is_positive = fn x -> x > 0 end
      iex> negate = fn x -> -x end
      iex> id = fn x -> x end
      iex> abs_like = PrismaticMonteCarlo.Core.Lambda.Combinators.if_else(is_positive, id, negate)
      iex> abs_like.(5)
      5
      iex> abs_like.(-5)
      5
  """
  @spec if_else((any() -> boolean()), unary(), unary()) :: unary()
  def if_else(predicate, if_true, if_false) do
    fn x ->
      if predicate.(x), do: if_true.(x), else: if_false.(x)
    end
  end

  @doc """
  Guard combinator: applies function only if predicate is true, otherwise identity.

  ## Examples

      iex> is_positive = fn x -> x > 0 end
      iex> double = fn x -> x * 2 end
      iex> double_if_positive = PrismaticMonteCarlo.Core.Lambda.Combinators.guard(is_positive, double)
      iex> double_if_positive.(5)
      10
      iex> double_if_positive.(-5)
      -5
  """
  @spec guard((any() -> boolean()), unary()) :: unary()
  def guard(predicate, f), do: if_else(predicate, f, identity())

  @doc """
  Unless combinator: applies function only if predicate is false.

  ## Examples

      iex> is_zero = fn x -> x == 0 end
      iex> reciprocal = fn x -> 1 / x end
      iex> safe_reciprocal = PrismaticMonteCarlo.Core.Lambda.Combinators.unless_pred(is_zero, reciprocal)
      iex> safe_reciprocal.(5)
      0.2
      iex> safe_reciprocal.(0)
      0
  """
  @spec unless_pred((any() -> boolean()), unary()) :: unary()
  def unless_pred(predicate, f), do: if_else(predicate, identity(), f)

  # ===========================================================================
  # Iteration Combinators
  # ===========================================================================

  @doc """
  Apply function n times.

  ## Examples

      iex> double = fn x -> x * 2 end
      iex> times_3 = PrismaticMonteCarlo.Core.Lambda.Combinators.iterate(double, 3)
      iex> times_3.(1)  # 1 -> 2 -> 4 -> 8
      8

      iex> add_one = fn x -> x + 1 end
      iex> add_five = PrismaticMonteCarlo.Core.Lambda.Combinators.iterate(add_one, 5)
      iex> add_five.(0)
      5
  """
  @spec iterate(unary(), non_neg_integer()) :: unary()
  def iterate(f, n) when n >= 0 do
    fn x ->
      Enum.reduce(1..max(n, 1), x, fn
        _, acc when n == 0 -> acc
        _, acc -> f.(acc)
      end)
    end
  end

  @doc """
  Apply function until predicate becomes true.

  ## Options

  - `:max_iterations` - Maximum number of iterations (default: 1000)

  ## Examples

      iex> halve = fn x -> x / 2 end
      iex> below_one = fn x -> x < 1 end
      iex> halve_until_small = PrismaticMonteCarlo.Core.Lambda.Combinators.iterate_until(halve, below_one)
      iex> result = halve_until_small.(100)
      iex> result < 1
      true
  """
  @spec iterate_until(unary(), (any() -> boolean()), keyword()) :: unary()
  def iterate_until(f, predicate, opts \\ []) do
    max_iter = Keyword.get(opts, :max_iterations, 1000)

    fn x ->
      iterate_loop(x, f, predicate, 0, max_iter)
    end
  end

  defp iterate_loop(x, f, predicate, count, max) do
    cond do
      predicate.(x) -> x
      count >= max -> x
      true -> iterate_loop(f.(x), f, predicate, count + 1, max)
    end
  end

  @doc """
  Fixed point combinator (Y combinator adaptation).

  Enables recursive anonymous functions.

  ## Examples

      iex> factorial_gen = fn f ->
      ...>   fn
      ...>     0 -> 1
      ...>     n -> n * f.(n - 1)
      ...>   end
      ...> end
      iex> factorial = PrismaticMonteCarlo.Core.Lambda.Combinators.fix(factorial_gen)
      iex> factorial.(5)
      120
  """
  @spec fix((unary() -> unary())) :: unary()
  def fix(f) do
    fn x ->
      g = fn g_inner -> f.(fn y -> g_inner.(g_inner).(y) end) end
      g.(g).(x)
    end
  end

  # ===========================================================================
  # Tuple Combinators
  # ===========================================================================

  @doc """
  First: extract first element of a tuple.

  ## Examples

      iex> fst = PrismaticMonteCarlo.Core.Lambda.Combinators.first()
      iex> fst.({:ok, "value"})
      :ok
  """
  @spec first() :: (tuple() -> any())
  def first, do: fn tuple -> elem(tuple, 0) end

  @doc """
  Second: extract second element of a tuple.

  ## Examples

      iex> snd = PrismaticMonteCarlo.Core.Lambda.Combinators.second()
      iex> snd.({:ok, "value"})
      "value"
  """
  @spec second() :: (tuple() -> any())
  def second, do: fn tuple -> elem(tuple, 1) end

  @doc """
  Apply a function to the first element of a tuple.

  ## Examples

      iex> double = fn x -> x * 2 end
      iex> map_first = PrismaticMonteCarlo.Core.Lambda.Combinators.on_first(double)
      iex> map_first.({5, "keep"})
      {10, "keep"}
  """
  @spec on_first(unary()) :: (tuple() -> tuple())
  def on_first(f), do: fn {a, b} -> {f.(a), b} end

  @doc """
  Apply a function to the second element of a tuple.

  ## Examples

      iex> upcase = &String.upcase/1
      iex> map_second = PrismaticMonteCarlo.Core.Lambda.Combinators.on_second(upcase)
      iex> map_second.({5, "hello"})
      {5, "HELLO"}
  """
  @spec on_second(unary()) :: (tuple() -> tuple())
  def on_second(f), do: fn {a, b} -> {a, f.(b)} end

  @doc """
  Apply different functions to each element of a pair.

  ## Examples

      iex> double = fn x -> x * 2 end
      iex> negate = fn x -> -x end
      iex> bimap = PrismaticMonteCarlo.Core.Lambda.Combinators.bimap(double, negate)
      iex> bimap.({5, 3})
      {10, -3}
  """
  @spec bimap(unary(), unary()) :: ({any(), any()} -> {any(), any()})
  def bimap(f, g), do: fn {a, b} -> {f.(a), g.(b)} end

  # ===========================================================================
  # Monadic Combinators (Result/Option patterns)
  # ===========================================================================

  @doc """
  Bind/flatMap for {:ok, value} | {:error, reason} results.

  ## Examples

      iex> safe_sqrt = fn x -> if x >= 0, do: {:ok, :math.sqrt(x)}, else: {:error, :negative} end
      iex> bound = PrismaticMonteCarlo.Core.Lambda.Combinators.bind(safe_sqrt)
      iex> bound.({:ok, 16})
      {:ok, 4.0}
      iex> bound.({:ok, -1})
      {:error, :negative}
      iex> bound.({:error, :already_failed})
      {:error, :already_failed}
  """
  @spec bind((any() -> {:ok, any()} | {:error, any()})) ::
          ({:ok, any()} | {:error, any()} -> {:ok, any()} | {:error, any()})
  def bind(f) do
    fn
      {:ok, value} -> f.(value)
      {:error, _} = err -> err
    end
  end

  @doc """
  Map over {:ok, value} results.

  ## Examples

      iex> double = fn x -> x * 2 end
      iex> mapped = PrismaticMonteCarlo.Core.Lambda.Combinators.map_ok(double)
      iex> mapped.({:ok, 5})
      {:ok, 10}
      iex> mapped.({:error, :failed})
      {:error, :failed}
  """
  @spec map_ok(unary()) :: ({:ok, any()} | {:error, any()} -> {:ok, any()} | {:error, any()})
  def map_ok(f) do
    fn
      {:ok, value} -> {:ok, f.(value)}
      {:error, _} = err -> err
    end
  end

  @doc """
  Unwrap {:ok, value} with default on error.

  ## Examples

      iex> with_default = PrismaticMonteCarlo.Core.Lambda.Combinators.unwrap_or(0)
      iex> with_default.({:ok, 42})
      42
      iex> with_default.({:error, :reason})
      0
  """
  @spec unwrap_or(any()) :: ({:ok, any()} | {:error, any()} -> any())
  def unwrap_or(default) do
    fn
      {:ok, value} -> value
      {:error, _} -> default
    end
  end

  # ===========================================================================
  # List/Enumerable Combinators
  # ===========================================================================

  @doc """
  Curry Enum.map for use in pipelines.

  ## Examples

      iex> double_all = PrismaticMonteCarlo.Core.Lambda.Combinators.map_each(fn x -> x * 2 end)
      iex> double_all.([1, 2, 3])
      [2, 4, 6]
  """
  @spec map_each(unary()) :: ([any()] -> [any()])
  def map_each(f), do: fn list -> Enum.map(list, f) end

  @doc """
  Curry Enum.filter for use in pipelines.

  ## Examples

      iex> keep_positive = PrismaticMonteCarlo.Core.Lambda.Combinators.filter_each(fn x -> x > 0 end)
      iex> keep_positive.([-1, 2, -3, 4])
      [2, 4]
  """
  @spec filter_each((any() -> boolean())) :: ([any()] -> [any()])
  def filter_each(pred), do: fn list -> Enum.filter(list, pred) end

  @doc """
  Curry Enum.reduce for use in pipelines.

  ## Examples

      iex> sum_all = PrismaticMonteCarlo.Core.Lambda.Combinators.reduce_with(0, fn x, acc -> x + acc end)
      iex> sum_all.([1, 2, 3, 4, 5])
      15
  """
  @spec reduce_with(any(), (any(), any() -> any())) :: ([any()] -> any())
  def reduce_with(initial, reducer), do: fn list -> Enum.reduce(list, initial, reducer) end

  # ===========================================================================
  # Memoization
  # ===========================================================================

  @doc """
  Create a memoized version of a function using an ETS table.

  WARNING: This creates a new ETS table. Use sparingly and ensure
  proper cleanup with the returned cleanup function.

  Returns `{memoized_fn, cleanup_fn}`.

  ## Examples

      iex> expensive_fn = fn x -> :timer.sleep(1); x * x end
      iex> {memoized, cleanup} = PrismaticMonteCarlo.Core.Lambda.Combinators.memoize(expensive_fn)
      iex> memoized.(5)  # Slow first time
      25
      iex> memoized.(5)  # Fast from cache
      25
      iex> cleanup.()
      :ok
  """
  @spec memoize(unary()) :: {unary(), (() -> :ok)}
  def memoize(f) do
    table = :ets.new(:memoize_cache, [:set, :private])

    memoized = fn x ->
      case :ets.lookup(table, x) do
        [{^x, result}] ->
          result

        [] ->
          result = f.(x)
          :ets.insert(table, {x, result})
          result
      end
    end

    cleanup = fn ->
      :ets.delete(table)
      :ok
    end

    {memoized, cleanup}
  end
end
