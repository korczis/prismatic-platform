defmodule PrismaticOsintCore.Hypothesis.EvidenceTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Hypothesis.Evidence

  describe "new/4" do
    test "creates evidence with required fields" do
      e = Evidence.new("H-123", "httpx", "raw output data")

      assert e.hypothesis_id == "H-123"
      assert e.source == "httpx"
      assert e.raw_data == "raw output data"
      assert e.parse_status == :raw
      assert e.trust == 0.0
      assert String.starts_with?(e.id, "E-")
    end

    test "creates evidence with parsed data" do
      e =
        Evidence.new("H-123", "httpx", "raw",
          parsed_data: %{status: 200, url: "https://example.com"}
        )

      assert e.parse_status == :parsed
      assert e.parsed_data.status == 200
    end

    test "creates evidence with support indicator" do
      e =
        Evidence.new("H-123", "httpx", "raw",
          supports: true,
          trust: 0.5
        )

      assert e.supports == true
      assert e.trust == 0.5
    end
  end

  describe "tool_unavailable/4" do
    test "creates structured unavailable evidence" do
      e = Evidence.tool_unavailable("H-123", "amass", "4.2.0", "Run bootstrap script")

      assert e.source == "amass"
      assert e.parse_status == :parsed
      # High trust for meta-signals
      assert e.trust == 1.0
      assert e.supports == nil
      assert e.metadata.signal_type == :tool_unavailable
      assert e.parsed_data.type == :tool_unavailable
      assert e.parsed_data.tool == "amass"
      assert e.parsed_data.version == "4.2.0"
      assert e.parsed_data.hint == "Run bootstrap script"
    end
  end

  describe "mark_parsed/2" do
    test "updates parse status and data" do
      e = Evidence.new("H-123", "httpx", "raw")
      assert e.parse_status == :raw

      e = Evidence.mark_parsed(e, %{status: 200})
      assert e.parse_status == :parsed
      assert e.parsed_data.status == 200
    end
  end

  describe "mark_failed/2" do
    test "updates parse status and stores error" do
      e = Evidence.new("H-123", "httpx", "malformed output")

      e = Evidence.mark_failed(e, "Invalid JSON")
      assert e.parse_status == :failed
      assert e.metadata.parse_error == "Invalid JSON"
    end
  end

  describe "set_support/2" do
    test "sets support indicator" do
      e = Evidence.new("H-123", "httpx", "raw")
      assert e.supports == nil

      e = Evidence.set_support(e, true)
      assert e.supports == true

      e = Evidence.set_support(e, false)
      assert e.supports == false
    end
  end

  describe "to_dsl/1" do
    test "encodes to DSL format" do
      e = Evidence.new("H-123", "httpx", "raw", predicate: "http_ok(domain#example.com)")

      dsl = Evidence.to_dsl(e)
      assert String.contains?(dsl, "E{for=H-123,source=httpx")
      assert String.contains?(dsl, "http_ok(domain#example.com)")
      assert String.contains?(dsl, "!raw")
    end
  end
end
