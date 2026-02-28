defmodule PrismaticDd.Schemas.FindingRecordTest do
  use ExUnit.Case

  alias PrismaticDd.Schemas.FindingRecord

  @valid_attrs %{
    id: Ecto.UUID.generate(),
    investigation_id: Ecto.UUID.generate(),
    title: "Test Finding",
    category: "legal",
    risk_level: "high",
    confidence: 0.85,
    snippet: "Some relevant finding text",
    source_type: "registry",
    source_ref: "https://example.com/source",
    source_module: "PrismaticOsintSources.Czech.ARES",
    metadata: %{"key" => "value"}
  }

  describe "changeset/2" do
    test "valid changeset with all fields" do
      changeset = FindingRecord.changeset(%FindingRecord{}, @valid_attrs)
      assert changeset.valid?
    end

    test "valid changeset with only required fields" do
      attrs = %{
        id: Ecto.UUID.generate(),
        investigation_id: Ecto.UUID.generate(),
        title: "Minimal Finding",
        category: "financial",
        risk_level: "low",
        confidence: 0.5
      }

      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid without id" do
      attrs = Map.delete(@valid_attrs, :id)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).id
    end

    test "invalid without investigation_id" do
      attrs = Map.delete(@valid_attrs, :investigation_id)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).investigation_id
    end

    test "invalid without title" do
      attrs = Map.delete(@valid_attrs, :title)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).title
    end

    test "invalid without category" do
      attrs = Map.delete(@valid_attrs, :category)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).category
    end

    test "invalid without risk_level" do
      attrs = Map.delete(@valid_attrs, :risk_level)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).risk_level
    end

    test "invalid without confidence" do
      attrs = Map.delete(@valid_attrs, :confidence)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).confidence
    end

    test "valid with all categories" do
      for category <- ~w(identity legal financial reputation technical relationships activity) do
        attrs = Map.put(@valid_attrs, :category, category)
        changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
        assert changeset.valid?, "Expected valid for category: #{category}"
      end
    end

    test "invalid with invalid category" do
      attrs = Map.put(@valid_attrs, :category, "invalid_category")
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with all risk levels" do
      for level <- ~w(low medium high critical) do
        attrs = Map.put(@valid_attrs, :risk_level, level)
        changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
        assert changeset.valid?, "Expected valid for risk_level: #{level}"
      end
    end

    test "invalid with invalid risk_level" do
      attrs = Map.put(@valid_attrs, :risk_level, "invalid_level")
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid with confidence below 0" do
      attrs = Map.put(@valid_attrs, :confidence, -0.1)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid with confidence above 1" do
      attrs = Map.put(@valid_attrs, :confidence, 1.1)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with confidence boundary values" do
      for confidence <- [0.0, 0.5, 1.0] do
        attrs = Map.put(@valid_attrs, :confidence, confidence)
        changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
        assert changeset.valid?, "Expected valid for confidence: #{confidence}"
      end
    end

    test "defaults metadata to empty map" do
      attrs = Map.delete(@valid_attrs, :metadata)
      changeset = FindingRecord.changeset(%FindingRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end
  end

  describe "from_osint_finding/2" do
    test "creates changeset from OSINT finding struct" do
      investigation_id = Ecto.UUID.generate()

      finding =
        PrismaticOsintCore.Schemas.Finding.new(
          title: "ARES Finding",
          category: :legal,
          risk_level: :high,
          confidence: 0.9,
          snippet: "Legal entity registration found"
        )

      changeset = FindingRecord.from_osint_finding(finding, investigation_id)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :title) == "ARES Finding"
      assert Ecto.Changeset.get_field(changeset, :category) == "legal"
      assert Ecto.Changeset.get_field(changeset, :risk_level) == "high"
      assert Ecto.Changeset.get_field(changeset, :confidence) == 0.9
      assert Ecto.Changeset.get_field(changeset, :investigation_id) == investigation_id
    end

    test "generates UUID when finding has no id" do
      investigation_id = Ecto.UUID.generate()

      finding =
        PrismaticOsintCore.Schemas.Finding.new(
          title: "No ID Finding",
          category: :financial,
          risk_level: :medium,
          confidence: 0.7
        )

      changeset = FindingRecord.from_osint_finding(finding, investigation_id)
      id = Ecto.Changeset.get_field(changeset, :id)
      assert is_binary(id)
      assert String.length(id) > 0
    end

    test "sanitizes metadata with atom keys" do
      investigation_id = Ecto.UUID.generate()

      finding =
        PrismaticOsintCore.Schemas.Finding.new(
          title: "Metadata Test",
          category: :identity,
          risk_level: :low,
          confidence: 0.5,
          metadata: %{atom_key: :atom_value, nested: %{deep: "value"}}
        )

      changeset = FindingRecord.from_osint_finding(finding, investigation_id)
      metadata = Ecto.Changeset.get_field(changeset, :metadata)
      assert is_map(metadata)
      # Atom keys should be converted to strings
      assert Map.has_key?(metadata, "atom_key")
    end

    test "extracts source_module from metadata" do
      investigation_id = Ecto.UUID.generate()

      finding =
        PrismaticOsintCore.Schemas.Finding.new(
          title: "Source Module Test",
          category: :technical,
          risk_level: :low,
          confidence: 0.6,
          metadata: %{source_module: PrismaticOsintSources.Czech.ARES}
        )

      changeset = FindingRecord.from_osint_finding(finding, investigation_id)
      source_module = Ecto.Changeset.get_field(changeset, :source_module)
      assert is_binary(source_module)
      assert String.contains?(source_module, "ARES")
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
