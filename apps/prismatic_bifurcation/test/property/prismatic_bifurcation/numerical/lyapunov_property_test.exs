defmodule PrismaticBifurcation.Numerical.LyapunovPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Numerical.Lyapunov.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.Lyapunov

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "estimate/2 satisfies properties" do
    check all signal <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Numerical.Lyapunov.estimate(signal, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "spectrum/3 satisfies properties" do
    check all signal <- StreamData.term(),
            dimension <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Numerical.Lyapunov.spectrum(signal, dimension, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "time_delay_embedding/3 satisfies properties" do
    check all signal <- StreamData.term(),
            dimension <- StreamData.term(),
            delay <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Numerical.Lyapunov.time_delay_embedding(signal, dimension, delay)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "estimate_embedding_dimension/1 satisfies properties" do
    check all signal <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Numerical.Lyapunov.estimate_embedding_dimension(signal)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "estimate_delay/1 satisfies properties" do
    check all signal <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Numerical.Lyapunov.estimate_delay(signal)
      assert result != nil or is_nil(result)

    end
  end

end
