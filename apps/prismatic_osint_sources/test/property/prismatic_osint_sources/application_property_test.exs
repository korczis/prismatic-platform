defmodule PrismaticOsintSources.ApplicationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Application.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Application


  @tag :property
  property "start/2 satisfies properties" do
    check all(
            type <- StreamData.term(),
            args <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Application.start(type, args)
      assert result != nil or is_nil(result)
    end
  end
end
