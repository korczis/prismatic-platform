defmodule PrismaticAcademy.AIContentGenerator.TypeStrategy do
  @moduledoc """
  Type-specific content generation strategies for each LearnTarget type.

  Produces titles, sections, examples, and learning objectives tailored
  to the 8 supported target types: glossary, case, lab, prompt,
  api_endpoint, concept, pattern, algorithm.
  """

  @type user_level :: :beginner | :intermediate | :advanced

  @doc """
  Builds a type-specific title for the learn target identified by `slug`,
  qualified by the supplied user level.
  """
  @spec generate_title(atom(), String.t(), user_level()) :: String.t()
  def generate_title(type, slug, user_level) do
    humanized = humanize_slug(slug)
    level_prefix = level_qualifier(user_level)

    case type do
      :glossary -> "#{humanized} — #{level_prefix} Guide"
      :case -> "Case Study: #{humanized}"
      :lab -> "Hands-On Lab: #{humanized}"
      :prompt -> "Prompt Engineering: #{humanized}"
      :api_endpoint -> "API Reference: #{humanized}"
      :concept -> "Understanding #{humanized}"
      :pattern -> "#{humanized} Pattern — #{level_prefix} Guide"
      :algorithm -> "Algorithm Deep Dive: #{humanized}"
      _ -> "#{humanized} — #{level_prefix} Guide"
    end
  end

  @doc """
  Generates the type-specific content sections for `slug`, then
  contextualises them with the supplied context map.
  """
  @spec generate_sections(atom(), String.t(), user_level(), map()) :: map()
  def generate_sections(type, slug, user_level, context) do
    base_sections = base_sections_for_type(type, slug, user_level)
    contextualize(base_sections, context)
  end

  @doc """
  Generates a list of worked examples (title, code, explanation) sized
  by the requested complexity level.
  """
  @spec generate_examples(atom(), String.t(), user_level()) :: [map()]
  def generate_examples(type, slug, complexity_level) do
    count = example_count(complexity_level)
    humanized = humanize_slug(slug)

    Enum.map(1..count, fn i ->
      %{
        title: "Example #{i}: #{example_title(type, humanized, i, complexity_level)}",
        code: example_code(type, slug, i, complexity_level),
        explanation: example_explanation(type, humanized, i, complexity_level)
      }
    end)
  end

  @doc """
  Returns the learning objectives associated with the given target type.
  """
  @spec learning_objectives(atom(), String.t()) :: [String.t()]
  def learning_objectives(type, slug) do
    humanized = humanize_slug(slug)

    case type do
      :glossary ->
        [
          "Define #{humanized} in precise terms",
          "Identify when #{humanized} applies in practice",
          "Distinguish #{humanized} from related concepts"
        ]

      :case ->
        [
          "Analyze the #{humanized} scenario end-to-end",
          "Evaluate conflicting signals and evidence",
          "Formulate a decision with confidence assessment",
          "Justify conclusions with traceable evidence"
        ]

      :lab ->
        [
          "Complete the #{humanized} hands-on exercise",
          "Apply theoretical knowledge to a practical problem",
          "Validate results against expected outcomes"
        ]

      :prompt ->
        [
          "Construct effective prompts for #{humanized}",
          "Iterate on prompt design using feedback",
          "Evaluate prompt output quality"
        ]

      :api_endpoint ->
        [
          "Understand the #{humanized} endpoint parameters and responses",
          "Make successful API calls with correct authentication",
          "Handle errors and edge cases gracefully"
        ]

      :concept ->
        [
          "Explain #{humanized} to a colleague",
          "Identify real-world applications of #{humanized}",
          "Connect #{humanized} to related platform concepts"
        ]

      :pattern ->
        [
          "Recognize when to apply the #{humanized} pattern",
          "Implement the pattern correctly in Elixir/OTP",
          "Identify anti-patterns and common mistakes"
        ]

      :algorithm ->
        [
          "Trace the #{humanized} algorithm step by step",
          "Analyze time and space complexity",
          "Implement a working version with tests"
        ]

      _ ->
        [
          "Understand the core concepts of #{humanized}",
          "Apply knowledge in a practical context"
        ]
    end
  end

  # -- Private Helpers --

  defp base_sections_for_type(:glossary, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      overview:
        "#{humanized} is a key concept in the Prismatic platform. " <>
          level_detail(user_level, humanized, :overview),
      definition: "**#{humanized}**: " <> definition_for(humanized, user_level),
      context:
        "In the context of due diligence and intelligence analysis, " <>
          "#{String.downcase(humanized)} plays a critical role in ensuring " <>
          "evidence-based decision-making.",
      related_concepts:
        "Related topics include evidence synthesis, signal analysis, " <>
          "and confidence tracking.",
      practical_application:
        "When working with #{String.downcase(humanized)}, " <>
          "start by identifying the relevant signals, then assess confidence levels " <>
          "before drawing conclusions."
    }
  end

  defp base_sections_for_type(:case, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      scenario:
        "You are presented with the #{humanized} scenario. " <>
          "Multiple sources provide conflicting information that must be reconciled.",
      objectives:
        "Analyze the evidence, track confidence evolution, and produce " <>
          "a defensible assessment.",
      evidence_sources: level_detail(user_level, humanized, :evidence),
      analysis_framework:
        "Apply the NABLA epistemic framework: preserve contradictions, " <>
          "require signal plurality, and maintain provenance for every claim.",
      decision_criteria:
        "Your final assessment must pass the Trinity Gate: structural " <>
          "consistency, logical consistency, and formal necessity.",
      outcome: "Document your reasoning chain with confidence scores at each step."
    }
  end

  defp base_sections_for_type(:lab, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      setup:
        "Ensure the Prismatic platform is running locally. " <>
          "This lab requires access to the API at port 4004.",
      objective: "Complete the #{humanized} exercise by following the steps below.",
      steps: level_detail(user_level, humanized, :steps),
      validation:
        "Verify your results match the expected output. " <>
          "Use the evidence tracking system to record your findings.",
      cleanup: "No cleanup required — lab state is managed by the session system."
    }
  end

  defp base_sections_for_type(:prompt, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      introduction:
        "Prompt engineering for #{humanized} requires careful " <>
          "attention to context, constraints, and output format.",
      template:
        "Start with a structured prompt template that specifies the role, " <>
          "task, context, and expected output format.",
      iterations: level_detail(user_level, humanized, :iterations),
      evaluation:
        "Evaluate prompt effectiveness by comparing output against " <>
          "ground truth or expert assessments.",
      best_practices:
        "Always version your prompts, test with diverse inputs, " <>
          "and document what works and what doesn't."
    }
  end

  defp base_sections_for_type(:api_endpoint, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      endpoint:
        "The #{humanized} endpoint is auto-discovered by the Prismatic API " <>
          "scanner and exposed at `/api/v1/#{slug}`.",
      parameters: level_detail(user_level, humanized, :parameters),
      response:
        "Returns a JSON response with the operation result. " <>
          "All responses follow the `{:ok, data} | {:error, reason}` pattern.",
      examples: "See the interactive examples below for common usage patterns.",
      error_handling:
        "Handle `4xx` client errors and `5xx` server errors gracefully. " <>
          "Implement retry logic with exponential backoff for transient failures."
    }
  end

  defp base_sections_for_type(:concept, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      what: "#{humanized} refers to " <> definition_for(humanized, user_level),
      why:
        "Understanding #{String.downcase(humanized)} is essential because " <>
          "it forms the foundation for evidence-based reasoning in the platform.",
      how: level_detail(user_level, humanized, :how),
      mental_model:
        "Think of #{String.downcase(humanized)} as a lens through which " <>
          "you evaluate and synthesize information from multiple sources.",
      connections:
        "This concept connects to signal analysis, confidence tracking, " <>
          "and the broader epistemic framework."
    }
  end

  defp base_sections_for_type(:pattern, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      intent:
        "The #{humanized} pattern solves the problem of " <>
          "organizing and processing information in a structured, repeatable way.",
      structure: level_detail(user_level, humanized, :structure),
      implementation:
        "In Elixir/OTP, this pattern leverages processes, " <>
          "supervision trees, and message passing for robust execution.",
      anti_patterns:
        "Avoid common mistakes: over-engineering, premature abstraction, " <>
          "and ignoring OTP conventions.",
      when_to_use:
        "Apply this pattern when you need structured, repeatable " <>
          "processing with fault tolerance."
    }
  end

  defp base_sections_for_type(:algorithm, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      overview:
        "The #{humanized} algorithm provides a systematic approach to " <>
          "solving a specific class of problems.",
      complexity:
        "Time complexity and space complexity analysis for " <>
          "best, average, and worst cases.",
      walkthrough: level_detail(user_level, humanized, :walkthrough),
      implementation:
        "Elixir implementation using functional programming patterns " <>
          "with immutable data structures.",
      trade_offs:
        "Consider the trade-offs between time complexity, space usage, " <>
          "and implementation complexity for your use case."
    }
  end

  defp base_sections_for_type(_type, slug, user_level) do
    humanized = humanize_slug(slug)

    %{
      overview: "#{humanized} — " <> level_detail(user_level, humanized, :overview),
      details: "Detailed information about #{String.downcase(humanized)}.",
      usage: "How to use #{String.downcase(humanized)} in practice."
    }
  end

  defp contextualize(sections, context) when map_size(context) == 0, do: sections

  defp contextualize(sections, context) do
    case Map.get(context, :focus_area) do
      nil -> sections
      focus -> Map.put(sections, :focus, "Focus area: #{focus}")
    end
  end

  defp level_detail(:beginner, humanized, :overview) do
    "This guide introduces #{String.downcase(humanized)} from the ground up, " <>
      "with clear explanations and simple examples."
  end

  defp level_detail(:intermediate, humanized, :overview) do
    "This guide covers #{String.downcase(humanized)} in depth, " <>
      "building on foundational knowledge with practical applications."
  end

  defp level_detail(:advanced, humanized, :overview) do
    "This guide explores advanced aspects of #{String.downcase(humanized)}, " <>
      "including edge cases, performance optimization, and expert techniques."
  end

  defp level_detail(:beginner, _humanized, _section) do
    "Start with the basics. Follow each step carefully and " <>
      "refer to the glossary for unfamiliar terms."
  end

  defp level_detail(:intermediate, _humanized, _section) do
    "Apply your existing knowledge to explore deeper aspects. " <>
      "Try modifying the examples to test your understanding."
  end

  defp level_detail(:advanced, _humanized, _section) do
    "Challenge yourself with complex scenarios. Consider edge cases, " <>
      "performance implications, and alternative approaches."
  end

  defp definition_for(humanized, :beginner) do
    "a foundational concept that helps you understand " <>
      "how #{String.downcase(humanized)} works in the simplest terms."
  end

  defp definition_for(humanized, :intermediate) do
    "a core platform concept involving #{String.downcase(humanized)} " <>
      "with practical applications in intelligence analysis and due diligence."
  end

  defp definition_for(humanized, :advanced) do
    "a sophisticated mechanism for #{String.downcase(humanized)} " <>
      "that integrates with the epistemic framework, Trinity Gate, and NABLA axioms."
  end

  defp example_count(:beginner), do: 2
  defp example_count(:intermediate), do: 3
  defp example_count(:advanced), do: 4

  defp example_title(:api_endpoint, humanized, n, _level) do
    case n do
      1 -> "Basic #{humanized} API call"
      2 -> "#{humanized} with parameters"
      3 -> "#{humanized} error handling"
      _ -> "Advanced #{humanized} usage"
    end
  end

  defp example_title(_type, humanized, n, _level) do
    case n do
      1 -> "Basic #{humanized}"
      2 -> "#{humanized} in context"
      3 -> "#{humanized} with variations"
      _ -> "Advanced #{humanized}"
    end
  end

  defp example_code(:api_endpoint, slug, n, _level) do
    case n do
      1 ->
        ~s|curl http://localhost:4004/api/v1/#{slug}|

      2 ->
        ~s|curl -X POST http://localhost:4004/api/v1/#{slug} \\\n  -H "Content-Type: application/json" \\\n  -d '{"key": "value"}'|

      _ ->
        ~s|{:ok, result} = PrismaticApi.call("#{slug}", %{param: "value"})|
    end
  end

  defp example_code(_type, slug, n, _level) do
    case n do
      1 ->
        ~s|# Basic usage of #{slug}\nPrismaticAcademy.LearnTarget.new(:concept, "#{slug}")|

      2 ->
        ~s|# Working with #{slug} in a pipeline\ntarget = LearnTarget.new(:concept, "#{slug}")\n{:ok, content} = AIContentGenerator.generate_content(target, :intermediate, :tutorial)|

      _ ->
        ~s|# Advanced #{slug} integration\n# Combine with evidence tracking and confidence assessment|
    end
  end

  defp example_explanation(_type, humanized, n, :beginner) do
    case n do
      1 -> "This basic example shows how to get started with #{humanized}."
      _ -> "Building on the first example, this shows #{humanized} in a broader context."
    end
  end

  defp example_explanation(_type, humanized, n, :intermediate) do
    case n do
      1 -> "This example demonstrates standard #{humanized} usage with typical parameters."
      2 -> "Here we combine #{humanized} with other platform features."
      _ -> "An integration example showing #{humanized} in a real workflow."
    end
  end

  defp example_explanation(_type, humanized, n, :advanced) do
    case n do
      1 -> "Production-grade #{humanized} usage with error handling and telemetry."
      2 -> "#{humanized} with custom configuration and performance optimization."
      3 -> "Combining #{humanized} with the epistemic framework for evidence-based workflows."
      _ -> "Expert-level #{humanized} with formal verification integration."
    end
  end

  defp humanize_slug(slug) do
    slug
    |> String.replace(~r/[-_]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp level_qualifier(:beginner), do: "Beginner"
  defp level_qualifier(:intermediate), do: "Practical"
  defp level_qualifier(:advanced), do: "Advanced"
end
