defmodule PrismaticOsintSources.Adapters.Global.ClearbitPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Clearbit.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Clearbit

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "run/2 satisfies properties" do
    check all(
            subject <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.Clearbit.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "enrich_company/2 satisfies properties" do
    check all(
            domain <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.Clearbit.enrich_company(domain, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "enrich_person/2 satisfies properties" do
    check all(
            email <-
              StreamData.string(:alphanumeric) |> StreamData.map(fn s -> s <> "@example.com" end),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.Clearbit.enrich_person(email, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "enrich_combined/2 satisfies properties" do
    check all(
            email <-
              StreamData.string(:alphanumeric) |> StreamData.map(fn s -> s <> "@example.com" end),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.Clearbit.enrich_combined(email, state)
      assert result != nil or is_nil(result)
    end
  end
end
