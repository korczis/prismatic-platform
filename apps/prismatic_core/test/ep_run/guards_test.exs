defmodule EpRun.GuardsTest do
  @moduledoc """
  Comprehensive test suite for EpRun.Guards module.

  This module tests all guard macros for the epistemic run system,
  covering:
  - Valid inputs across boundary conditions
  - Invalid inputs and edge cases
  - Boundary value analysis
  - Type coercion prevention
  - Guard composition scenarios
  """
  use ExUnit.Case, async: true
  import EpRun.Guards

  # =============================================================================
  # Tests for is_pct/1 guard (percentage validation: 0-100)
  # =============================================================================

  describe "is_pct/1" do
    test "accepts valid percentages" do
      assert valid_pct?(0)
      assert valid_pct?(50)
      assert valid_pct?(100)
      assert valid_pct?(0.0)
      assert valid_pct?(50.5)
      assert valid_pct?(100.0)
    end

    test "rejects values below 0" do
      refute valid_pct?(-1)
      refute valid_pct?(-0.001)
      refute valid_pct?(-100)
    end

    test "rejects values above 100" do
      refute valid_pct?(101)
      refute valid_pct?(100.001)
      refute valid_pct?(1000)
    end

    test "rejects non-numeric values" do
      refute valid_pct?(nil)
      refute valid_pct?("50")
      refute valid_pct?(:fifty)
      refute valid_pct?([50])
    end

    test "handles boundary values precisely" do
      assert valid_pct?(0)
      assert valid_pct?(100)
      # Just inside bounds
      assert valid_pct?(0.000001)
      assert valid_pct?(99.999999)
    end
  end

  # Helper function to test is_pct guard at runtime
  defp valid_pct?(value) when is_pct(value), do: true
  defp valid_pct?(_value), do: false

  # =============================================================================
  # Tests for is_ratio/1 guard (ratio validation: 0.0-1.0)
  # =============================================================================

  describe "is_ratio/1" do
    test "accepts valid ratios" do
      assert valid_ratio?(0.0)
      assert valid_ratio?(0.5)
      assert valid_ratio?(1.0)
      assert valid_ratio?(0.25)
      assert valid_ratio?(0.75)
    end

    test "rejects ratios below 0.0" do
      refute valid_ratio?(-0.001)
      refute valid_ratio?(-1.0)
      refute valid_ratio?(-0.5)
    end

    test "rejects ratios above 1.0" do
      refute valid_ratio?(1.001)
      refute valid_ratio?(2.0)
      refute valid_ratio?(1.5)
    end

    test "rejects integers (requires float)" do
      # is_ratio requires is_float, so integers should be rejected
      refute valid_ratio?(0)
      refute valid_ratio?(1)
    end

    test "rejects non-numeric values" do
      refute valid_ratio?(nil)
      refute valid_ratio?("0.5")
      refute valid_ratio?(:half)
      refute valid_ratio?([0.5])
    end

    test "handles boundary values precisely" do
      assert valid_ratio?(0.0)
      assert valid_ratio?(1.0)
      # Just inside bounds
      assert valid_ratio?(0.0000001)
      assert valid_ratio?(0.9999999)
    end
  end

  # Helper function to test is_ratio guard at runtime
  defp valid_ratio?(value) when is_ratio(value), do: true
  defp valid_ratio?(_value), do: false

  # =============================================================================
  # Tests for is_nonneg_ms/1 guard (non-negative milliseconds)
  # =============================================================================

  describe "is_nonneg_ms/1" do
    test "accepts valid non-negative milliseconds" do
      assert valid_nonneg_ms?(0)
      assert valid_nonneg_ms?(1)
      assert valid_nonneg_ms?(1000)
      assert valid_nonneg_ms?(999_999_999)
    end

    test "rejects negative values" do
      refute valid_nonneg_ms?(-1)
      refute valid_nonneg_ms?(-1000)
      refute valid_nonneg_ms?(-999_999)
    end

    test "rejects floats" do
      refute valid_nonneg_ms?(0.0)
      refute valid_nonneg_ms?(1.5)
      refute valid_nonneg_ms?(1000.0)
    end

    test "rejects non-numeric values" do
      refute valid_nonneg_ms?(nil)
      refute valid_nonneg_ms?("100")
      refute valid_nonneg_ms?(:ms)
      refute valid_nonneg_ms?([100])
    end

    test "handles large values" do
      # Typical max timestamp values
      assert valid_nonneg_ms?(9_223_372_036_854_775_807)
    end
  end

  # Helper function to test is_nonneg_ms guard at runtime
  defp valid_nonneg_ms?(value) when is_nonneg_ms(value), do: true
  defp valid_nonneg_ms?(_value), do: false

  # =============================================================================
  # Tests for is_nonempty_bin/1 guard (non-empty binary)
  # =============================================================================

  describe "is_nonempty_bin/1" do
    test "accepts non-empty binaries" do
      assert valid_nonempty_bin?("hello")
      assert valid_nonempty_bin?("a")
      assert valid_nonempty_bin?("hello world")
      assert valid_nonempty_bin?("  ")  # whitespace is still content
      assert valid_nonempty_bin?(<<0>>)  # null byte is content
    end

    test "rejects empty binaries" do
      refute valid_nonempty_bin?("")
      refute valid_nonempty_bin?(<<>>)
    end

    test "rejects non-binary values" do
      refute valid_nonempty_bin?(nil)
      refute valid_nonempty_bin?(123)
      refute valid_nonempty_bin?(:hello)
      refute valid_nonempty_bin?(~c"hello")
      refute valid_nonempty_bin?(%{})
    end

    test "handles UTF-8 content" do
      assert valid_nonempty_bin?("Ahoj svete")
      assert valid_nonempty_bin?("Hello world")
      assert valid_nonempty_bin?("Emoji: test")
    end
  end

  # Helper function to test is_nonempty_bin guard at runtime
  defp valid_nonempty_bin?(value) when is_nonempty_bin(value), do: true
  defp valid_nonempty_bin?(_value), do: false

  # =============================================================================
  # Tests for is_valid_node_kind/1 guard
  # =============================================================================

  describe "is_valid_node_kind/1" do
    test "accepts valid node kinds" do
      assert valid_node_kind?(:query)
      assert valid_node_kind?(:evidence)
      assert valid_node_kind?(:synthesis)
    end

    test "rejects invalid node kinds" do
      refute valid_node_kind?(:invalid)
      refute valid_node_kind?(:node)
      refute valid_node_kind?(:claim)
      refute valid_node_kind?(:analysis)
    end

    test "rejects non-atom values" do
      refute valid_node_kind?("query")
      refute valid_node_kind?(1)
      refute valid_node_kind?(nil)
      refute valid_node_kind?([:query])
    end
  end

  # Helper function to test is_valid_node_kind guard at runtime
  defp valid_node_kind?(value) when is_valid_node_kind(value), do: true
  defp valid_node_kind?(_value), do: false

  # =============================================================================
  # Tests for is_valid_edge_kind/1 guard
  # =============================================================================

  describe "is_valid_edge_kind/1" do
    test "accepts valid edge kinds" do
      assert valid_edge_kind?(:supports)
      assert valid_edge_kind?(:contradicts)
      assert valid_edge_kind?(:derives)
    end

    test "rejects invalid edge kinds" do
      refute valid_edge_kind?(:invalid)
      refute valid_edge_kind?(:connects)
      refute valid_edge_kind?(:link)
      refute valid_edge_kind?(:references)
    end

    test "rejects non-atom values" do
      refute valid_edge_kind?("supports")
      refute valid_edge_kind?(1)
      refute valid_edge_kind?(nil)
      refute valid_edge_kind?([:supports])
    end
  end

  # Helper function to test is_valid_edge_kind guard at runtime
  defp valid_edge_kind?(value) when is_valid_edge_kind(value), do: true
  defp valid_edge_kind?(_value), do: false

  # =============================================================================
  # Tests for is_valid_stage/1 guard
  # =============================================================================

  describe "is_valid_stage/1" do
    test "accepts valid stages" do
      assert valid_stage?(:planned)
      assert valid_stage?(:executing)
      assert valid_stage?(:scored)
      assert valid_stage?(:merged)
      assert valid_stage?(:finalized)
      assert valid_stage?(:failed)
    end

    test "rejects invalid stages" do
      refute valid_stage?(:invalid)
      refute valid_stage?(:pending)
      refute valid_stage?(:running)
      refute valid_stage?(:complete)
      refute valid_stage?(:success)
    end

    test "rejects non-atom values" do
      refute valid_stage?("planned")
      refute valid_stage?(1)
      refute valid_stage?(nil)
      refute valid_stage?([:planned])
    end
  end

  # Helper function to test is_valid_stage guard at runtime
  defp valid_stage?(value) when is_valid_stage(value), do: true
  defp valid_stage?(_value), do: false

  # =============================================================================
  # Tests for is_valid_artifact_kind/1 guard
  # =============================================================================

  describe "is_valid_artifact_kind/1" do
    test "accepts valid artifact kinds" do
      assert valid_artifact_kind?(:md)
      assert valid_artifact_kind?(:json)
      assert valid_artifact_kind?(:binary)
    end

    test "rejects invalid artifact kinds" do
      refute valid_artifact_kind?(:invalid)
      refute valid_artifact_kind?(:text)
      refute valid_artifact_kind?(:html)
      refute valid_artifact_kind?(:xml)
    end

    test "rejects non-atom values" do
      refute valid_artifact_kind?("md")
      refute valid_artifact_kind?(1)
      refute valid_artifact_kind?(nil)
      refute valid_artifact_kind?([:md])
    end
  end

  # Helper function to test is_valid_artifact_kind guard at runtime
  defp valid_artifact_kind?(value) when is_valid_artifact_kind(value), do: true
  defp valid_artifact_kind?(_value), do: false

  # =============================================================================
  # Tests for is_valid_run_id/1 guard
  # =============================================================================

  describe "is_valid_run_id/1" do
    test "accepts valid run IDs" do
      assert valid_run_id?("run-123")
      assert valid_run_id?("ep-run-abc-def")
      assert valid_run_id?("a")
      assert valid_run_id?("550e8400-e29b-41d4-a716-446655440000")
    end

    test "rejects empty run IDs" do
      refute valid_run_id?("")
      refute valid_run_id?(<<>>)
    end

    test "rejects non-binary values" do
      refute valid_run_id?(nil)
      refute valid_run_id?(123)
      refute valid_run_id?(:run_id)
      refute valid_run_id?(["run-123"])
    end
  end

  # Helper function to test is_valid_run_id guard at runtime
  defp valid_run_id?(value) when is_valid_run_id(value), do: true
  defp valid_run_id?(_value), do: false

  # =============================================================================
  # Tests for is_valid_node_id/1 guard
  # =============================================================================

  describe "is_valid_node_id/1" do
    test "accepts valid node IDs" do
      assert valid_node_id?("node-001")
      assert valid_node_id?("n1")
      assert valid_node_id?("a")
      assert valid_node_id?("query_node_abc123")
    end

    test "rejects empty node IDs" do
      refute valid_node_id?("")
      refute valid_node_id?(<<>>)
    end

    test "rejects non-binary values" do
      refute valid_node_id?(nil)
      refute valid_node_id?(123)
      refute valid_node_id?(:node_id)
      refute valid_node_id?(["node-001"])
    end
  end

  # Helper function to test is_valid_node_id guard at runtime
  defp valid_node_id?(value) when is_valid_node_id(value), do: true
  defp valid_node_id?(_value), do: false

  # =============================================================================
  # Tests for is_valid_timestamp/1 guard
  # =============================================================================

  describe "is_valid_timestamp/1" do
    test "accepts valid timestamps" do
      assert valid_timestamp?(0)
      assert valid_timestamp?(1_000_000)
      assert valid_timestamp?(System.monotonic_time(:millisecond) |> abs())
    end

    test "rejects negative timestamps" do
      refute valid_timestamp?(-1)
      refute valid_timestamp?(-1000)
    end

    test "rejects float timestamps" do
      refute valid_timestamp?(0.0)
      refute valid_timestamp?(1000.5)
    end

    test "rejects non-numeric values" do
      refute valid_timestamp?(nil)
      refute valid_timestamp?("1000")
      refute valid_timestamp?(:timestamp)
    end
  end

  # Helper function to test is_valid_timestamp guard at runtime
  defp valid_timestamp?(value) when is_valid_timestamp(value), do: true
  defp valid_timestamp?(_value), do: false

  # =============================================================================
  # Guard Composition Tests
  # =============================================================================

  describe "guard composition" do
    test "guards can be combined in function definitions" do
      # Test function using multiple guards
      assert process_valid_data(50, 0.5, 1000, "test") == :ok
      assert process_valid_data(-1, 0.5, 1000, "test") == :error
      assert process_valid_data(50, 1.5, 1000, "test") == :error
      assert process_valid_data(50, 0.5, -1, "test") == :error
      assert process_valid_data(50, 0.5, 1000, "") == :error
    end
  end

  # Helper function demonstrating guard composition
  defp process_valid_data(pct, ratio, ms, text)
       when is_pct(pct) and is_ratio(ratio) and is_nonneg_ms(ms) and is_nonempty_bin(text) do
    :ok
  end

  defp process_valid_data(_pct, _ratio, _ms, _text), do: :error

  # =============================================================================
  # Property-like Tests for Edge Cases
  # =============================================================================

  describe "edge case properties" do
    test "is_pct boundary precision" do
      # Ensure exact boundary values work
      Enum.each([0, 100, 0.0, 100.0], fn val ->
        assert valid_pct?(val), "Expected #{val} to be valid pct"
      end)

      # Ensure just outside boundaries fail
      Enum.each([-0.0001, 100.0001, -1, 101], fn val ->
        refute valid_pct?(val), "Expected #{val} to be invalid pct"
      end)
    end

    test "is_ratio requires float type" do
      # Integer 0 and 1 should fail because is_ratio requires is_float
      refute valid_ratio?(0)
      refute valid_ratio?(1)
      # Float equivalents should pass
      assert valid_ratio?(0.0)
      assert valid_ratio?(1.0)
    end

    test "all stage transitions use valid stages" do
      valid_stages = [:planned, :executing, :scored, :merged, :finalized, :failed]

      Enum.each(valid_stages, fn stage ->
        assert valid_stage?(stage), "Expected #{stage} to be valid stage"
      end)
    end
  end
end
