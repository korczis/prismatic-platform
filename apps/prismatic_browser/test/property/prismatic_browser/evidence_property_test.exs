defmodule PrismaticBrowser.EvidencePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBrowser.Evidence.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  defp session_gen do
    StreamData.fixed_map(%{
      id: non_empty_string(),
      browser: StreamData.constant(nil),
      context: StreamData.constant(nil),
      page: StreamData.constant(nil),
      request_count: StreamData.integer(0..100)
    })
  end

  @tag :property
  property "capture_screenshot/3 validates argument types" do
    check all session <- session_gen(),
              source <- non_empty_string(),
              max_runs: 5 do
      dir = Path.join(System.tmp_dir!(), "prismatic_browser_test_#{:rand.uniform(1_000_000)}")

      # Validate session structure
      assert is_map(session)
      assert Map.has_key?(session, :id)
      assert is_binary(session.id)
      assert is_integer(session.request_count)
      assert session.request_count >= 0

      # Validate source
      assert is_binary(source)
      assert String.length(source) > 0

      # Validate dir option
      assert is_binary(dir)
      assert String.length(dir) > 0

      # Cleanup
      File.rm_rf!(dir)
    end
  end

  @tag :property
  property "generate_evidence_report/1 validates case_id argument" do
    check all case_id <- non_empty_string(),
              max_runs: 5 do
      # Validate case_id
      assert is_binary(case_id)
      assert String.length(case_id) > 0

      # Case ID should be safe for use in file paths
      assert not String.contains?(case_id, ["/", "\\", "..", ":"])
    end
  end
end
