defmodule Knowledge.FrontmatterTest do
  use ExUnit.Case, async: true

  alias Knowledge.Frontmatter

  describe "YAML frontmatter" do
    test "parses a standard --- fenced YAML block" do
      content = """
      ---
      title: Foo
      status: active
      topics:
        - agents
        - architecture
      ---
      # Foo

      Body text.
      """

      {yaml, bold, body, parse_error} = Frontmatter.parse(content)

      assert yaml["title"] == "Foo"
      assert yaml["status"] == "active"
      assert yaml["topics"] == ["agents", "architecture"]
      assert bold == %{}
      assert String.trim(body) == "# Foo\n\nBody text." |> String.trim()
      assert parse_error == nil
    end

    test "returns empty map, no error, and original content when no YAML fence present" do
      content = "# Just a heading\n\nSome text."
      {yaml, _bold, body, parse_error} = Frontmatter.parse(content)

      assert yaml == %{}
      assert body == content
      assert parse_error == nil
    end

    test "malformed YAML does not crash, but IS surfaced as a distinct parse_error" do
      # This is the case an AI review flagged: a --- fence WAS present, but
      # its contents didn't parse. That must be distinguishable from "no
      # frontmatter at all" (the case above) — silently collapsing both
      # into the same {%{}, ...} outcome would make a malformed document's
      # title/status/topics vanish with zero signal anywhere, contradicting
      # this module's own "never guess, mark unknown explicitly" goal.
      content = """
      ---
      title: [unterminated
      ---
      body
      """

      {yaml, _bold, _body, parse_error} = Frontmatter.parse(content)

      assert yaml == %{}
      assert {:yaml, _reason} = parse_error
    end
  end

  describe "TOML frontmatter (Zola/sites-promo-content convention)" do
    test "parses a flat TOML block with a [taxonomies] table" do
      content = """
      +++
      title = "For Media"
      description = "Some description"
      weight = 8

      [taxonomies]
      tags = ["moderation", "ai-safety"]
      categories = ["applications", "media"]
      +++
      # For Media

      Body text.
      """

      {toml, bold, body, parse_error} = Frontmatter.parse(content)

      assert toml["title"] == "For Media"
      assert toml["weight"] == 8
      assert toml["tags"] == ["moderation", "ai-safety"]
      assert toml["categories"] == ["applications", "media"]
      assert bold == %{}
      assert body =~ "# For Media"
      assert parse_error == nil
    end

    test "does not crash on a malformed (unterminated) +++ block" do
      content = """
      +++
      title = "Unterminated
      # no closing +++ fence at all
      """

      {toml, _bold, body, parse_error} = Frontmatter.parse(content)

      # No closing fence means the +++ regex never matches, so this falls
      # through as plain body content rather than crashing — the same
      # "absent, not guessed" contract as the YAML malformed-input case.
      # Note: unlike YAML, an absent TOML fence has no distinct
      # error-vs-absent tracking yet (TOML is a secondary fallback format;
      # see Knowledge.Frontmatter moduledoc for scope).
      assert toml == %{}
      assert body == content
      assert parse_error == nil
    end

    test "a [extra] table beyond [taxonomies] is skipped, not merged into top-level keys" do
      content = """
      +++
      title = "Foo"

      [taxonomies]
      tags = ["a"]

      [extra]
      unrelated_field = "should not leak into the flat map"
      +++
      Body.
      """

      {toml, _bold, _body, _parse_error} = Frontmatter.parse(content)

      assert toml["title"] == "Foo"
      assert toml["tags"] == ["a"]
      refute Map.has_key?(toml, "unrelated_field")
    end

    test "TOML is only attempted when no YAML frontmatter was found" do
      # A file can't sensibly have both; YAML (---) takes priority per
      # Frontmatter.parse/1's documented fallback order.
      content = """
      ---
      title: YAML wins
      ---
      +++
      title = "TOML ignored"
      +++
      Body.
      """

      {metadata, _bold, _body, parse_error} = Frontmatter.parse(content)
      assert metadata["title"] == "YAML wins"
      assert parse_error == nil
    end
  end

  describe "bold-line metadata (ADR/policy convention)" do
    test "extracts **Key:** Value lines from the document header" do
      content = """
      # ADR-0017: Storage Backend Choice

      **Status:** Accepted
      **Date:** 2026-03-01
      **Supersedes:** ADR-0012
      **Superseded by:** None

      ## Context

      Some prose that also has **bold text** but is not metadata.
      """

      {yaml, bold, _body, _parse_error} = Frontmatter.parse(content)

      assert yaml == %{}
      assert bold["status"] == "Accepted"
      assert bold["date"] == "2026-03-01"
      assert bold["supersedes"] == "ADR-0012"
      assert bold["superseded_by"] == "None"
      refute Map.has_key?(bold, "bold_text")
    end

    test "only scans the first ~30 lines for bold metadata" do
      preamble = String.duplicate("filler line\n", 40)

      content = """
      #{preamble}
      **Status:** Accepted
      """

      {_yaml, bold, _body, _parse_error} = Frontmatter.parse(content)
      refute Map.has_key?(bold, "status")
    end
  end
end
