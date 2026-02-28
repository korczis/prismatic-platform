defmodule PrismaticDd.ExecutiveFrame do
  @moduledoc """
  Deterministic executive frame generator for DD cases.

  Generates structured risk assessment, scenarios, red flags,
  and next steps from validated intake data.

  Same input always produces identical output - no randomness,
  no LLM calls, no external dependencies.
  """

  @type risk_rating :: %{
          label: String.t(),
          score: non_neg_integer(),
          rationale: String.t()
        }

  @type scenario :: %{
          title: String.t(),
          probability_hint: String.t(),
          bullets: [String.t()]
        }

  @type red_flag :: %{
          name: String.t(),
          severity: :low | :medium | :high | :critical,
          evidence: String.t()
        }

  @type next_step :: %{
          action: String.t(),
          owner: String.t(),
          why: String.t()
        }

  @type t :: %{
          risk_rating: risk_rating(),
          scenarios: [scenario()],
          red_flags: [red_flag()],
          next_steps: [next_step()]
        }

  @doc """
  Generates a deterministic executive frame from intake data.

  Scoring rules:
  - Base score: 50
  - No key people listed: +10
  - Jurisdiction empty or "unknown": +10
  - Urgency :urgent: +10
  - Deal size :over_50m: +5
  - Risk hypothesis under 80 chars: +10
  - Deal type :other: +5
  - Clamped to 0..100

  Label mapping:
  - 0-20: A (Low Risk)
  - 21-40: B (Moderate Risk)
  - 41-60: C (Elevated Risk)
  - 61-80: D (High Risk)
  - 81-100: F (Critical Risk)
  """
  @spec generate(map()) :: t()
  def generate(intake) do
    score = compute_score(intake)

    %{
      risk_rating: build_risk_rating(score, intake),
      scenarios: build_scenarios(intake),
      red_flags: compute_red_flags(intake),
      next_steps: build_next_steps(intake)
    }
  end

  @doc """
  Computes the raw risk score from intake data.
  """
  @spec compute_score(map()) :: non_neg_integer()
  def compute_score(intake) do
    base = 50

    adjustments = [
      if(key_people_missing?(intake), do: 10, else: 0),
      if(jurisdiction_unclear?(intake), do: 10, else: 0),
      if(urgency_high?(intake), do: 10, else: 0),
      if(large_deal?(intake), do: 5, else: 0),
      if(hypothesis_short?(intake), do: 10, else: 0),
      if(deal_type_other?(intake), do: 5, else: 0)
    ]

    (base + Enum.sum(adjustments))
    |> max(0)
    |> min(100)
  end

  @doc """
  Returns the risk label for a given score.
  """
  @spec score_label(non_neg_integer()) :: String.t()
  def score_label(score) when score <= 20, do: "A"
  def score_label(score) when score <= 40, do: "B"
  def score_label(score) when score <= 60, do: "C"
  def score_label(score) when score <= 80, do: "D"
  def score_label(_score), do: "F"

  @doc """
  Returns the risk description for a given score.
  """
  @spec score_description(non_neg_integer()) :: String.t()
  def score_description(score) when score <= 20, do: "Low Risk"
  def score_description(score) when score <= 40, do: "Moderate Risk"
  def score_description(score) when score <= 60, do: "Elevated Risk"
  def score_description(score) when score <= 80, do: "High Risk"
  def score_description(_score), do: "Critical Risk"

  # Private helpers

  defp build_risk_rating(score, intake) do
    rationale_parts =
      [
        if(key_people_missing?(intake), do: "Key personnel not identified (+10)"),
        if(jurisdiction_unclear?(intake), do: "Jurisdiction unclear or unknown (+10)"),
        if(urgency_high?(intake), do: "Urgent timeline increases execution risk (+10)"),
        if(large_deal?(intake), do: "Large deal size adds complexity (+5)"),
        if(hypothesis_short?(intake), do: "Risk hypothesis lacks detail (+10)"),
        if(deal_type_other?(intake), do: "Non-standard deal type (+5)")
      ]
      |> Enum.reject(&is_nil/1)

    rationale =
      case rationale_parts do
        [] -> "Base risk score with no additional risk factors identified."
        parts -> "Risk factors: " <> Enum.join(parts, "; ") <> "."
      end

    %{
      label: score_label(score),
      score: score,
      rationale: rationale
    }
  end

  defp build_scenarios(intake) do
    deal_type = get_field(intake, :deal_type, "deal")
    target = get_field(intake, :target_entity, "target entity")
    jurisdiction = get_field(intake, :jurisdiction, "specified jurisdiction")
    size = format_deal_size(get_field(intake, :deal_size_range, :under_1m))

    [
      %{
        title: "Base Case",
        probability_hint: "Most likely outcome",
        bullets: [
          "#{String.capitalize(to_string(deal_type))} of #{target} proceeds on standard terms.",
          "Due diligence reveals manageable risks within #{jurisdiction} regulatory framework.",
          "Deal closes within expected timeline at #{size} valuation range.",
          "Integration or partnership terms align with initial expectations."
        ]
      },
      %{
        title: "Upside Case",
        probability_hint: "Favorable conditions",
        bullets: [
          "Target entity #{target} shows stronger fundamentals than anticipated.",
          "Regulatory approval in #{jurisdiction} proceeds faster than expected.",
          "Synergies or strategic value exceed initial projections.",
          "Competitive dynamics favor the acquirer or investor."
        ]
      },
      %{
        title: "Downside Case",
        probability_hint: "Adverse conditions",
        bullets: [
          "Hidden liabilities or undisclosed risks emerge during deep-dive analysis.",
          "Regulatory complications in #{jurisdiction} delay or block completion.",
          "Key personnel or management quality falls below threshold.",
          "Market conditions deteriorate, affecting valuation or deal rationale."
        ]
      }
    ]
  end

  defp compute_red_flags(intake) do
    flags = []

    flags =
      if key_people_missing?(intake) do
        [
          %{
            name: "Unidentified Key Personnel",
            severity: :high,
            evidence:
              "No key people listed in intake. Cannot assess management quality or continuity risk."
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if jurisdiction_unclear?(intake) do
        [
          %{
            name: "Unclear Jurisdiction",
            severity: :medium,
            evidence:
              "Jurisdiction listed as '#{get_field(intake, :jurisdiction, "")}'. Regulatory and legal framework cannot be assessed."
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if urgency_high?(intake) do
        [
          %{
            name: "Compressed Timeline",
            severity: :medium,
            evidence:
              "Urgent timeline requested. Reduced time for thorough investigation increases oversight risk."
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if hypothesis_short?(intake) do
        [
          %{
            name: "Insufficient Risk Hypothesis",
            severity: :high,
            evidence:
              "Risk hypothesis is under 80 characters. Lack of specificity suggests unclear deal rationale or risk awareness."
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if large_deal?(intake) do
        [
          %{
            name: "High Complexity Deal",
            severity: :low,
            evidence:
              "Deal size 50M+ introduces multi-layer regulatory, financial, and integration complexity."
          }
          | flags
        ]
      else
        flags
      end

    Enum.reverse(flags)
  end

  defp build_next_steps(intake) do
    deal_type = get_field(intake, :deal_type, :other)

    base_steps = [
      %{
        action: "Request corporate documents package",
        owner: "DD Lead",
        why: "Foundation for financial and legal analysis."
      },
      %{
        action: "Verify entity registration and standing",
        owner: "Legal Analyst",
        why: "Confirm legal existence and good standing in jurisdiction."
      },
      %{
        action: "Schedule management interviews",
        owner: "DD Lead",
        why: "Assess leadership quality and strategic alignment."
      }
    ]

    type_specific =
      case deal_type do
        :acquisition ->
          [
            %{
              action: "Conduct financial statements deep-dive (3 years)",
              owner: "Financial Analyst",
              why: "Acquisition requires thorough financial health assessment."
            },
            %{
              action: "Map all material contracts and obligations",
              owner: "Legal Analyst",
              why: "Identify change-of-control clauses and material commitments."
            }
          ]

        :investment ->
          [
            %{
              action: "Analyze cap table and existing investor terms",
              owner: "Financial Analyst",
              why: "Investment terms depend on existing equity structure."
            },
            %{
              action: "Review use-of-proceeds plan and runway analysis",
              owner: "Financial Analyst",
              why: "Validate investment thesis against operational plan."
            }
          ]

        :partnership ->
          [
            %{
              action: "Define partnership scope and exclusivity terms",
              owner: "Business Development",
              why: "Partnership value depends on clear scope boundaries."
            },
            %{
              action: "Assess partner capability and track record",
              owner: "DD Lead",
              why: "Partnership risk correlates with partner execution ability."
            }
          ]

        _ ->
          [
            %{
              action: "Clarify deal structure and expected outcomes",
              owner: "DD Lead",
              why: "Non-standard deal type requires explicit scope definition."
            }
          ]
      end

    base_steps ++ type_specific
  end

  # Heuristic checks

  defp key_people_missing?(intake) do
    people = get_field(intake, :key_people, "")
    is_nil(people) or String.trim(to_string(people)) == ""
  end

  defp jurisdiction_unclear?(intake) do
    j = get_field(intake, :jurisdiction, "")
    j_str = String.downcase(String.trim(to_string(j)))
    j_str == "" or j_str == "unknown" or j_str == "n/a" or j_str == "tbd"
  end

  defp urgency_high?(intake) do
    get_field(intake, :urgency, :standard) == :urgent
  end

  defp large_deal?(intake) do
    get_field(intake, :deal_size_range, :under_1m) == :over_50m
  end

  defp hypothesis_short?(intake) do
    h = get_field(intake, :risk_hypothesis, "")
    String.length(to_string(h)) < 80
  end

  defp deal_type_other?(intake) do
    get_field(intake, :deal_type, :other) == :other
  end

  defp get_field(intake, field, default) when is_map(intake) do
    Map.get(intake, field) || Map.get(intake, to_string(field)) || default
  end

  defp format_deal_size(:under_1m), do: "under 1M"
  defp format_deal_size(:range_1m_10m), do: "1M-10M"
  defp format_deal_size(:range_10m_50m), do: "10M-50M"
  defp format_deal_size(:over_50m), do: "50M+"
  defp format_deal_size(other), do: to_string(other)
end
