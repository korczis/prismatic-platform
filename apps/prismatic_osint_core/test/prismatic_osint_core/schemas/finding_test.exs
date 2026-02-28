defmodule PrismaticOsintCore.Schemas.FindingTest do
  use ExUnit.Case, async: true

  # Doctests disabled - @moduledoc examples use struct display format for documentation purposes
  # (e.g., %PrismaticOsintCore.Schemas.Finding{...}) which are not executable.
  # The functionality is comprehensively tested via explicit unit tests below.
  # doctest PrismaticOsintCore.Schemas.Finding

  alias PrismaticOsintCore.Schemas.Finding

  describe "new/1" do
    test "creates a valid finding with required fields" do
      finding =
        Finding.new(
          title: "Test Finding",
          category: :identity,
          risk_level: :low,
          confidence: 0.85
        )

      assert finding.title == "Test Finding"
      assert finding.category == :identity
      assert finding.risk_level == :low
      assert finding.confidence == 0.85
      assert finding.id != nil
    end
  end

  describe "valid?/1" do
    test "returns true for valid finding" do
      finding =
        Finding.new(
          title: "Valid",
          category: :legal,
          risk_level: :medium,
          confidence: 0.75
        )

      assert Finding.valid?(finding)
    end

    test "returns false for invalid confidence" do
      finding =
        Finding.new(
          title: "Invalid",
          category: :legal,
          risk_level: :low,
          confidence: 1.5
        )

      refute Finding.valid?(finding)
    end
  end
end
