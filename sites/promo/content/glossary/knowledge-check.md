+++
title = "Knowledge Check"
weight = 50
[extra]
description = "A Knowledge Check is an interactive assessment mechanism embedded within learning content that validates learner comprehension through targeted questions, scenario analysis, or practical exercises before progression to advanced material"
category = "learning"
related_terms = ["learning-analytics", "prerequisite", "progress", "learning-path", "academy"]
tags = ["glossary", "knowledge-check", "assessment", "learning", "validation", "academy", "education", "comprehension"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "beginner"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Knowledge checks are embedded assessment gates within Prismatic Academy topics that validate comprehension before allowing progression to dependent material"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["knowledge check", "assessment", "comprehension validation", "learning gate", "quiz", "formative assessment", "embedded assessment", "learner validation"]
image = "/images/sections/glossary.png"
image_alt = "Knowledge Check - Prismatic Platform"
word_count = 900
see_also = ["academy", "capabilities", "architecture"]
+++

## Definition

A Knowledge Check is an interactive assessment mechanism integrated directly into learning content that evaluates whether a learner has understood key concepts before proceeding to more advanced material. Unlike summative assessments (final exams, certifications), knowledge checks are formative -- they occur during learning, provide immediate feedback, and serve both as validation gates and as learning reinforcement mechanisms. Research in educational psychology consistently shows that retrieval practice (actively recalling information) strengthens memory more effectively than passive re-reading.

Knowledge checks take various forms: multiple-choice questions testing factual recall, scenario-based questions testing application of concepts, code completion exercises testing practical skills, and open-ended reflection prompts testing deeper understanding. The key property is that they are embedded within the learning flow rather than appended at the end.

## Technical Deep Dive

Effective knowledge checks require careful design based on Bloom's taxonomy levels. Lower-level checks (Remember, Understand) use recognition-based questions: "Which OTP behaviour provides state management?" Higher-level checks (Apply, Analyze, Evaluate) use production-based questions: "Given this supervision tree, identify the single point of failure." The cognitive demand of the check must match the learning objective it validates.

Adaptive knowledge checks adjust difficulty based on learner performance. Item Response Theory (IRT) models can estimate learner ability from response patterns and select subsequent questions that maximize information gain. In practice, simpler approaches like mastery-based progression (requiring 80% correct on a topic before advancing) provide sufficient gating without the complexity of full IRT implementations.

The timing of knowledge checks matters: spacing them every 10-15 minutes of content (the attention span decay curve) maximizes both engagement and retention. Immediate feedback after each check -- explaining why an answer is correct or incorrect -- is essential for the learning effect. Delayed feedback reduces the formative value significantly.

## Usage in Prismatic Platform

Prismatic Academy implements knowledge checks as embedded components within each Topic module. The Academy's metaprogramming architecture (`use PrismaticAcademy.Topic` + `register_topic/1`) includes knowledge check definitions as part of topic configuration. Each topic specifies check points with questions, expected responses, and feedback text. The ProgressTracker GenServer records check results and determines whether the learner meets prerequisites for dependent topics.

The InterconnectionEngine uses knowledge check completion data to recommend next topics: if a learner passes checks on "OSINT Signal Synthesis" but struggles with "Social Media OSINT" scenario questions, the engine can recommend intermediate material targeting the specific gap. The Academy dashboard displays completion rates and average scores per knowledge check, enabling content authors to identify questions that are too easy (100% pass) or too hard (below 40% pass) and adjust accordingly.

## Code Examples

```elixir
defmodule PrismaticAcademy.KnowledgeCheck do
  @moduledoc "Defines and evaluates knowledge check questions within Academy topics."

  @type question :: %{
    id: String.t(),
    prompt: String.t(),
    type: :multiple_choice | :code_completion | :scenario,
    options: list(String.t()) | nil,
    correct_answer: term(),
    feedback: %{correct: String.t(), incorrect: String.t()},
    bloom_level: :remember | :understand | :apply | :analyze | :evaluate
  }

  @type result :: %{
    question_id: String.t(),
    learner_answer: term(),
    correct: boolean(),
    feedback: String.t(),
    timestamp: DateTime.t()
  }

  @spec evaluate(question(), term()) :: result()
  def evaluate(%{id: id, correct_answer: expected, feedback: fb} = _question, answer) do
    correct = normalize_answer(answer) == normalize_answer(expected)

    %{
      question_id: id,
      learner_answer: answer,
      correct: correct,
      feedback: if(correct, do: fb.correct, else: fb.incorrect),
      timestamp: DateTime.utc_now()
    }
  end

  @spec mastery_achieved?(list(result()), float()) :: boolean()
  def mastery_achieved?(results, threshold \\ 0.8) do
    total = length(results)
    correct = Enum.count(results, & &1.correct)
    total > 0 and correct / total >= threshold
  end

  defp normalize_answer(answer) when is_binary(answer), do: String.trim(String.downcase(answer))
  defp normalize_answer(answer), do: answer
end
```

## Best Practices

Align each knowledge check question with a specific learning objective stated at the topic start. Provide immediate, explanatory feedback for both correct and incorrect answers. Space checks every 10-15 minutes of content to maximize retention through retrieval practice. Use scenario-based questions for intermediate and advanced topics rather than pure recall. Track completion rates and scores per question to identify content that needs improvement. Require mastery (80%+ correct) before unlocking dependent topics to prevent knowledge gaps from compounding. Include at least one code-based question per technical topic to validate practical understanding alongside theoretical knowledge.

## Related Terms

- [Learning Analytics](@/glossary/learning-analytics.md) -- data analysis of learner performance on knowledge checks
- **Prerequisite** -- dependency relationship gated by knowledge check completion
- **Progress** -- learner advancement tracked through check completions
- [Learning Path](@/glossary/learning-path.md) -- structured sequence of topics with embedded checks

## See Also

- [Academy](/academy/) -- the Prismatic learning platform using knowledge checks
- [Capabilities](/capabilities/) -- platform educational capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
