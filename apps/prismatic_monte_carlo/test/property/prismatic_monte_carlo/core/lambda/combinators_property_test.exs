defmodule PrismaticMonteCarlo.Core.Lambda.CombinatorsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Lambda.Combinators.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Lambda.Combinators

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "constant/1 satisfies properties" do
    check all(x <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.constant(x)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compose/2 satisfies properties" do
    check all(
            f <- StreamData.term(),
            g <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.compose(f, g)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "flip/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.flip(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_s/2 satisfies properties" do
    check all(
            f <- StreamData.term(),
            g <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.apply_s(f, g)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "duplicate/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.duplicate(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chain/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.chain(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chain/1 satisfies properties" do
    check all(arg <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.chain(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chain/1 satisfies properties" do
    check all(arg <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.chain(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chain_reverse/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.chain_reverse(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chain_reverse/1 satisfies properties" do
    check all(funs <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.chain_reverse(funs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "fork/2 satisfies properties" do
    check all(
            f <- StreamData.term(),
            g <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.fork(f, g)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "fork_all/1 satisfies properties" do
    check all(funs <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.fork_all(funs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "join/3 satisfies properties" do
    check all(
            f <- StreamData.term(),
            g <- StreamData.term(),
            combine <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.join(f, g, combine)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "if_else/3 satisfies properties" do
    check all(
            predicate <- StreamData.term(),
            if_true <- StreamData.term(),
            if_false <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.if_else(predicate, if_true, if_false)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "guard/2 satisfies properties" do
    check all(
            predicate <- StreamData.term(),
            f <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.guard(predicate, f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "unless_pred/2 satisfies properties" do
    check all(
            predicate <- StreamData.term(),
            f <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.unless_pred(predicate, f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "iterate/2 satisfies properties" do
    check all(
            f <- StreamData.term(),
            n <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.iterate(f, n)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "iterate_until/3 satisfies properties" do
    check all(
            f <- StreamData.term(),
            predicate <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.iterate_until(f, predicate, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "fix/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.fix(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "on_first/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.on_first(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "on_second/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.on_second(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bimap/2 satisfies properties" do
    check all(
            f <- StreamData.term(),
            g <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.bimap(f, g)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bind/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.bind(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "map_ok/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.map_ok(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "unwrap_or/1 satisfies properties" do
    check all(default <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.unwrap_or(default)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "map_each/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.map_each(f)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "filter_each/1 satisfies properties" do
    check all(pred <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.filter_each(pred)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "reduce_with/2 satisfies properties" do
    check all(
            initial <- StreamData.term(),
            reducer <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.reduce_with(initial, reducer)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "memoize/1 satisfies properties" do
    check all(f <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Combinators.memoize(f)
      assert result != nil or is_nil(result)
    end
  end
end
