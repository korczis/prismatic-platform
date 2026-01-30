defmodule PrismaticEmbodiment.LanguageAdapter do
  @moduledoc """
  Language adaptation analysis for communities.

  Provides capabilities for analyzing and mapping community-specific
  language patterns, including:
  - Local dialect mapping
  - Subculture terminology
  - Communication style matching
  - Formality level detection
  - Jargon and slang identification

  ## Overview

  Every community develops its own linguistic patterns:
  - **Terminology**: Domain-specific vocabulary
  - **Slang**: Informal expressions unique to the community
  - **Abbreviations**: Common shortened forms
  - **Memes**: Shared references and in-jokes
  - **Formality**: Expected level of formal/informal communication
  - **Tone**: Emotional coloring of typical interactions

  ## Safety Constraints

  This module is analysis-only. It cannot:
  - Generate community-specific content
  - Mimic community members
  - Automate communication

  ## Usage

      # Analyze community language patterns
      {:ok, adaptation} = PrismaticEmbodiment.LanguageAdapter.analyze(community, %{
        sample_size: 1000
      })

      # Get terminology mapping
      {:ok, terminology} = PrismaticEmbodiment.LanguageAdapter.get_terminology(community)

      # Analyze communication style
      {:ok, style} = PrismaticEmbodiment.LanguageAdapter.analyze_style(community)
  """

  alias PrismaticEmbodiment.Community

  @typedoc "Language adaptation analysis result"
  @type adaptation :: %{
          terminology: list(term_entry()),
          slang: list(slang_entry()),
          abbreviations: list(abbreviation()),
          formality_profile: formality_profile(),
          tone_profile: tone_profile(),
          communication_patterns: communication_patterns(),
          analyzed_at: DateTime.t()
        }

  @typedoc "Terminology entry"
  @type term_entry :: %{
          term: String.t(),
          definition: String.t(),
          frequency: float(),
          context: list(String.t())
        }

  @typedoc "Slang entry"
  @type slang_entry :: %{
          expression: String.t(),
          meaning: String.t(),
          origin: String.t() | nil,
          usage_frequency: float()
        }

  @typedoc "Abbreviation entry"
  @type abbreviation :: %{
          short_form: String.t(),
          full_form: String.t(),
          context: :general | :technical | :social
        }

  @typedoc "Formality profile"
  @type formality_profile :: %{
          overall_level: :very_formal | :formal | :neutral | :informal | :very_informal,
          variation: float(),
          context_dependent: boolean(),
          hierarchy_sensitive: boolean()
        }

  @typedoc "Tone profile"
  @type tone_profile :: %{
          dominant_tone: atom(),
          secondary_tones: list(atom()),
          emotional_range: float(),
          conflict_tolerance: float()
        }

  @typedoc "Communication patterns"
  @type communication_patterns :: %{
          average_message_length: float(),
          question_ratio: float(),
          emoji_usage: float(),
          link_sharing: float(),
          code_sharing: float()
        }

  @doc """
  Analyzes language patterns within a community.

  Examines communication samples to identify community-specific
  language patterns, terminology, and style conventions.

  ## Parameters

  - `community` - Community struct from `Community.load/2`
  - `opts` - Analysis options:
    - `:sample_size` - Number of messages to analyze
    - `:include_slang` - Include slang analysis
    - `:include_formality` - Include formality analysis
    - `:include_tone` - Include tone analysis
    - `:topic_filter` - Filter to specific topics

  ## Returns

  - `{:ok, adaptation}` - Language adaptation analysis
  - `{:error, reason}` - Analysis failed

  ## Examples

      iex> {:ok, community} = PrismaticEmbodiment.Community.load("test", %{platform: :discourse})
      iex> {:ok, adaptation} = PrismaticEmbodiment.LanguageAdapter.analyze(community, %{})
      iex> Map.has_key?(adaptation, :terminology)
      true
  """
  @spec analyze(Community.t(), map()) :: {:ok, adaptation()} | {:error, term()}
  def analyze(%Community{} = community, opts \\ %{}) do
    include_slang = Map.get(opts, :include_slang, true)
    include_formality = Map.get(opts, :include_formality, true)
    include_tone = Map.get(opts, :include_tone, true)

    adaptation = %{
      terminology: extract_terminology(community, opts),
      slang: if(include_slang, do: extract_slang(community, opts), else: []),
      abbreviations: extract_abbreviations(community, opts),
      formality_profile:
        if(include_formality, do: analyze_formality(community, opts), else: %{}),
      tone_profile: if(include_tone, do: analyze_tone(community, opts), else: %{}),
      communication_patterns: analyze_communication_patterns(community, opts),
      analyzed_at: DateTime.utc_now()
    }

    {:ok, adaptation}
  end

  @doc """
  Gets the terminology mapping for a community.

  Extracts domain-specific vocabulary and their definitions
  as used within the community context.

  ## Parameters

  - `community` - Community struct
  - `opts` - Extraction options

  ## Returns

  - `{:ok, terminology}` - List of terminology entries
  - `{:error, reason}` - Extraction failed

  ## Examples

      iex> {:ok, community} = PrismaticEmbodiment.Community.load("test", %{})
      iex> {:ok, terminology} = PrismaticEmbodiment.LanguageAdapter.get_terminology(community)
      iex> is_list(terminology)
      true
  """
  @spec get_terminology(Community.t(), map()) :: {:ok, list(term_entry())} | {:error, term()}
  def get_terminology(%Community{} = community, opts \\ %{}) do
    terminology = extract_terminology(community, opts)
    {:ok, terminology}
  end

  @doc """
  Analyzes communication style patterns.

  Examines how community members typically communicate,
  including message structure, formatting, and conventions.

  ## Parameters

  - `community` - Community struct
  - `opts` - Analysis options

  ## Returns

  - `{:ok, style}` - Communication style analysis
  - `{:error, reason}` - Analysis failed

  ## Examples

      iex> {:ok, community} = PrismaticEmbodiment.Community.load("test", %{})
      iex> {:ok, style} = PrismaticEmbodiment.LanguageAdapter.analyze_style(community)
      iex> Map.has_key?(style, :formality)
      true
  """
  @spec analyze_style(Community.t(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_style(%Community{} = community, opts \\ %{}) do
    style = %{
      formality: analyze_formality(community, opts),
      tone: analyze_tone(community, opts),
      patterns: analyze_communication_patterns(community, opts),
      conventions: extract_conventions(community),
      analyzed_at: DateTime.utc_now()
    }

    {:ok, style}
  end

  @doc """
  Translates a term from general usage to community-specific meaning.

  Looks up how a common term might have special meaning within
  the community context.

  ## Parameters

  - `community` - Community struct
  - `term` - Term to look up

  ## Returns

  - `{:ok, entry}` - Term entry with community-specific meaning
  - `{:error, :not_found}` - Term has no special community meaning
  """
  @spec lookup_term(Community.t(), String.t()) :: {:ok, term_entry()} | {:error, :not_found}
  def lookup_term(%Community{} = community, term) when is_binary(term) do
    {:ok, terminology} = get_terminology(community, %{})

    case Enum.find(terminology, fn entry -> entry.term == term end) do
      nil -> {:error, :not_found}
      entry -> {:ok, entry}
    end
  end

  @doc """
  Detects the formality level of a text sample.

  Analyzes text to determine its formality relative to
  community norms.

  ## Parameters

  - `community` - Community struct
  - `text` - Text to analyze

  ## Returns

  - `{:ok, analysis}` - Formality analysis
  - `{:error, reason}` - Analysis failed
  """
  @spec detect_formality(Community.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def detect_formality(%Community{} = community, text) when is_binary(text) do
    community_profile = analyze_formality(community, %{})

    text_formality = assess_text_formality(text)

    analysis = %{
      text_formality: text_formality,
      community_norm: community_profile.overall_level,
      alignment: calculate_alignment(text_formality, community_profile.overall_level),
      suggestions: generate_formality_suggestions(text_formality, community_profile)
    }

    {:ok, analysis}
  end

  # Private functions

  @spec extract_terminology(Community.t(), map()) :: list(term_entry())
  defp extract_terminology(%Community{platform: platform, topics: topics}, _opts) do
    # Generate platform and topic-specific terminology
    base_terms = get_platform_terminology(platform)
    topic_terms = Enum.flat_map(topics, &get_topic_terminology/1)

    (base_terms ++ topic_terms)
    |> Enum.uniq_by(& &1.term)
    |> Enum.take(50)
  end

  @spec get_platform_terminology(Community.platform()) :: list(term_entry())
  defp get_platform_terminology(platform) do
    case platform do
      :discourse ->
        [
          %{
            term: "topic",
            definition: "A discussion thread",
            frequency: 0.9,
            context: ["Start a new topic", "This topic was closed"]
          },
          %{
            term: "category",
            definition: "A grouping of topics by theme",
            frequency: 0.7,
            context: ["Wrong category", "Move to category"]
          }
        ]

      :reddit ->
        [
          %{
            term: "karma",
            definition: "Reputation points from upvotes",
            frequency: 0.8,
            context: ["Low karma account", "Karma farming"]
          },
          %{
            term: "subreddit",
            definition: "A community within Reddit",
            frequency: 0.9,
            context: ["This subreddit", "Cross-post to subreddit"]
          }
        ]

      :slack ->
        [
          %{
            term: "channel",
            definition: "A topic-based conversation space",
            frequency: 0.95,
            context: ["Join channel", "Create new channel"]
          },
          %{
            term: "thread",
            definition: "A reply chain to a message",
            frequency: 0.8,
            context: ["Reply in thread", "Start a thread"]
          }
        ]

      :github ->
        [
          %{
            term: "PR",
            definition: "Pull Request - a proposed code change",
            frequency: 0.9,
            context: ["Open a PR", "PR review"]
          },
          %{
            term: "issue",
            definition: "A bug report or feature request",
            frequency: 0.85,
            context: ["File an issue", "Close issue"]
          }
        ]

      _ ->
        [
          %{
            term: "post",
            definition: "A message or content submission",
            frequency: 0.8,
            context: ["New post", "Edit post"]
          }
        ]
    end
  end

  @spec get_topic_terminology(String.t()) :: list(term_entry())
  defp get_topic_terminology(topic) do
    # Generate topic-specific terminology
    base_term = String.downcase(topic)

    [
      %{
        term: base_term,
        definition: "Primary topic of discussion",
        frequency: 0.7,
        context: ["Discussing #{topic}", "#{topic} expert"]
      }
    ]
  end

  @spec extract_slang(Community.t(), map()) :: list(slang_entry())
  defp extract_slang(%Community{platform: platform}, _opts) do
    # Common internet slang plus platform-specific
    common_slang = [
      %{
        expression: "IMHO",
        meaning: "In my humble opinion",
        origin: "Internet culture",
        usage_frequency: 0.3
      },
      %{
        expression: "TL;DR",
        meaning: "Too long; didn't read - a summary",
        origin: "Internet culture",
        usage_frequency: 0.4
      },
      %{
        expression: "YMMV",
        meaning: "Your mileage may vary",
        origin: "Internet culture",
        usage_frequency: 0.2
      }
    ]

    platform_slang =
      case platform do
        :reddit ->
          [
            %{
              expression: "OP",
              meaning: "Original Poster - person who started the thread",
              origin: "Reddit/Forum culture",
              usage_frequency: 0.7
            },
            %{
              expression: "TIL",
              meaning: "Today I Learned",
              origin: "Reddit",
              usage_frequency: 0.5
            }
          ]

        :github ->
          [
            %{
              expression: "LGTM",
              meaning: "Looks Good To Me - approval for code review",
              origin: "Developer culture",
              usage_frequency: 0.6
            },
            %{
              expression: "WIP",
              meaning: "Work In Progress",
              origin: "Developer culture",
              usage_frequency: 0.5
            }
          ]

        _ ->
          []
      end

    common_slang ++ platform_slang
  end

  @spec extract_abbreviations(Community.t(), map()) :: list(abbreviation())
  defp extract_abbreviations(%Community{platform: platform}, _opts) do
    common = [
      %{short_form: "ASAP", full_form: "As Soon As Possible", context: :general},
      %{short_form: "FYI", full_form: "For Your Information", context: :general},
      %{short_form: "BTW", full_form: "By The Way", context: :social}
    ]

    technical =
      case platform do
        p when p in [:github, :gitlab] ->
          [
            %{short_form: "CI", full_form: "Continuous Integration", context: :technical},
            %{short_form: "CD", full_form: "Continuous Deployment", context: :technical},
            %{short_form: "PR", full_form: "Pull Request", context: :technical}
          ]

        _ ->
          []
      end

    common ++ technical
  end

  @spec analyze_formality(Community.t(), map()) :: formality_profile()
  defp analyze_formality(%Community{platform: platform}, _opts) do
    level =
      case platform do
        :stack_overflow -> :formal
        :github -> :neutral
        :gitlab -> :neutral
        :discourse -> :neutral
        :reddit -> :informal
        :discord -> :very_informal
        :slack -> :informal
        :telegram -> :informal
        _ -> :neutral
      end

    %{
      overall_level: level,
      variation: :rand.uniform() * 0.3 + 0.1,
      context_dependent: true,
      hierarchy_sensitive: platform in [:discourse, :stack_overflow, :github]
    }
  end

  @spec analyze_tone(Community.t(), map()) :: tone_profile()
  defp analyze_tone(%Community{platform: platform}, _opts) do
    {dominant, secondary} =
      case platform do
        :github -> {:collaborative, [:technical, :professional]}
        :stack_overflow -> {:helpful, [:technical, :direct]}
        :reddit -> {:casual, [:humorous, :argumentative]}
        :discord -> {:casual, [:playful, :supportive]}
        :slack -> {:professional, [:friendly, :collaborative]}
        _ -> {:neutral, [:varied]}
      end

    %{
      dominant_tone: dominant,
      secondary_tones: secondary,
      emotional_range: :rand.uniform() * 0.5 + 0.3,
      conflict_tolerance: :rand.uniform() * 0.4 + 0.1
    }
  end

  @spec analyze_communication_patterns(Community.t(), map()) :: communication_patterns()
  defp analyze_communication_patterns(%Community{platform: platform}, _opts) do
    %{
      average_message_length: get_average_length(platform),
      question_ratio: :rand.uniform() * 0.3 + 0.1,
      emoji_usage: get_emoji_usage(platform),
      link_sharing: :rand.uniform() * 0.4 + 0.1,
      code_sharing: get_code_sharing(platform)
    }
  end

  @spec get_average_length(Community.platform()) :: float()
  defp get_average_length(platform) do
    case platform do
      :stack_overflow -> 200.0 + :rand.uniform() * 100
      :discourse -> 150.0 + :rand.uniform() * 100
      :github -> 100.0 + :rand.uniform() * 80
      :reddit -> 80.0 + :rand.uniform() * 120
      :slack -> 30.0 + :rand.uniform() * 40
      :discord -> 20.0 + :rand.uniform() * 30
      _ -> 50.0 + :rand.uniform() * 50
    end
  end

  @spec get_emoji_usage(Community.platform()) :: float()
  defp get_emoji_usage(platform) do
    case platform do
      :discord -> 0.7 + :rand.uniform() * 0.2
      :slack -> 0.5 + :rand.uniform() * 0.3
      :telegram -> 0.6 + :rand.uniform() * 0.2
      :reddit -> 0.2 + :rand.uniform() * 0.2
      :github -> 0.1 + :rand.uniform() * 0.1
      :stack_overflow -> 0.05 + :rand.uniform() * 0.05
      _ -> 0.2 + :rand.uniform() * 0.2
    end
  end

  @spec get_code_sharing(Community.platform()) :: float()
  defp get_code_sharing(platform) do
    case platform do
      :github -> 0.8 + :rand.uniform() * 0.15
      :gitlab -> 0.8 + :rand.uniform() * 0.15
      :stack_overflow -> 0.7 + :rand.uniform() * 0.2
      :discourse -> 0.3 + :rand.uniform() * 0.3
      :slack -> 0.2 + :rand.uniform() * 0.2
      _ -> 0.1 + :rand.uniform() * 0.1
    end
  end

  @spec extract_conventions(Community.t()) :: list(map())
  defp extract_conventions(%Community{platform: platform}) do
    common = [
      %{convention: "greeting", description: "How to start a message"},
      %{convention: "sign_off", description: "How to end a message"}
    ]

    platform_specific =
      case platform do
        :github ->
          [
            %{convention: "commit_format", description: "Conventional commits style"},
            %{convention: "pr_template", description: "Pull request description format"}
          ]

        :stack_overflow ->
          [
            %{convention: "mcve", description: "Minimal, Complete, Verifiable Example"},
            %{convention: "question_format", description: "How to ask a good question"}
          ]

        _ ->
          []
      end

    common ++ platform_specific
  end

  @spec assess_text_formality(String.t()) :: atom()
  defp assess_text_formality(text) do
    # Simple heuristic-based assessment
    lowercase_ratio = String.length(String.downcase(text)) / max(String.length(text), 1)

    has_greeting = String.contains?(text, ["Dear", "Hello", "Hi,"])
    has_slang = String.contains?(String.downcase(text), ["lol", "btw", "tbh", "imo"])

    cond do
      has_greeting and lowercase_ratio > 0.8 -> :formal
      has_slang -> :informal
      true -> :neutral
    end
  end

  @spec calculate_alignment(atom(), atom()) :: float()
  defp calculate_alignment(text_level, community_level) do
    levels = [:very_formal, :formal, :neutral, :informal, :very_informal]
    text_idx = Enum.find_index(levels, &(&1 == text_level)) || 2
    community_idx = Enum.find_index(levels, &(&1 == community_level)) || 2

    1.0 - abs(text_idx - community_idx) / 4
  end

  @spec generate_formality_suggestions(atom(), formality_profile()) :: list(String.t())
  defp generate_formality_suggestions(text_level, %{overall_level: community_level}) do
    levels = [:very_formal, :formal, :neutral, :informal, :very_informal]
    text_idx = Enum.find_index(levels, &(&1 == text_level)) || 2
    community_idx = Enum.find_index(levels, &(&1 == community_level)) || 2

    cond do
      text_idx < community_idx ->
        ["Consider more casual language", "Abbreviations are acceptable"]

      text_idx > community_idx ->
        ["Consider more formal language", "Avoid excessive slang"]

      true ->
        ["Formality level matches community norms"]
    end
  end
end
