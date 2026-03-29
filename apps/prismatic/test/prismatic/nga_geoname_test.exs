defmodule Prismatic.NGAGeonameTest do
  use ExUnit.Case, async: true

  alias Prismatic.NGAGeoname

  describe "schema" do
    test "module exists and defines __schema__/1" do
      assert function_exported?(NGAGeoname, :__schema__, 1)
    end

    test "changeset/2 is defined" do
      assert function_exported?(NGAGeoname, :changeset, 2)
    end
  end
end
