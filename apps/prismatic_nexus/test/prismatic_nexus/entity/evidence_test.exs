defmodule PrismaticNexus.Entity.EvidenceTest do
  use ExUnit.Case, async: true

  alias PrismaticNexus.Entity.Evidence

  describe "new/1" do
    test "creates evidence with required fields" do
      evidence =
        Evidence.new(
          source_adapter: "czech_ares",
          source_category: :czech,
          confidence: 0.98
        )

      assert evidence.source_adapter == "czech_ares"
      assert evidence.source_category == :czech
      assert evidence.confidence == 0.98
      assert is_binary(evidence.id)
      assert %DateTime{} = evidence.retrieved_at
    end

    test "auto-generates UUID-like ID" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5
        )

      assert is_binary(evidence.id)
      assert String.contains?(evidence.id, "-")
    end

    test "generates unique IDs" do
      e1 =
        Evidence.new(source_adapter: "test", source_category: :global, confidence: 0.5)

      e2 =
        Evidence.new(source_adapter: "test", source_category: :global, confidence: 0.5)

      assert e1.id != e2.id
    end

    test "sets default TTL to 86400 seconds" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5
        )

      assert evidence.ttl_seconds == 86_400
    end

    test "accepts optional source_url" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5,
          source_url: "https://example.com/api"
        )

      assert evidence.source_url == "https://example.com/api"
    end

    test "accepts optional raw_data" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :czech,
          confidence: 0.9,
          raw_data: %{nazev: "Test Corp", ico: "12345678"}
        )

      assert evidence.raw_data == %{nazev: "Test Corp", ico: "12345678"}
    end

    test "accepts optional extracted_fields" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :czech,
          confidence: 0.9,
          extracted_fields: %{company_name: "Test Corp"}
        )

      assert evidence.extracted_fields == %{company_name: "Test Corp"}
    end

    test "accepts optional transformation_log" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :czech,
          confidence: 0.9,
          transformation_log: ["normalize_name", "extract_ico"]
        )

      assert evidence.transformation_log == ["normalize_name", "extract_ico"]
    end

    test "accepts custom TTL" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5,
          ttl_seconds: 3600
        )

      assert evidence.ttl_seconds == 3600
    end

    test "accepts custom retrieved_at" do
      custom_time = ~U[2025-01-01 12:00:00Z]

      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5,
          retrieved_at: custom_time
        )

      assert evidence.retrieved_at == custom_time
    end

    test "accepts optional metadata" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5,
          metadata: %{batch_id: "batch_001"}
        )

      assert evidence.metadata == %{batch_id: "batch_001"}
    end

    test "raises on missing source_adapter" do
      assert_raise KeyError, fn ->
        Evidence.new(source_category: :global, confidence: 0.5)
      end
    end

    test "raises on missing source_category" do
      assert_raise KeyError, fn ->
        Evidence.new(source_adapter: "test", confidence: 0.5)
      end
    end

    test "raises on missing confidence" do
      assert_raise KeyError, fn ->
        Evidence.new(source_adapter: "test", source_category: :global)
      end
    end
  end

  describe "valid?/1" do
    test "returns true for valid evidence" do
      evidence =
        Evidence.new(
          source_adapter: "czech_ares",
          source_category: :czech,
          confidence: 0.98
        )

      assert Evidence.valid?(evidence)
    end

    test "returns true for confidence at boundaries" do
      e0 =
        Evidence.new(source_adapter: "test", source_category: :global, confidence: 0.0)

      e1 =
        Evidence.new(source_adapter: "test", source_category: :global, confidence: 1.0)

      assert Evidence.valid?(e0)
      assert Evidence.valid?(e1)
    end

    test "returns false for non-Evidence struct" do
      refute Evidence.valid?(%{})
      refute Evidence.valid?(nil)
      refute Evidence.valid?("string")
    end

    test "validates all supported categories" do
      for category <- Evidence.supported_categories() do
        evidence =
          Evidence.new(
            source_adapter: "test",
            source_category: category,
            confidence: 0.5
          )

        assert Evidence.valid?(evidence),
               "Expected valid for category #{inspect(category)}"
      end
    end
  end

  describe "stale?/1 and stale?/2" do
    test "fresh evidence is not stale" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5
        )

      refute Evidence.stale?(evidence)
      refute Evidence.stale?(evidence, 3600)
    end

    test "old evidence is stale" do
      old_time = DateTime.add(DateTime.utc_now(), -90_000, :second)

      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5,
          retrieved_at: old_time
        )

      assert Evidence.stale?(evidence)
      assert Evidence.stale?(evidence, 3600)
    end

    test "evidence with nil retrieved_at is always stale" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5
        )

      evidence = %{evidence | retrieved_at: nil}
      assert Evidence.stale?(evidence, 3600)
    end
  end

  describe "age_seconds/1" do
    test "returns age for fresh evidence" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5
        )

      age = Evidence.age_seconds(evidence)
      assert is_integer(age)
      assert age >= 0
      assert age < 5
    end

    test "returns correct age for old evidence" do
      old_time = DateTime.add(DateTime.utc_now(), -3600, :second)

      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5,
          retrieved_at: old_time
        )

      age = Evidence.age_seconds(evidence)
      assert age >= 3599
      assert age <= 3602
    end

    test "returns 0 for nil retrieved_at" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :global,
          confidence: 0.5
        )

      evidence = %{evidence | retrieved_at: nil}
      assert Evidence.age_seconds(evidence) == 0
    end
  end

  describe "supported_categories/0" do
    test "returns all supported categories" do
      categories = Evidence.supported_categories()
      assert is_list(categories)
      assert :czech in categories
      assert :global in categories
      assert :sanctions in categories
      assert :eu in categories
      assert :uk in categories
      assert :us in categories
      assert :universal in categories
      assert :derived in categories
      assert length(categories) == 8
    end
  end

  describe "to_map/1" do
    test "converts evidence to serializable map" do
      evidence =
        Evidence.new(
          source_adapter: "czech_ares",
          source_category: :czech,
          confidence: 0.98,
          source_url: "https://ares.gov.cz",
          raw_data: %{ico: "21893641"}
        )

      map = Evidence.to_map(evidence)

      assert map.source_adapter == "czech_ares"
      assert map.source_category == "czech"
      assert map.confidence == 0.98
      assert map.source_url == "https://ares.gov.cz"
      assert map.raw_data == %{ico: "21893641"}
      assert is_binary(map.id)
      assert is_binary(map.retrieved_at)
    end
  end

  describe "confidence_tier/1" do
    test "official_registry for >= 0.95" do
      assert Evidence.confidence_tier(0.95) == "official_registry"
      assert Evidence.confidence_tier(1.0) == "official_registry"
      assert Evidence.confidence_tier(0.98) == "official_registry"
    end

    test "commercial_database for >= 0.80" do
      assert Evidence.confidence_tier(0.80) == "commercial_database"
      assert Evidence.confidence_tier(0.94) == "commercial_database"
    end

    test "web_scraping for >= 0.60" do
      assert Evidence.confidence_tier(0.60) == "web_scraping"
      assert Evidence.confidence_tier(0.79) == "web_scraping"
    end

    test "derived for >= 0.40" do
      assert Evidence.confidence_tier(0.40) == "derived"
      assert Evidence.confidence_tier(0.59) == "derived"
    end

    test "unverified for < 0.40" do
      assert Evidence.confidence_tier(0.39) == "unverified"
      assert Evidence.confidence_tier(0.0) == "unverified"
    end
  end
end
