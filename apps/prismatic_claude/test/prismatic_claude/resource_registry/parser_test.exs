defmodule PrismaticClaude.ResourceRegistry.ParserTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.ResourceRegistry.Parser

  describe "parse_metadata/3 for markdown files" do
    test "parses YAML frontmatter correctly" do
      content = """
      ---
      name: Test Agent
      version: 1.0.0
      domain: testing
      capabilities:
        - testing
        - validation
      tags: [agent, test]
      ---

      # Test Agent

      This is a test agent for parsing.
      """

      result = Parser.parse_metadata(content, :agent, "test.md")

      assert result["name"] == "Test Agent"
      assert result["version"] == "1.0.0"
      assert result["domain"] == "testing"
      assert result["capabilities"] == ["testing", "validation"]
      assert result["tags"] == ["agent", "test"]
      # Extracted from markdown
      assert result["title"] == "Test Agent"
    end

    test "handles malformed YAML frontmatter gracefully" do
      content = """
      ---
      name: Test Agent
      invalid_yaml: [unclosed list
      ---

      # Test Agent
      """

      result = Parser.parse_metadata(content, :agent, "test.md")

      # Should still extract markdown title even if YAML fails
      assert result["title"] == "Test Agent"
    end

    test "extracts markdown structure when no frontmatter present" do
      content = """
      # Main Title

      This is the description paragraph.

      ## Section 1

      Content here.

      ## Section 2

      More content.

      ### Subsection

      Nested content.
      """

      result = Parser.parse_metadata(content, :agent, "test.md")

      assert result["title"] == "Main Title"
      assert result["description"] == "This is the description paragraph."
      assert is_list(result["headings"])
      assert length(result["headings"]) == 4

      # Check heading structure
      headings = result["headings"]
      assert Enum.find(headings, &(&1.title == "Main Title" and &1.level == 1))
      assert Enum.find(headings, &(&1.title == "Section 1" and &1.level == 2))
      assert Enum.find(headings, &(&1.title == "Subsection" and &1.level == 3))
    end

    test "extracts agent-specific patterns" do
      content = """
      ---
      name: Orchestration Agent
      ---

      # Orchestration Agent

      Domain: orchestration
      Capabilities: [coordination, strategy, execution]
      Commands: [orchestrate, coordinate, execute]
      Agent Type: supreme
      Version: 2.1.0
      """

      result = Parser.parse_metadata(content, :agent, "test.md")

      assert result["name"] == "Orchestration Agent"
      assert result["domain"] == "orchestration"
      assert result["capabilities"] == ["coordination", "strategy", "execution"]
      assert result["commands"] == ["orchestrate", "coordinate", "execute"]
      assert result["agent_type"] == "supreme"
      assert result["version"] == "2.1.0"
    end

    test "extracts command-specific patterns" do
      content = """
      # Test Command

      Usage: test [options] <target>

      ## Parameters

      - `target`: The target to test
      - `--verbose`: Enable verbose output
      - `--timeout`: Set timeout value

      ## Examples

      ```bash
      test --verbose myapp
      test --timeout=30 myapp
      ```

      Domain: testing
      """

      result = Parser.parse_metadata(content, :command, "test.md")

      assert result["title"] == "Test Command"
      assert result["usage"] == "test [options] <target>"
      assert result["domain"] == "testing"
      assert is_list(result["parameters"])
      assert length(result["parameters"]) == 3
      assert is_list(result["examples"])
      assert length(result["examples"]) == 2

      # Check parameter structure
      target_param = Enum.find(result["parameters"], &(&1.name == "target"))
      assert target_param.description == "The target to test"
    end

    test "extracts policy-specific patterns" do
      content = """
      # Security Policy

      Enforcement: strict
      Compliance: GDPR, SOC2

      This policy defines security requirements.
      """

      result = Parser.parse_metadata(content, :policy, "test.md")

      assert result["title"] == "Security Policy"
      assert result["enforcement"] == "strict"
      assert result["compliance"] == "GDPR, SOC2"
    end

    test "extracts workflow-specific patterns" do
      content = """
      # Deployment Workflow

      Triggers: [push, release]

      1. Run tests
      2. Build application
      3. Deploy to staging
      4. Run smoke tests
      5. Deploy to production
      """

      result = Parser.parse_metadata(content, :workflow, "test.md")

      assert result["title"] == "Deployment Workflow"
      assert result["triggers"] == ["push", "release"]
      assert is_list(result["steps"])
      assert length(result["steps"]) == 5
      assert Enum.member?(result["steps"], "Run tests")
      assert Enum.member?(result["steps"], "Deploy to production")
    end

    test "handles empty content gracefully" do
      result = Parser.parse_metadata("", :agent, "test.md")
      assert is_map(result)
    end

    test "handles content with only whitespace" do
      result = Parser.parse_metadata("   \n  \t  \n  ", :agent, "test.md")
      assert is_map(result)
    end

    test "extracts version info from various patterns" do
      content = """
      Version: 1.2.3
      version 2.0.0
      VERSION: 3.1.4
      """

      result = Parser.parse_metadata(content, :agent, "test.md")
      # Should find the first version pattern
      assert result["version"] == "1.2.3"
    end

    test "extracts tags from various formats" do
      test_cases = [
        {"tags: [agent, test, osint]", ["agent", "test", "osint"]},
        {"tags: agent, test, osint", ["agent", "test", "osint"]},
        {~s(Tags: ["security", "monitoring"]), ["security", "monitoring"]},
        {"TAGS: security; monitoring; alerts", ["security", "monitoring", "alerts"]}
      ]

      for {content, expected} <- test_cases do
        result = Parser.parse_metadata(content, :agent, "test.md")
        assert result["tags"] == expected
      end
    end
  end

  describe "parse_metadata/3 for JSON files" do
    test "parses valid JSON correctly" do
      content = """
      {
        "name": "Test Config",
        "version": "1.0.0",
        "settings": {
          "enabled": true,
          "timeout": 5000
        },
        "features": ["feature1", "feature2"]
      }
      """

      result = Parser.parse_metadata(content, :metadata, "config.json")

      assert result["name"] == "Test Config"
      assert result["version"] == "1.0.0"
      assert result["settings"]["enabled"] == true
      assert result["settings"]["timeout"] == 5000
      assert result["features"] == ["feature1", "feature2"]
    end

    test "handles invalid JSON gracefully" do
      content = """
      {
        "name": "Test Config",
        "invalid": json here
      }
      """

      result = Parser.parse_metadata(content, :metadata, "config.json")

      # Should return empty map for invalid JSON
      assert result == %{}
    end

    test "handles JSON arrays as content" do
      content = """
      ["item1", "item2", "item3"]
      """

      result = Parser.parse_metadata(content, :metadata, "config.json")

      # Arrays get wrapped in content key
      assert result["content"] == ["item1", "item2", "item3"]
    end

    test "handles JSON primitives as content" do
      test_cases = [
        {"\"simple string\"", "simple string"},
        {"42", 42},
        {"true", true},
        {"null", nil}
      ]

      for {content, expected} <- test_cases do
        result = Parser.parse_metadata(content, :metadata, "config.json")
        assert result["content"] == expected
      end
    end
  end

  describe "parse_metadata/3 for YAML files" do
    test "parses valid YAML correctly" do
      content = """
      name: Test Config
      version: 1.0.0
      settings:
        enabled: true
        timeout: 5000
      features:
        - feature1
        - feature2
      """

      result = Parser.parse_metadata(content, :metadata, "config.yaml")

      assert result["name"] == "Test Config"
      assert result["version"] == "1.0.0"
      assert result["settings"]["enabled"] == true
      assert result["settings"]["timeout"] == 5000
      assert result["features"] == ["feature1", "feature2"]
    end

    test "handles invalid YAML gracefully" do
      content = """
      name: Test Config
      invalid: [unclosed list
      more: content
      """

      result = Parser.parse_metadata(content, :metadata, "config.yaml")

      # Should return empty map for invalid YAML
      assert result == %{}
    end

    test "works with both .yaml and .yml extensions" do
      content = "name: Test"

      result_yaml = Parser.parse_metadata(content, :metadata, "config.yaml")
      result_yml = Parser.parse_metadata(content, :metadata, "config.yml")

      assert result_yaml["name"] == "Test"
      assert result_yml["name"] == "Test"
    end
  end

  describe "parse_metadata/3 for unknown file types" do
    test "attempts generic pattern extraction" do
      content = """
      Title: Generic Document
      Version: 1.5.0
      Tags: generic, document, test

      This is a generic document with some patterns to extract.
      """

      result = Parser.parse_metadata(content, :unknown, "document.txt")

      assert result["title"] == "Generic Document"
      assert result["version"] == "1.5.0"
      assert result["tags"] == ["generic", "document", "test"]
    end

    test "returns empty map for unrecognizable content" do
      content = "random content with no patterns 12345 !@#$%"

      result = Parser.parse_metadata(content, :unknown, "random.bin")

      # Should return empty map when no patterns are found
      assert result == %{}
    end
  end

  describe "error handling and edge cases" do
    test "handles very large content efficiently" do
      # Generate large content
      large_content = """
      ---
      name: Large Document
      ---

      # Large Document

      #{String.duplicate("This is a large document with lots of content. ", 10_000)}
      """

      start_time = System.monotonic_time(:microsecond)
      result = Parser.parse_metadata(large_content, :agent, "large.md")
      end_time = System.monotonic_time(:microsecond)

      duration_ms = (end_time - start_time) / 1000

      assert result["name"] == "Large Document"
      assert result["title"] == "Large Document"

      # Should complete in reasonable time (less than 1 second)
      assert duration_ms < 1000
    end

    test "handles content with special characters" do
      content = """
      ---
      name: Special Characters Test
      description: "Content with émojis 🎉, ünicode, and spëcial chars"
      ---

      # Test with Special Characters

      This content has émojis 🎉, ünicode characters, and spëcial symbols: @#$%^&*()
      """

      result = Parser.parse_metadata(content, :agent, "special.md")

      assert result["name"] == "Special Characters Test"
      assert String.contains?(result["description"], "émojis 🎉")
      assert result["title"] == "Test with Special Characters"
    end

    test "handles extremely nested structures" do
      content = """
      {
        "level1": {
          "level2": {
            "level3": {
              "level4": {
                "level5": {
                  "deeply_nested": "value"
                }
              }
            }
          }
        }
      }
      """

      result = Parser.parse_metadata(content, :metadata, "nested.json")

      assert get_in(result, ["level1", "level2", "level3", "level4", "level5", "deeply_nested"]) == "value"
    end

    test "handles mixed content types robustly" do
      content = """
      ---
      mixed_array: [1, "string", true, null, {"nested": "object"}]
      mixed_object:
        number: 42
        string: "hello"
        boolean: false
        nested_array: [1, 2, 3]
      ---

      # Mixed Content Test
      """

      result = Parser.parse_metadata(content, :agent, "mixed.md")

      assert result["mixed_array"] == [1, "string", true, nil, %{"nested" => "object"}]
      assert result["mixed_object"]["number"] == 42
      assert result["mixed_object"]["string"] == "hello"
      assert result["mixed_object"]["boolean"] == false
      assert result["mixed_object"]["nested_array"] == [1, 2, 3]
    end

    test "handles content with null bytes" do
      content = "Test content\0with null\0bytes"

      result = Parser.parse_metadata(content, :agent, "null.md")

      # Should handle gracefully and not crash
      assert is_map(result)
    end

    test "handles content with only frontmatter" do
      content = """
      ---
      name: Only Frontmatter
      version: 1.0.0
      ---
      """

      result = Parser.parse_metadata(content, :agent, "frontmatter.md")

      assert result["name"] == "Only Frontmatter"
      assert result["version"] == "1.0.0"
    end

    test "handles content with only markdown" do
      content = """
      # Only Markdown

      This content has no frontmatter, only markdown.

      ## Section

      Some content here.
      """

      result = Parser.parse_metadata(content, :agent, "markdown.md")

      assert result["title"] == "Only Markdown"
      assert result["description"] == "This content has no frontmatter, only markdown."
      assert is_list(result["headings"])
    end

    test "handles malformed frontmatter delimiters" do
      content = """
      --
      name: Malformed
      --

      # Content
      """

      result = Parser.parse_metadata(content, :agent, "malformed.md")

      # Should treat as regular content since delimiters are wrong
      assert result["title"] == "Content"
      refute Map.has_key?(result, "name")
    end

    test "handles frontmatter without closing delimiter" do
      content = """
      ---
      name: Unclosed
      version: 1.0.0

      # Regular Content

      This looks like content but frontmatter wasn't closed.
      """

      result = Parser.parse_metadata(content, :agent, "unclosed.md")

      # Should not parse as frontmatter
      assert result["title"] == "Regular Content"
      refute Map.has_key?(result, "name")
    end

    test "handles empty frontmatter" do
      content = """
      ---
      ---

      # Empty Frontmatter

      Content after empty frontmatter.
      """

      result = Parser.parse_metadata(content, :agent, "empty.md")

      assert result["title"] == "Empty Frontmatter"
    end
  end

  describe "content enhancement and analysis" do
    test "enhances frontmatter with content analysis" do
      content = """
      ---
      name: Enhanced Agent
      ---

      # Enhanced Agent

      ## Capabilities

      This agent has multiple capabilities.

      ## Commands

      Available commands for this agent.
      """

      result = Parser.parse_metadata(content, :agent, "enhanced.md")

      # Should have both frontmatter and content analysis
      assert result["name"] == "Enhanced Agent"
      assert result["title"] == "Enhanced Agent"
      assert is_list(result["headings"])

      # Should find headings from content
      capabilities_heading = Enum.find(result["headings"], &(&1.title == "Capabilities"))
      commands_heading = Enum.find(result["headings"], &(&1.title == "Commands"))
      assert capabilities_heading
      assert commands_heading
    end

    test "processes different resource types with type-specific analysis" do
      base_content = "Title: Test Resource\nVersion: 1.0.0\n"

      types = [:agent, :command, :policy, :workflow, :session, :metadata]

      for type <- types do
        result = Parser.parse_metadata(base_content, type, "test.md")
        assert result["title"] == "Test Resource"
        assert result["version"] == "1.0.0"
      end
    end

    test "extracts comprehensive agent metadata" do
      content = """
      ---
      name: Comprehensive Agent
      version: 2.0.0
      ---

      # Comprehensive Agent

      Domain: comprehensive
      Capabilities: [analysis, synthesis, execution]
      Commands: [analyze, synthesize, execute]
      Agent Type: specialist
      """

      result = Parser.parse_metadata(content, :agent, "comprehensive.md")

      # Should have all agent-specific fields
      assert result["name"] == "Comprehensive Agent"
      assert result["version"] == "2.0.0"
      assert result["domain"] == "comprehensive"
      assert result["capabilities"] == ["analysis", "synthesis", "execution"]
      assert result["commands"] == ["analyze", "synthesize", "execute"]
      assert result["agent_type"] == "specialist"
    end

    test "case insensitive pattern matching" do
      content = """
      NAME: Case Test
      VERSION: 1.0.0
      DOMAIN: testing
      CAPABILITIES: [testing]
      """

      result = Parser.parse_metadata(content, :agent, "case.md")

      assert result["name"] == "Case Test"
      assert result["version"] == "1.0.0"
      assert result["domain"] == "testing"
      assert result["capabilities"] == ["testing"]
    end
  end
end
