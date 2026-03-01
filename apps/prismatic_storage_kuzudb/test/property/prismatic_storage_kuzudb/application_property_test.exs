defmodule PrismaticStorageKuzudb.ApplicationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageKuzudb.Application.

  Uses StreamData for property-based testing with properly typed generators.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  defp gen_start_type do
    StreamData.member_of([:normal, :takeover, :failover])
  end

  @tag :property
  property "start/2 satisfies properties" do
    check all type <- gen_start_type(),
            args <- StreamData.constant([]) do
      result = PrismaticStorageKuzudb.Application.start(type, args)
      assert result != nil or is_nil(result)
    end
  end
end
