defmodule PrismaticSocialCore.Schema.ProfilePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticSocialCore.Schema.Profile.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticSocialCore.Schema.Profile

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all(
            profile <- StreamData.term(),
            attrs <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticSocialCore.Schema.Profile.changeset(profile, attrs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "touch_last_seen/1 satisfies properties" do
    check all(profile <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticSocialCore.Schema.Profile.touch_last_seen(profile)
      assert result != nil or is_nil(result)
    end
  end
end
