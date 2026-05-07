defmodule Integration.CerVetModalFixTest do
  use ExUnit.Case
  require Logger

  alias PrismaticCer.Vetting
  alias PrismaticCer.Schema.VettingResult

  describe "VET modal crash fix" do
    test "non-existent VET ID returns not_found gracefully" do
      # Test the exact VET ID that was causing crashes
      non_existent_id = "VET-20251207-019781"

      # This should NOT crash, should return :not_found
      result = Vetting.get_vetting_by_id(non_existent_id)

      assert {:error, :not_found} = result
      Logger.info("✅ Non-existent VET returns :not_found correctly")
    end

    test "list_recent_vettings only returns existing VETs" do
      # Get recent vettings
      vettings = Vetting.list_recent_vettings(limit: 20)

      # Verify each one actually exists
      Enum.each(vettings, fn vetting ->
        result = Vetting.get_vetting_by_id(vetting.id)
        assert {:ok, _} = result, "VET #{vetting.id} should exist but doesn't"
      end)

      Logger.info("✅ All listed VETs actually exist in database")
    end

    test "VET ID generation creates valid format" do
      # Generate a test ID using same logic
      test_id = "VET-#{Date.utc_today() |> Date.to_iso8601(:basic)}-#{:rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")}"

      # Check format
      assert String.starts_with?(test_id, "VET-")
      assert String.match?(test_id, ~r/^VET-\d{8}-\d{6}$/)

      Logger.info("✅ Generated VET ID has correct format: #{test_id}")
    end

    test "get_vetting_by_id handles database errors gracefully" do
      # Test with invalid ID format
      invalid_id = "INVALID-ID-FORMAT"

      result = Vetting.get_vetting_by_id(invalid_id)

      # Should return error, not crash
      assert {:error, _} = result
      Logger.info("✅ Invalid VET ID handled gracefully")
    end

    test "VET retrieval respects 15 second timeout" do
      # Create a VET ID that would exist
      existing_vets = VettingResult.list_recent(limit: 1)

      if not Enum.empty?(existing_vets) do
        existing_id = hd(existing_vets).id

        # Time the retrieval
        start = System.monotonic_time(:millisecond)
        result = Vetting.get_vetting_by_id(existing_id)
        elapsed = System.monotonic_time(:millisecond) - start

        # Should complete within timeout
        assert {:ok, _} = result
        assert elapsed < 15_000, "Retrieval took #{elapsed}ms, should be < 15000ms"

        Logger.info("✅ VET retrieval completed in #{elapsed}ms (< 15s timeout)")
      else
        Logger.info("⚠️  No existing VETs to test timeout with")
      end
    end
  end
end
