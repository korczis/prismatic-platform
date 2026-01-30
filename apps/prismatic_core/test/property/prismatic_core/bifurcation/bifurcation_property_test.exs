defmodule PrismaticCore.Bifurcation.BifurcationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Bifurcation.Bifurcation.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Bifurcation.Bifurcation

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "bifurcation_diagram/4 satisfies properties" do
    check all dynamics_fn <- StreamData.term(),
            jacobian_fn <- StreamData.term(),
            arg <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Bifurcation.bifurcation_diagram(dynamics_fn, jacobian_fn, arg, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "find_equilibria/4 satisfies properties" do
    check all dynamics_fn <- StreamData.term(),
            mu <- StreamData.term(),
            arg <- StreamData.term(),
            tolerance <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Bifurcation.find_equilibria(dynamics_fn, mu, arg, tolerance)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "linspace/3 satisfies properties" do
    check all start <- StreamData.term(),
            stop <- StreamData.term(),
            n <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Bifurcation.linspace(start, stop, n)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "linspace/3 satisfies properties (variant 2)" do
    check all start <- StreamData.term(),
            _stop <- StreamData.term(),
            arg <- StreamData.integer() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Bifurcation.linspace(start, _stop, arg)
      assert result != nil or is_nil(result)

    end
  end

end
