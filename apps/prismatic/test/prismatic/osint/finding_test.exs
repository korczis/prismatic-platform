defmodule Prismatic.OSINT.FindingTest do
  use ExUnit.Case, async: true
  doctest Prismatic.OSINT.Finding

  alias Prismatic.OSINT.Finding

  @moduletag :dd_mvp

  describe "Finding.new/1" do
    test "creates valid finding with auto-generated id and timestamp" do
      finding =
        Finding.new(
          title: "Test Finding",
          category: :identity,
          risk_level: :low,
          confidence: 0.95
        )

      assert is_binary(finding.id)
      assert finding.title == "Test Finding"
      assert finding.category == :identity
      assert finding.risk_level == :low
      assert finding.confidence == 0.95
      assert %DateTime{} = finding.inserted_at
    end

    test "allows all valid categories" do
      categories = [
        :identity,
        :legal,
        :financial,
        :reputation,
        :technical,
        :relationships,
        :activity
      ]

      for category <- categories do
        finding =
          Finding.new(
            title: "Test",
            category: category,
            risk_level: :low,
            confidence: 0.8
          )

        assert finding.category == category
        assert Finding.valid?(finding)
      end
    end

    test "allows all valid risk levels" do
      levels = [:low, :medium, :high, :critical]

      for level <- levels do
        finding =
          Finding.new(
            title: "Test",
            category: :legal,
            risk_level: level,
            confidence: 0.8
          )

        assert finding.risk_level == level
        assert Finding.valid?(finding)
      end
    end
  end

  describe "Finding.valid?/1" do
    test "returns true for valid finding" do
      finding =
        Finding.new(
          title: "Valid Finding",
          category: :legal,
          risk_level: :medium,
          confidence: 0.85
        )

      assert Finding.valid?(finding)
    end

    test "returns false for invalid confidence (> 1.0)" do
      finding = %Finding{
        id: "123",
        title: "Test",
        category: :legal,
        risk_level: :low,
        confidence: 1.5
      }

      refute Finding.valid?(finding)
    end

    test "returns false for invalid confidence (< 0.0)" do
      finding = %Finding{
        id: "123",
        title: "Test",
        category: :legal,
        risk_level: :low,
        confidence: -0.1
      }

      refute Finding.valid?(finding)
    end

    test "returns false for invalid category" do
      finding = %Finding{
        id: "123",
        title: "Test",
        category: :invalid_category,
        risk_level: :low,
        confidence: 0.8
      }

      refute Finding.valid?(finding)
    end

    test "returns false for nil required fields" do
      finding = %Finding{
        id: nil,
        title: "Test",
        category: :legal,
        risk_level: :low,
        confidence: 0.8
      }

      refute Finding.valid?(finding)
    end
  end

  describe "Finding.to_map/1" do
    test "converts finding to JSON-serializable map" do
      finding =
        Finding.new(
          title: "Test Finding",
          category: :legal,
          risk_level: :high,
          confidence: 0.92,
          snippet: "Test snippet",
          source_type: :registry,
          source_ref: "https://example.com",
          metadata: %{key: "value"}
        )

      map = Finding.to_map(finding)

      assert is_map(map)
      assert map.title == "Test Finding"
      assert map.category == "legal"
      assert map.risk_level == "high"
      assert map.confidence == 0.92
      assert map.snippet == "Test snippet"
      assert map.source_type == "registry"
      assert map.source_ref == "https://example.com"
      assert map.metadata == %{key: "value"}
    end
  end

  describe "Finding.risk_badge_color/1" do
    test "returns correct colors for all risk levels" do
      assert Finding.risk_badge_color(:critical) == "red"
      assert Finding.risk_badge_color(:high) == "orange"
      assert Finding.risk_badge_color(:medium) == "yellow"
      assert Finding.risk_badge_color(:low) == "green"
    end
  end

  describe "Finding.category_label/1" do
    test "returns human-readable labels for all categories" do
      assert Finding.category_label(:identity) == "Identity & Registration"
      assert Finding.category_label(:legal) == "Legal & Compliance"
      assert Finding.category_label(:financial) == "Financial Health"
      assert Finding.category_label(:reputation) == "Reputation & Media"
      assert Finding.category_label(:technical) == "Technical Infrastructure"
      assert Finding.category_label(:relationships) == "Relationships & Networks"
      assert Finding.category_label(:activity) == "Business Activities"
    end
  end
end
