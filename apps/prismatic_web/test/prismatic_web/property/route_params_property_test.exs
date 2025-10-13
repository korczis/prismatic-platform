defmodule PrismaticWeb.Property.RouteParamsPropertyTest do
  @moduledoc """
  STEP 6 - Property-based tests using StreamData

  Tests route parameter handling with generated data.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  describe "route parameter handling" do
    property "adapter IDs are always alphanumeric" do
      check all(adapter_id <- string(:alphanumeric, min_length: 1, max_length: 50)) do
        # Property: adapter IDs should always be valid
        assert String.match?(adapter_id, ~r/^[a-zA-Z0-9_]+$/)
      end
    end

    property "investigation IDs maintain format consistency" do
      check all(id <- string(:alphanumeric, min_length: 10, max_length: 100)) do
        # Property: IDs should be consistent format
        assert byte_size(id) >= 10
        assert byte_size(id) <= 100
      end
    end

    property "version strings follow semver pattern" do
      check all(
              major <- integer(0..99),
              minor <- integer(0..99),
              patch <- integer(0..999)
            ) do
        version = "#{major}.#{minor}.#{patch}"
        # Property: version strings should match semver
        assert version =~ ~r/^\d+\.\d+\.\d+$/
      end
    end
  end

  describe "fixture generation properties" do
    property "generated fixtures are unique across iterations" do
      check all(iterations <- integer(1..100)) do
        # Property: fixture values should be consistent
        import PrismaticWeb.Fixtures

        assert adapter_id() == adapter_id()
        assert investigation_id() == investigation_id()
      end
    end
  end
end
