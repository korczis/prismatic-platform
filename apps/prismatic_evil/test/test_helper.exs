# Prismatic Evil Test Configuration
# Full integration testing - no mocks

ExUnit.start(
  capture_log: true,
  exclude: [:skip, :pending],
  timeout: 60_000
)

# Configure test modules
ExUnit.configure(
  formatters: [ExUnit.CLIFormatter],
  max_cases: System.schedulers_online() * 2
)

defmodule PrismaticEvil.TestHelpers do
  @moduledoc """
  Test helpers for Prismatic Evil integration tests.

  No mocks - all tests use real integrations with:
  - PrismaticBifurcation
  - PrismaticLogic
  - PrismaticEpistemic
  - PrismaticDeduction
  - PrismaticManipulation
  """

  import ExUnit.Assertions

  @doc """
  Creates sample text with known manipulation patterns.
  """
  def sample_manipulation_text(type \\ :mixed) do
    case type do
      :confirmation_bias ->
        """
        As you already know, this confirms what we've always believed about the situation.
        Everyone who has looked at this agrees with what you've been saying all along.
        """

      :authority_exploitation ->
        """
        Experts agree this is the only solution. Studies show that research proves
        the science is clear on this matter. According to sources,
        it is well known there is no other option.
        """

      :scarcity_fabrication ->
        """
        Act now - only 3 left! This limited time offer expires in 24 hours.
        Exclusive access for members only. Don't miss out on this unprecedented
        opportunity that everyone is taking advantage of.
        """

      :gaslighting ->
        """
        That never happened. You're imagining things again. You're too sensitive.
        Everyone thinks you're overreacting. You're remembering it wrong, as usual.
        """

      :mixed ->
        """
        As you already know, experts say this limited time offer is unprecedented.
        Scientists agree that everyone is taking advantage of this exclusive opportunity.
        According to sources, millions have already joined. Don't be left behind.
        This confirms what research proves - act now before it's too late.
        """

      :clean ->
        """
        The quarterly report shows a 12% increase in revenue compared to last year.
        The marketing team completed their analysis on Thursday. We have scheduled
        a follow-up meeting for next week to discuss the findings in detail.
        """
    end
  end

  @doc """
  Creates sample message stream for temporal analysis.
  """
  def sample_message_stream(pattern \\ :normal) do
    base_time = DateTime.utc_now()

    case pattern do
      :normal ->
        Enum.map(0..9, fn i ->
          %{
            timestamp: DateTime.add(base_time, i * 300, :second),
            content: "Regular message #{i + 1} with normal content.",
            sender: "user_#{rem(i, 3)}"
          }
        end)

      :burst ->
        Enum.map(0..9, fn i ->
          %{
            timestamp: DateTime.add(base_time, i * 2, :second),
            content: "Rapid message #{i + 1}! Urgent! Important!",
            sender: "user_0"
          }
        end)

      :escalation ->
        # Escalation pattern with increasing intensity - more messages for better trend detection
        escalation_content = [
          "This is a normal message.",
          "This is somewhat urgent!",
          "This is URGENT and CRITICAL!",
          "THIS IS OUTRAGEOUS AND SHOCKING!",
          "CRITICAL URGENT DANGEROUS SHOCKING!!!",
          "OUTRAGEOUS SHOCKING TERRIBLE DEVASTATING!!!",
          "CRITICAL URGENT DANGEROUS THREATENING TERRIBLE!!!",
          "THE SHOCKING OUTRAGEOUS TERRIBLE INCREDIBLE NEWS!!!",
          "ABSOLUTELY UNPRECEDENTED CATASTROPHIC CRITICAL URGENT!!!",
          "TOTAL SHOCKING OUTRAGEOUS TERRIBLE AMAZING CRISIS!!!",
          "CRITICAL SHOCKING TERRIBLE URGENT DANGEROUS THREAT!!!",
          "ABSOLUTELY DEVASTATING OUTRAGEOUS CRITICAL SHOCKING!!!"
        ]

        Enum.with_index(escalation_content)
        |> Enum.map(fn {content, i} ->
          %{
            timestamp: DateTime.add(base_time, i * 60, :second),
            content: content,
            sender: "user_0"
          }
        end)

      :coordinated ->
        Enum.flat_map(0..2, fn sender_id ->
          Enum.map(0..3, fn msg_id ->
            %{
              timestamp: DateTime.add(base_time, sender_id * 5 + msg_id * 60, :second),
              content: "Coordinated message from sender #{sender_id}",
              sender: "user_#{sender_id}"
            }
          end)
        end)
    end
  end

  @doc """
  Creates target profile for vulnerability analysis.
  """
  def sample_target_profile(vulnerability_level \\ :medium) do
    case vulnerability_level do
      :low ->
        %{
          vulnerabilities: [],
          critical_thinking_training: true,
          media_literacy: 0.9,
          emotional_stability: 0.85
        }

      :medium ->
        %{
          vulnerabilities: [:confirmation_bias],
          critical_thinking_training: false,
          media_literacy: 0.5,
          emotional_stability: 0.6
        }

      :high ->
        %{
          vulnerabilities: [:confirmation_bias, :authority_bias, :social_anxiety],
          critical_thinking_training: false,
          media_literacy: 0.2,
          emotional_stability: 0.3
        }
    end
  end

  @doc """
  Creates sample knowledge base structure for epistemic analysis.
  """
  def sample_knowledge_base(health \\ :healthy) do
    case health do
      :healthy ->
        %{
          claims: [
            %{id: :c1, content: "Claim 1", sources: [:s1, :s2, :s3]},
            %{id: :c2, content: "Claim 2", sources: [:s2, :s4]},
            %{id: :c3, content: "Claim 3", sources: [:s1, :s5]}
          ],
          sources: [
            %{id: :s1, type: :primary, credibility: 0.9},
            %{id: :s2, type: :primary, credibility: 0.85},
            %{id: :s3, type: :secondary, credibility: 0.7},
            %{id: :s4, type: :primary, credibility: 0.8},
            %{id: :s5, type: :secondary, credibility: 0.75}
          ]
        }

      :corrupted ->
        %{
          claims: [
            %{id: :c1, content: "Claim 1", sources: [:s1]},
            %{id: :c2, content: "Claim 2", sources: [:s1]},
            %{id: :c3, content: "Claim 3", sources: [:s1]}
          ],
          sources: [
            %{id: :s1, type: :unknown, credibility: 0.3}
          ]
        }

      :circular ->
        %{
          claims: [
            %{id: :c1, content: "Claim 1", sources: [:s1], supports: [:c2]},
            %{id: :c2, content: "Claim 2", sources: [:s1], supports: [:c3]},
            %{id: :c3, content: "Claim 3", sources: [:s1], supports: [:c1]}
          ],
          sources: [
            %{id: :s1, type: :derived, credibility: 0.5}
          ]
        }
    end
  end

  @doc """
  Asserts that a detection result has the expected structure.
  """
  def assert_valid_detection(detection) do
    assert is_map(detection)
    assert Map.has_key?(detection, :pattern_id)
    assert Map.has_key?(detection, :confidence)
    assert is_float(detection.confidence)
    assert detection.confidence >= 0.0 and detection.confidence <= 1.0
    assert Map.has_key?(detection, :severity)
    assert detection.severity in [:low, :medium, :high, :critical]
  end

  @doc """
  Asserts that an analysis result has the expected structure.
  """
  def assert_valid_analysis(analysis) do
    assert is_map(analysis)
    assert Map.has_key?(analysis, :patterns) or Map.has_key?(analysis, :detections)
    assert Map.has_key?(analysis, :confidence) or Map.has_key?(analysis, :severity)
  end
end
