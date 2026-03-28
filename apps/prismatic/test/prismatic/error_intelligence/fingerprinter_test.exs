defmodule Prismatic.ErrorIntelligence.FingerprinterTest do
  use ExUnit.Case, async: true

  alias Prismatic.ErrorIntelligence.Fingerprinter

  describe "compute/1" do
    test "produces 64-char hex string" do
      fp = Fingerprinter.compute(%{source: :frontend_js, message: "test error"})
      assert String.length(fp) == 64
      assert fp =~ ~r/^[0-9a-f]{64}$/
    end

    test "same input produces same fingerprint" do
      event = %{
        source: :frontend_js,
        message: "TypeError: x is not a function",
        file: "app.js",
        route: "/dashboard"
      }

      fp1 = Fingerprinter.compute(event)
      fp2 = Fingerprinter.compute(event)
      assert fp1 == fp2
    end

    test "different messages produce different fingerprints" do
      fp1 = Fingerprinter.compute(%{source: :frontend_js, message: "Error A"})
      fp2 = Fingerprinter.compute(%{source: :frontend_js, message: "Error B"})
      assert fp1 != fp2
    end

    test "different sources produce different fingerprints" do
      fp1 = Fingerprinter.compute(%{source: :frontend_js, message: "test"})
      fp2 = Fingerprinter.compute(%{source: :service_worker, message: "test"})
      assert fp1 != fp2
    end

    test "strips dynamic values for stable grouping" do
      fp1 = Fingerprinter.compute(%{source: :frontend_js, message: "Error at line 42"})
      fp2 = Fingerprinter.compute(%{source: :frontend_js, message: "Error at line 99"})
      assert fp1 == fp2
    end

    test "strips UUIDs from messages" do
      fp1 =
        Fingerprinter.compute(%{
          source: :frontend_js,
          message: "Not found: 550e8400-e29b-41d4-a716-446655440000"
        })

      fp2 =
        Fingerprinter.compute(%{
          source: :frontend_js,
          message: "Not found: a1b2c3d4-e5f6-7890-abcd-ef1234567890"
        })

      assert fp1 == fp2
    end

    test "strips UUIDs from routes" do
      fp1 =
        Fingerprinter.compute(%{
          source: :frontend_js,
          message: "Error",
          route: "/cases/550e8400-e29b-41d4-a716-446655440000/detail"
        })

      fp2 =
        Fingerprinter.compute(%{
          source: :frontend_js,
          message: "Error",
          route: "/cases/a1b2c3d4-e5f6-7890-abcd-ef1234567890/detail"
        })

      assert fp1 == fp2
    end

    test "handles nil values gracefully" do
      fp = Fingerprinter.compute(%{})
      assert is_binary(fp)
      assert String.length(fp) == 64
    end

    test "strips cache-busting hashes from file paths" do
      fp1 =
        Fingerprinter.compute(%{
          source: :frontend_js,
          message: "Error",
          file: "/assets/app-abc12345.js"
        })

      fp2 =
        Fingerprinter.compute(%{
          source: :frontend_js,
          message: "Error",
          file: "/assets/app-def67890.js"
        })

      assert fp1 == fp2
    end
  end

  describe "normalize_message/1" do
    test "strips numbers" do
      result = Fingerprinter.normalize_message("Error at line 42 column 10")
      assert result == "Error at line <N> column <N>"
    end

    test "strips UUIDs" do
      result = Fingerprinter.normalize_message("Not found: 550e8400-e29b-41d4-a716-446655440000")
      assert result == "Not found: <UUID>"
    end

    test "takes only first line" do
      result = Fingerprinter.normalize_message("Error line 1\nStack trace line 2\nMore")
      assert result == "Error line <N>"
    end

    test "handles nil" do
      assert Fingerprinter.normalize_message(nil) == ""
    end

    test "handles empty string" do
      assert Fingerprinter.normalize_message("") == ""
    end
  end
end
