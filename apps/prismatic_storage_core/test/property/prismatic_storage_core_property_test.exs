defmodule PrismaticStorageCorePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageCore.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageCore

  # Generator for valid keyword list configs
  defp config_generator do
    StreamData.list_of(
      StreamData.tuple({
        StreamData.member_of([:adapter, :pool_size, :timeout, :name, :max_connections]),
        StreamData.one_of([
          StreamData.atom(:alphanumeric),
          StreamData.integer(1..10_000),
          StreamData.string(:alphanumeric, max_length: 20)
        ])
      }),
      max_length: 5
    )
  end

  @tag :property
  property "validate_config/1 handles valid keyword lists" do
    check all(config <- config_generator(), max_runs: 50) do
      # Function accepts keyword lists and returns {:ok, config}
      result = PrismaticStorageCore.validate_config(config)
      assert {:ok, ^config} = result
    end
  end

  @tag :property
  property "validate_config/1 handles empty config" do
    result = PrismaticStorageCore.validate_config([])
    assert {:ok, []} = result
  end

  @tag :property
  property "list_traits/0 returns consistent results" do
    check all(_ <- StreamData.constant(:ok), max_runs: 10) do
      traits1 = PrismaticStorageCore.list_traits()
      traits2 = PrismaticStorageCore.list_traits()
      # Should always return the same list
      assert traits1 == traits2
      # Should contain at least Storable trait
      assert Enum.any?(traits1, &(&1 == PrismaticStorageCore.Traits.Storable))
    end
  end

  @tag :property
  property "associated_types/2 returns map for any modules" do
    # Test with actual modules that exist
    known_modules = [PrismaticStorageCore, Kernel, Enum, Map, String]
    known_traits = PrismaticStorageCore.list_traits()

    check all(
            adapter <- StreamData.member_of(known_modules),
            trait <- StreamData.member_of(known_traits),
            max_runs: 20
          ) do
      result = PrismaticStorageCore.associated_types(adapter, trait)
      # Should return a map (possibly empty)
      assert is_map(result)
      # Should be deterministic
      result2 = PrismaticStorageCore.associated_types(adapter, trait)
      assert result == result2
    end
  end

  @tag :property
  property "associated_types/2 handles non-existent modules gracefully" do
    # Non-existent module should return empty map
    result =
      PrismaticStorageCore.associated_types(
        NonExistentModule,
        PrismaticStorageCore.Traits.Storable
      )

    assert result == %{}
  end
end
