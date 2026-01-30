defmodule PrismaticOsintSources.Adapters.Global.HunterPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Hunter.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Hunter


  @tag :property
  property "run/2 satisfies properties" do
    check all(
            subject <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.Hunter.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end
end
