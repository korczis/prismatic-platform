defmodule PerimeterStandalone.AssetSchemaTest do
  @moduledoc """
  Unit tests for Asset Ecto schema and changeset validations.
  """

  use ExUnit.Case, async: true

  alias PerimeterStandalone.Asset

  @valid_attrs %{
    discovery_id: Ecto.UUID.generate(),
    type: "dns",
    data: %{"a_records" => ["1.2.3.4"]},
    confidence: 0.85,
    discovered_at: ~U[2026-02-03 20:00:00.000000Z]
  }

  describe "changeset/2" do
    test "valid attributes produce valid changeset" do
      changeset = Asset.changeset(%Asset{}, @valid_attrs)
      assert changeset.valid?
    end

    test "discovery_id is required" do
      attrs = Map.delete(@valid_attrs, :discovery_id)
      changeset = Asset.changeset(%Asset{}, attrs)
      refute changeset.valid?
    end

    test "type is required" do
      attrs = Map.delete(@valid_attrs, :type)
      changeset = Asset.changeset(%Asset{}, attrs)
      refute changeset.valid?
    end

    test "valid asset types are accepted" do
      for type <- ["dns", "tls", "http", "subdomain"] do
        attrs = Map.put(@valid_attrs, :type, type)
        changeset = Asset.changeset(%Asset{}, attrs)
        assert changeset.valid?, "Type '#{type}' should be valid"
      end
    end

    test "invalid asset type is rejected" do
      attrs = Map.put(@valid_attrs, :type, "invalid_type")
      changeset = Asset.changeset(%Asset{}, attrs)
      refute changeset.valid?
    end

    test "confidence must be greater than 0" do
      attrs = Map.put(@valid_attrs, :confidence, 0.0)
      changeset = Asset.changeset(%Asset{}, attrs)
      refute changeset.valid?
    end

    test "confidence must be less than or equal to 1" do
      attrs = Map.put(@valid_attrs, :confidence, 1.5)
      changeset = Asset.changeset(%Asset{}, attrs)
      refute changeset.valid?
    end

    test "confidence of 1.0 is valid" do
      attrs = Map.put(@valid_attrs, :confidence, 1.0)
      changeset = Asset.changeset(%Asset{}, attrs)
      assert changeset.valid?
    end

    test "confidence defaults to 1.0" do
      asset = %Asset{}
      assert asset.confidence == 1.0
    end

    test "data defaults to empty map" do
      asset = %Asset{}
      assert asset.data == %{}
    end
  end
end
