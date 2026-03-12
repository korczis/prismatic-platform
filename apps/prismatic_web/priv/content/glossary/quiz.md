+++
title = "Quiz"
weight = 50

[extra]
description = "An interactive assessment component within the Prismatic Academy that evaluates learner understanding through structured questions, adaptive difficulty, and immediate feedback."
category = "education"
related_terms = ["topic-registry", "skill-matrix", "test-suite", "academy", "session"]
tags = ["quiz", "assessment", "academy", "learning", "education", "interactive", "elixir"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "beginner"
quality_score = 82
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Quizzes in Prismatic Academy provide structured knowledge assessment with adaptive difficulty and real-time progress tracking through OTP-backed session management."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Quiz", "assessment", "Academy", "learning", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Quiz - Prismatic Platform"
word_count = 850
see_also = ["academy", "capabilities"]
+++

## Definition

A **quiz** is an interactive assessment mechanism that evaluates a learner's understanding of specific concepts through structured questions. In the Prismatic Academy context, quizzes are embedded within topic modules and serve as knowledge checkpoints that validate comprehension before allowing progression to more advanced material. Each quiz consists of questions with defined correct answers, explanations, difficulty levels, and scoring criteria.

Unlike static multiple-choice tests, Prismatic Academy quizzes are dynamic -- they adapt difficulty based on learner performance, provide immediate feedback with detailed explanations, and contribute to the learner's skill matrix profile. Quiz results are tracked through the ProgressTracker GenServer and persist across sessions.

## Technical Deep Dive

Quiz implementation in the Prismatic Platform leverages the self-registering topic system. Each topic module defines its quiz questions as structured data within the topic configuration. The `PrismaticAcademy.Topic` behaviour includes quiz specifications as part of the `register_topic/1` macro call, ensuring quizzes are automatically available when a topic is registered in the TopicRegistry.

Questions support multiple formats: single-choice, multiple-choice, free-text with pattern matching, and code evaluation (where the learner writes Elixir code that is evaluated in a sandboxed environment). The quiz engine tracks time spent per question, number of attempts, and generates analytics for the InterconnectionEngine to identify knowledge gaps.

The scoring algorithm uses weighted evaluation -- harder questions contribute more to the final score, and partial credit is awarded for multiple-choice questions where some correct options are selected. The adaptive difficulty system adjusts question selection based on accumulated performance data.

## Usage in Prismatic Platform

The Academy subsystem uses quizzes at three integration points. First, as inline assessments within topic content (knowledge checks every 3-5 concepts). Second, as end-of-topic comprehensive assessments that gate progression. Third, as cross-topic synthesis quizzes that validate understanding across multiple related topics.

Quiz results feed into the skill matrix, which maps learner competencies across OSINT, security, data analysis, and platform engineering domains. The LiveView dashboard at `/academy` displays quiz statistics, completion rates, and personalized recommendations.

## Code Examples

```elixir
defmodule PrismaticAcademy.Quiz do
  @moduledoc """
  Quiz engine for Academy topic assessments.
  Manages question selection, scoring, and adaptive difficulty.
  """

  @type question :: %{
    id: String.t(),
    text: String.t(),
    type: :single_choice | :multiple_choice | :free_text | :code_eval,
    options: list(String.t()) | nil,
    correct: list(integer()) | String.t() | (String.t() -> boolean()),
    difficulty: :beginner | :intermediate | :advanced | :expert,
    explanation: String.t(),
    weight: pos_integer()
  }

  @type result :: %{
    score: float(),
    total: pos_integer(),
    percentage: float(),
    passed: boolean(),
    time_seconds: non_neg_integer(),
    answers: list(map())
  }

  @passing_threshold 0.70

  @spec evaluate(list(question()), list(term())) :: result()
  def evaluate(questions, answers) do
    scored =
      Enum.zip(questions, answers)
      |> Enum.map(fn {question, answer} ->
        correct = check_answer(question, answer)
        points = if correct, do: question.weight, else: 0
        %{question_id: question.id, correct: correct, points: points}
      end)

    total = Enum.sum(Enum.map(questions, & &1.weight))
    score = Enum.sum(Enum.map(scored, & &1.points))
    percentage = if total > 0, do: score / total, else: 0.0

    %{
      score: score,
      total: total,
      percentage: percentage,
      passed: percentage >= @passing_threshold,
      time_seconds: 0,
      answers: scored
    }
  end

  defp check_answer(%{type: :single_choice, correct: [idx]}, answer), do: answer == idx
  defp check_answer(%{type: :multiple_choice, correct: idxs}, answer), do: MapSet.equal?(MapSet.new(idxs), MapSet.new(List.wrap(answer)))
  defp check_answer(%{type: :free_text, correct: pattern}, answer) when is_function(pattern), do: pattern.(answer)
  defp check_answer(%{type: :free_text, correct: expected}, answer), do: String.downcase(String.trim(answer)) == String.downcase(expected)
  defp check_answer(_, _), do: false
end
```

## Best Practices

1. **Keep questions focused** -- each question should test one specific concept, not compound knowledge.
2. **Provide detailed explanations** -- every answer (correct or incorrect) should include an explanation that reinforces learning.
3. **Use difficulty progression** -- start with recall-level questions and progress to application and analysis levels.
4. **Track attempt patterns** -- repeated failures on specific questions indicate content gaps, not learner deficiency.
5. **Sandbox code evaluation** -- never execute learner-submitted code outside a restricted sandbox environment.

## Related Terms

- **Topic Registry** -- where quiz-containing topics are registered
- **Skill Matrix** -- competency mapping fed by quiz results
- **Test Suite** -- automated testing analogous to learner assessment
- **Session** -- the context in which quiz attempts are tracked

## See Also

- [Prismatic Academy](/academy/) -- the learning platform containing quizzes
- [Capabilities](/capabilities/) -- skills developed through quiz-validated learning

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
