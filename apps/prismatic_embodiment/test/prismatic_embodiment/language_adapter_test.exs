defmodule PrismaticEmbodiment.LanguageAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticEmbodiment.LanguageAdapter
  alias PrismaticEmbodiment.Community

  defp load_community(platform, opts \\ %{}) do
    {:ok, community} = Community.load("test_#{platform}", Map.put(opts, :platform, platform))
    community
  end

  describe "analyze/2" do
    test "returns adaptation for discourse community" do
      community = load_community(:discourse)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      assert is_list(adaptation.terminology)
      assert is_list(adaptation.slang)
      assert is_list(adaptation.abbreviations)
      assert is_map(adaptation.formality_profile)
      assert is_map(adaptation.tone_profile)
      assert is_map(adaptation.communication_patterns)
      assert %DateTime{} = adaptation.analyzed_at
    end

    test "returns adaptation for github community" do
      community = load_community(:github)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      term_names = Enum.map(adaptation.terminology, & &1.term)
      assert "PR" in term_names
      assert "issue" in term_names
    end

    test "returns adaptation for reddit community" do
      community = load_community(:reddit)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      term_names = Enum.map(adaptation.terminology, & &1.term)
      assert "karma" in term_names
      assert "subreddit" in term_names
    end

    test "returns adaptation for slack community" do
      community = load_community(:slack)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      term_names = Enum.map(adaptation.terminology, & &1.term)
      assert "channel" in term_names
      assert "thread" in term_names
    end

    test "excludes slang when include_slang is false" do
      community = load_community(:discourse)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{include_slang: false})
      assert adaptation.slang == []
    end

    test "excludes formality when include_formality is false" do
      community = load_community(:discourse)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{include_formality: false})
      assert adaptation.formality_profile == %{}
    end

    test "excludes tone when include_tone is false" do
      community = load_community(:discourse)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{include_tone: false})
      assert adaptation.tone_profile == %{}
    end

    test "includes topic-specific terminology" do
      community = load_community(:discourse, %{topics: ["elixir", "phoenix"]})
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      term_names = Enum.map(adaptation.terminology, & &1.term)
      assert "elixir" in term_names
      assert "phoenix" in term_names
    end

    test "deduplicates terminology by term name" do
      community = load_community(:custom, %{topics: ["post"]})
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      term_counts = Enum.frequencies_by(adaptation.terminology, & &1.term)

      for {_term, count} <- term_counts do
        assert count == 1
      end
    end

    test "limits terminology to 50 entries" do
      many_topics = Enum.map(1..100, fn i -> "topic_#{i}" end)
      community = load_community(:discourse, %{topics: many_topics})
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      assert length(adaptation.terminology) <= 50
    end

    test "slang includes common internet slang" do
      community = load_community(:discourse)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      expressions = Enum.map(adaptation.slang, & &1.expression)
      assert "IMHO" in expressions
      assert "TL;DR" in expressions
      assert "YMMV" in expressions
    end

    test "reddit slang includes platform-specific entries" do
      community = load_community(:reddit)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      expressions = Enum.map(adaptation.slang, & &1.expression)
      assert "OP" in expressions
      assert "TIL" in expressions
    end

    test "github slang includes developer culture entries" do
      community = load_community(:github)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      expressions = Enum.map(adaptation.slang, & &1.expression)
      assert "LGTM" in expressions
      assert "WIP" in expressions
    end

    test "abbreviations include common entries" do
      community = load_community(:discourse)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      short_forms = Enum.map(adaptation.abbreviations, & &1.short_form)
      assert "ASAP" in short_forms
      assert "FYI" in short_forms
      assert "BTW" in short_forms
    end

    test "github abbreviations include technical entries" do
      community = load_community(:github)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      short_forms = Enum.map(adaptation.abbreviations, & &1.short_form)
      assert "CI" in short_forms
      assert "CD" in short_forms
      assert "PR" in short_forms
    end

    test "gitlab abbreviations include technical entries" do
      community = load_community(:gitlab)
      {:ok, adaptation} = LanguageAdapter.analyze(community, %{})
      short_forms = Enum.map(adaptation.abbreviations, & &1.short_form)
      assert "CI" in short_forms
    end
  end

  describe "get_terminology/2" do
    test "returns terminology list for community" do
      community = load_community(:discourse)
      {:ok, terminology} = LanguageAdapter.get_terminology(community)
      assert is_list(terminology)
      assert length(terminology) > 0
    end

    test "terminology entries have required fields" do
      community = load_community(:discourse)
      {:ok, terminology} = LanguageAdapter.get_terminology(community)

      for entry <- terminology do
        assert is_binary(entry.term)
        assert is_binary(entry.definition)
        assert is_float(entry.frequency)
        assert is_list(entry.context)
      end
    end

    test "custom platform returns generic post terminology" do
      community = load_community(:custom)
      {:ok, terminology} = LanguageAdapter.get_terminology(community)
      term_names = Enum.map(terminology, & &1.term)
      assert "post" in term_names
    end
  end

  describe "analyze_style/2" do
    test "returns style analysis for community" do
      community = load_community(:discourse)
      {:ok, style} = LanguageAdapter.analyze_style(community)
      assert Map.has_key?(style, :formality)
      assert Map.has_key?(style, :tone)
      assert Map.has_key?(style, :patterns)
      assert Map.has_key?(style, :conventions)
      assert %DateTime{} = style.analyzed_at
    end

    test "formality level varies by platform" do
      platforms_formality = [
        {:stack_overflow, :formal},
        {:github, :neutral},
        {:discord, :very_informal},
        {:slack, :informal},
        {:reddit, :informal}
      ]

      for {platform, expected_level} <- platforms_formality do
        community = load_community(platform)
        {:ok, style} = LanguageAdapter.analyze_style(community)
        assert style.formality.overall_level == expected_level,
               "Expected #{expected_level} for #{platform}, got #{style.formality.overall_level}"
      end
    end

    test "tone dominant varies by platform" do
      community = load_community(:github)
      {:ok, style} = LanguageAdapter.analyze_style(community)
      assert style.tone.dominant_tone == :collaborative
    end

    test "stack_overflow tone is helpful" do
      community = load_community(:stack_overflow)
      {:ok, style} = LanguageAdapter.analyze_style(community)
      assert style.tone.dominant_tone == :helpful
    end

    test "conventions include common entries" do
      community = load_community(:discourse)
      {:ok, style} = LanguageAdapter.analyze_style(community)
      convention_names = Enum.map(style.conventions, & &1.convention)
      assert "greeting" in convention_names
      assert "sign_off" in convention_names
    end

    test "github conventions include commit format" do
      community = load_community(:github)
      {:ok, style} = LanguageAdapter.analyze_style(community)
      convention_names = Enum.map(style.conventions, & &1.convention)
      assert "commit_format" in convention_names
      assert "pr_template" in convention_names
    end

    test "stack_overflow conventions include mcve" do
      community = load_community(:stack_overflow)
      {:ok, style} = LanguageAdapter.analyze_style(community)
      convention_names = Enum.map(style.conventions, & &1.convention)
      assert "mcve" in convention_names
      assert "question_format" in convention_names
    end

    test "communication patterns include expected metrics" do
      community = load_community(:discourse)
      {:ok, style} = LanguageAdapter.analyze_style(community)
      patterns = style.patterns
      assert is_float(patterns.average_message_length)
      assert is_float(patterns.question_ratio)
      assert is_float(patterns.emoji_usage)
      assert is_float(patterns.link_sharing)
      assert is_float(patterns.code_sharing)
    end
  end

  describe "lookup_term/2" do
    test "finds existing term" do
      community = load_community(:discourse)
      {:ok, entry} = LanguageAdapter.lookup_term(community, "topic")
      assert entry.term == "topic"
      assert is_binary(entry.definition)
    end

    test "returns error for unknown term" do
      community = load_community(:discourse)
      assert {:error, :not_found} = LanguageAdapter.lookup_term(community, "nonexistent_xyz")
    end

    test "finds platform-specific terms" do
      community = load_community(:reddit)
      {:ok, entry} = LanguageAdapter.lookup_term(community, "karma")
      assert entry.term == "karma"
    end
  end

  describe "detect_formality/2" do
    test "detects formal text" do
      community = load_community(:discourse)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "Dear team, Hello to all members.")
      assert analysis.text_formality == :formal
    end

    test "detects informal text with slang" do
      community = load_community(:discourse)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "lol this is so cool tbh")
      assert analysis.text_formality == :informal
    end

    test "detects neutral text" do
      community = load_community(:discourse)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "The implementation works correctly.")
      assert analysis.text_formality == :neutral
    end

    test "returns community norm level" do
      community = load_community(:stack_overflow)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "test text")
      assert analysis.community_norm == :formal
    end

    test "calculates alignment score" do
      community = load_community(:discourse)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "test text")
      assert is_float(analysis.alignment)
      assert analysis.alignment >= 0.0
      assert analysis.alignment <= 1.0
    end

    test "perfect alignment when levels match" do
      community = load_community(:discourse)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "The code works as expected.")
      # Discourse is :neutral, and "The code works as expected." is :neutral
      assert analysis.alignment == 1.0
    end

    test "returns suggestions list" do
      community = load_community(:discourse)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "test text")
      assert is_list(analysis.suggestions)
      assert length(analysis.suggestions) > 0
    end

    test "suggests more casual language when text is too formal for community" do
      community = load_community(:discord)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "Dear colleagues, Hello everyone.")
      # discord is :very_informal, formal text -> suggest casual
      assert Enum.any?(analysis.suggestions, fn s -> String.contains?(s, "casual") end)
    end

    test "suggests more formal language when text is too casual for community" do
      community = load_community(:stack_overflow)
      {:ok, analysis} = LanguageAdapter.detect_formality(community, "lol btw this is cool tbh")
      # stack_overflow is :formal, informal text -> suggest formal
      assert Enum.any?(analysis.suggestions, fn s -> String.contains?(s, "formal") end)
    end
  end
end
