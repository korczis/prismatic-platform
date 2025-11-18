defmodule PrismaticLogicProlog.Property.TermPropertyTest do
  @moduledoc """
  Property-based tests for Term module.
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticLogicProlog.Term

  @moduletag :property

  # Generators

  defp atom_gen do
    oneof([
      constant(:tom),
      constant(:bob),
      constant(:alice),
      constant(:parent),
      constant(:child)
    ])
  end

  defp var_gen do
    oneof([
      constant("X"),
      constant("Y"),
      constant("Z"),
      constant("A"),
      constant("B")
    ])
  end

  defp number_gen do
    oneof([
      integer(),
      float()
    ])
  end

  defp simple_term_gen do
    oneof([
      {:atom, atom_gen()},
      {:var, var_gen()},
      {:number, number_gen()}
    ])
  end

  defp compound_term_gen(depth \\ 2) do
    if depth <= 0 do
      simple_term_gen()
    else
      {
        :compound,
        atom_gen(),
        list(simple_term_gen(), max_length: 3)
      }
    end
  end

  defp term_gen(depth \\ 2) do
    if depth <= 0 do
      simple_term_gen()
    else
      frequency([
        {5, simple_term_gen()},
        {2, compound_term_gen(depth - 1)},
        {2, list(simple_term_gen(), max_length: 5)}
      ])
    end
  end

  # Properties

  property "atom creation is idempotent" do
    forall a <- atom_gen() do
      term1 = Term.atom(a)
      term2 = Term.atom(a)
      term1 == term2
    end
  end

  property "variable creation preserves name" do
    forall var_name <- var_gen() do
      {:var, name} = Term.variable(var_name)
      name == var_name
    end
  end

  property "number creation preserves value" do
    forall n <- number_gen() do
      {:number, value} = Term.number(n)
      value == n
    end
  end

  property "compound creation preserves functor and args" do
    forall {functor, args} <- {atom_gen(), list(simple_term_gen(), max_length: 3)} do
      {:compound, f, a} = Term.compound(functor, args)
      f == functor and a == args
    end
  end

  property "is_variable? is consistent" do
    forall term <- term_gen() do
      case term do
        {:var, _} -> Term.is_variable?(term) == true
        _ -> Term.is_variable?(term) == false
      end
    end
  end

  property "is_ground? detects variables correctly" do
    forall term <- simple_term_gen() do
      case term do
        {:var, _} -> Term.is_ground?(term) == false
        _ -> Term.is_ground?(term) == true
      end
    end
  end

  property "variables/1 returns all unique variables" do
    forall term <- term_gen() do
      vars = Term.variables(term)
      # All returned values should be unique
      vars == Enum.uniq(vars)
    end
  end

  property "normalize is idempotent" do
    forall term <- term_gen() do
      normalized_once = Term.normalize(term)
      normalized_twice = Term.normalize(normalized_once)
      normalized_once == normalized_twice
    end
  end

  property "equal? is reflexive" do
    forall term <- term_gen() do
      Term.equal?(term, term) == true
    end
  end

  property "equal? is symmetric" do
    forall {t1, t2} <- {term_gen(), term_gen()} do
      Term.equal?(t1, t2) == Term.equal?(t2, t1)
    end
  end

  property "equal? is transitive for equal terms" do
    forall term <- term_gen() do
      # If t1 == t2 and t2 == t3, then t1 == t3
      # Using same term for all three (trivial case)
      t1 = term
      t2 = term
      t3 = term

      # Since we're using the same term for all three, this should always be true
      Term.equal?(t1, t2) and Term.equal?(t2, t3) and Term.equal?(t1, t3)
    end
  end

  property "normalization preserves semantic equality" do
    forall term <- term_gen() do
      normalized = Term.normalize(term)
      Term.equal?(term, normalized)
    end
  end
end
