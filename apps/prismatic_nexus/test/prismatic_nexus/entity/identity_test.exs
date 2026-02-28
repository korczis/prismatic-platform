defmodule PrismaticNexus.Entity.IdentityTest do
  use ExUnit.Case, async: true

  alias PrismaticNexus.Entity.Identity

  describe "generate/2" do
    test "generates deterministic ID for same inputs" do
      id1 = Identity.generate(:company, %{ico: "21893641", country: "CZ"})
      id2 = Identity.generate(:company, %{ico: "21893641", country: "CZ"})
      assert id1 == id2
    end

    test "generates same ID regardless of key order" do
      id1 = Identity.generate(:company, %{ico: "21893641", country: "CZ"})
      id2 = Identity.generate(:company, %{country: "CZ", ico: "21893641"})
      assert id1 == id2
    end

    test "generates different IDs for different types" do
      id1 = Identity.generate(:company, %{id: "1"})
      id2 = Identity.generate(:person, %{id: "1"})
      assert id1 != id2
    end

    test "generates different IDs for different identifiers" do
      id1 = Identity.generate(:company, %{ico: "111"})
      id2 = Identity.generate(:company, %{ico: "222"})
      assert id1 != id2
    end

    test "ID follows nexus:{type}:sha256:{hash} format" do
      id = Identity.generate(:company, %{ico: "21893641"})
      assert String.starts_with?(id, "nexus:company:sha256:")

      parts = String.split(id, ":")
      assert length(parts) == 4
      assert Enum.at(parts, 0) == "nexus"
      assert Enum.at(parts, 1) == "company"
      assert Enum.at(parts, 2) == "sha256"
      assert byte_size(Enum.at(parts, 3)) == 16
    end

    test "handles empty identifiers map" do
      id = Identity.generate(:company, %{})
      assert is_binary(id)
      assert String.starts_with?(id, "nexus:company:sha256:")
    end

    test "handles string values" do
      id = Identity.generate(:person, %{name: "Jan Novak"})
      assert is_binary(id)
    end

    test "handles numeric values" do
      id = Identity.generate(:company, %{revenue: 1_000_000})
      assert is_binary(id)
    end

    test "handles atom values" do
      id = Identity.generate(:company, %{status: :active})
      assert is_binary(id)
    end

    test "is case-insensitive for string values" do
      id1 = Identity.generate(:person, %{name: "Jan NOVAK"})
      id2 = Identity.generate(:person, %{name: "jan novak"})
      assert id1 == id2
    end

    test "trims whitespace from string values" do
      id1 = Identity.generate(:person, %{name: "  Jan Novak  "})
      id2 = Identity.generate(:person, %{name: "Jan Novak"})
      assert id1 == id2
    end

    test "generates IDs for all entity types" do
      types = [:person, :company, :organization, :domain, :ip_address, :email, :phone, :document, :asset, :event]

      for type <- types do
        id = Identity.generate(type, %{key: "value"})

        assert String.starts_with?(id, "nexus:#{type}:sha256:"),
               "Expected ID to start with nexus:#{type}:sha256:, got: #{id}"
      end
    end
  end

  describe "valid_id?/1" do
    test "returns true for valid IDs" do
      id = Identity.generate(:company, %{ico: "21893641"})
      assert Identity.valid_id?(id)
    end

    test "returns false for invalid format" do
      refute Identity.valid_id?("invalid")
      refute Identity.valid_id?("nexus:company")
      refute Identity.valid_id?("nexus:company:sha256")
      refute Identity.valid_id?("")
    end

    test "returns false for wrong prefix" do
      refute Identity.valid_id?("wrong:company:sha256:a1b2c3d4e5f67890")
    end

    test "returns false for wrong algorithm" do
      refute Identity.valid_id?("nexus:company:md5:a1b2c3d4e5f67890")
    end

    test "returns false for wrong hash length" do
      refute Identity.valid_id?("nexus:company:sha256:short")
      refute Identity.valid_id?("nexus:company:sha256:toolonghashvaluethatexceeds")
    end

    test "returns false for non-string input" do
      refute Identity.valid_id?(nil)
      refute Identity.valid_id?(123)
      refute Identity.valid_id?(%{})
    end
  end

  describe "extract_type/1" do
    test "extracts type from valid ID" do
      id = Identity.generate(:company, %{ico: "21893641"})
      assert {:ok, :company} = Identity.extract_type(id)
    end

    test "extracts type for all entity types" do
      for type <- [:person, :company, :organization, :domain, :ip_address, :email] do
        id = Identity.generate(type, %{key: "value"})
        assert {:ok, ^type} = Identity.extract_type(id)
      end
    end

    test "returns error for invalid ID" do
      assert {:error, :invalid_id} = Identity.extract_type("invalid")
      assert {:error, :invalid_id} = Identity.extract_type("")
    end

    test "returns error for non-existent atom type" do
      # Fabricate an ID with a type that does not exist as atom
      assert {:error, :invalid_id} =
               Identity.extract_type("nexus:nonexistenttypexyz:sha256:a1b2c3d4e5f67890")
    end
  end

  describe "algorithm/0" do
    test "returns sha256" do
      assert Identity.algorithm() == "sha256"
    end
  end

  describe "prefix/0" do
    test "returns nexus" do
      assert Identity.prefix() == "nexus"
    end
  end

  describe "generate_relationship_id/3" do
    test "generates deterministic relationship ID" do
      source = Identity.generate(:person, %{name: "Jan"})
      target = Identity.generate(:company, %{ico: "123"})

      id1 = Identity.generate_relationship_id(source, target, "director")
      id2 = Identity.generate_relationship_id(source, target, "director")
      assert id1 == id2
    end

    test "different relationship types produce different IDs" do
      source = Identity.generate(:person, %{name: "Jan"})
      target = Identity.generate(:company, %{ico: "123"})

      id1 = Identity.generate_relationship_id(source, target, "director")
      id2 = Identity.generate_relationship_id(source, target, "shareholder")
      assert id1 != id2
    end

    test "direction matters" do
      a = Identity.generate(:person, %{name: "Jan"})
      b = Identity.generate(:company, %{ico: "123"})

      id1 = Identity.generate_relationship_id(a, b, "owns")
      id2 = Identity.generate_relationship_id(b, a, "owns")
      assert id1 != id2
    end

    test "follows nexus:rel:sha256:{hash} format" do
      id =
        Identity.generate_relationship_id("source_id", "target_id", "relationship")

      assert String.starts_with?(id, "nexus:rel:sha256:")
    end
  end
end
