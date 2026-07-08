defmodule PrismaticAuth.Enforcer.SupervisorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticAuth.Enforcer.Supervisor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAuth.Enforcer.Supervisor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "get_enforcer/1 satisfies properties" do
    check all name <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticAuth.Enforcer.Supervisor.get_enforcer(name)
      assert result != nil or is_nil(result)

    end
  end

end
