defmodule PrismaticNexusTest do
  use ExUnit.Case, async: true

  describe "version/0" do
    test "returns a version string" do
      version = PrismaticNexus.version()
      assert is_binary(version)
      assert String.length(version) > 0
    end
  end

  describe "status/0" do
    test "returns status map with expected keys" do
      status = PrismaticNexus.status()
      assert is_map(status)
      assert Map.has_key?(status, :version)
      assert Map.has_key?(status, :entity_types)
      assert Map.has_key?(status, :evidence_sources)
      assert Map.has_key?(status, :identity_algorithm)
    end

    test "entity_types is a non-empty list" do
      %{entity_types: types} = PrismaticNexus.status()
      assert is_list(types)
      assert length(types) > 0
      assert :company in types
      assert :person in types
    end

    test "identity_algorithm is sha256" do
      %{identity_algorithm: algo} = PrismaticNexus.status()
      assert algo == "sha256"
    end
  end
end
