defmodule Prismatic.AIAD.Enhancement.TemplateParserTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIAD.Enhancement.TemplateParser

  @sample_template """
  ### 1. Enhanced Operational Protocols Section

  Add this section to agent specifications:

  ```markdown
  ## Enhanced Operational Protocols (Wave 4)

  This agent implements ARCHER SUPREME Wave 4 enhanced operational protocols.
  ```

  ### 2. Universal Async Pattern Reference

  Add this section for agents dealing with timing:

  ```markdown
  ## Universal Async Pattern (Wave 4)

  This agent leverages the validated universal async pattern.
  ```
  """

  describe "parse/1" do
    test "extracts all enhancement categories from template" do
      assert {:ok, parsed} = TemplateParser.parse(@sample_template)

      assert is_map(parsed)
      assert Map.has_key?(parsed, :operational_protocols)
      assert Map.has_key?(parsed, :async_pattern)
    end

    test "extracts operational protocols section content" do
      assert {:ok, parsed} = TemplateParser.parse(@sample_template)

      protocols = parsed.operational_protocols
      assert String.contains?(protocols, "Enhanced Operational Protocols (Wave 4)")
      assert String.contains?(protocols, "ARCHER SUPREME")
    end

    test "extracts async pattern section content" do
      assert {:ok, parsed} = TemplateParser.parse(@sample_template)

      async_pattern = parsed.async_pattern
      assert String.contains?(async_pattern, "Universal Async Pattern (Wave 4)")
      assert String.contains?(async_pattern, "validated universal async pattern")
    end
  end

  describe "section_title/1" do
    test "returns correct title for operational protocols" do
      assert TemplateParser.section_title(:operational_protocols) ==
        "## Enhanced Operational Protocols (Wave 4)"
    end

    test "returns correct title for async pattern" do
      assert TemplateParser.section_title(:async_pattern) ==
        "## Universal Async Pattern (Wave 4)"
    end
  end

  describe "enhancement_description/1" do
    test "returns human-readable description for operational protocols" do
      assert TemplateParser.enhancement_description(:operational_protocols) ==
        "Enhanced Operational Protocols"
    end

    test "returns human-readable description for async pattern" do
      assert TemplateParser.enhancement_description(:async_pattern) ==
        "Universal Async Pattern"
    end
  end
end
