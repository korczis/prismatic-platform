defmodule PrismaticDd.Decision.BehavioralModelTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.BehavioralModel

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  defp build_actor(overrides \\ %{}) do
    Map.merge(%{id: "actor_1", name: "Test Corp", type: "organization"}, overrides)
  end

  defp build_input(text, opts \\ []) do
    source = Keyword.get(opts, :source, "registry")

    %{
      source_metadata: %{origin: source},
      text: text,
      evidence: Keyword.get(opts, :evidence, [])
    }
  end

  # ---------------------------------------------------------------------------
  # profile/2
  # ---------------------------------------------------------------------------

  describe "profile/2" do
    test "returns valid profile for actor with evidence" do
      actor = build_actor()

      inputs = [
        build_input("The company seeks profit and revenue growth through acquisition")
      ]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)

      assert profile.actor_id == "actor_1"
      assert profile.actor_name == "Test Corp"
      assert profile.dominant_driver in [:status, :control, :security, :gain, :ideology, :legacy]
      assert profile.fear_vector in [:social_loss, :financial_loss, :exposure, :legal, :reputation]
      assert is_float(profile.compliance_probability)
      assert is_float(profile.volatility)
      assert is_map(profile.driver_distribution)
      assert is_map(profile.fear_distribution)
      assert is_map(profile.trait_scores)
      assert is_list(profile.evidence_indicators)
      assert is_float(profile.confidence)
    end

    test "returns error for actor without id" do
      assert {:error, :invalid_actor} = BehavioralModel.profile(%{}, [])
    end

    test "returns error for non-map actor" do
      assert {:error, :invalid_actor} = BehavioralModel.profile("not_a_map", [])
    end

    test "profiles actor with no matching inputs (empty evidence)" do
      actor = build_actor()
      assert {:ok, profile} = BehavioralModel.profile(actor, [])

      # With no evidence, should still produce a valid profile with uniform distribution
      assert profile.compliance_probability >= 0.0 and profile.compliance_probability <= 1.0
      assert profile.volatility >= 0.0 and profile.volatility <= 1.0
      assert profile.confidence == 0.0
    end

    test "gain-related text yields :gain as dominant driver" do
      actor = build_actor()

      inputs = [
        build_input("The company aggressively pursues profit, revenue, and growth through return on acquisition")
      ]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)
      assert profile.dominant_driver == :gain
    end

    test "control-related text yields :control as dominant driver" do
      actor = build_actor()

      inputs = [
        build_input("The executive demands power, authority, and control to dominate the market with influence")
      ]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)
      assert profile.dominant_driver == :control
    end

    test "security-related text yields :security as dominant driver" do
      actor = build_actor()

      inputs = [
        build_input(
          "The organization must protect its assets, maintain a safe and stable environment, preserve operations, and defend its interests"
        )
      ]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)
      assert profile.dominant_driver == :security
    end
  end

  # ---------------------------------------------------------------------------
  # profile_actors/2
  # ---------------------------------------------------------------------------

  describe "profile_actors/2" do
    test "profiles multiple actors with filtered inputs" do
      actors = [
        %{id: "a1", name: "Alpha Corp", type: "organization"},
        %{id: "a2", name: "Beta Ltd", type: "organization"}
      ]

      inputs = [
        build_input("Alpha Corp has strong authority and control over the market"),
        build_input("Beta Ltd faces lawsuit and prosecution risks")
      ]

      assert {:ok, profiles} = BehavioralModel.profile_actors(actors, inputs)
      assert length(profiles) == 2

      alpha = Enum.find(profiles, &(&1.actor_id == "a1"))
      beta = Enum.find(profiles, &(&1.actor_id == "a2"))

      assert alpha != nil
      assert beta != nil
    end

    test "returns error for empty actors list" do
      assert {:error, :no_actors} = BehavioralModel.profile_actors([], [])
    end

    test "filters inputs by actor name (case-insensitive)" do
      actors = [%{id: "a1", name: "Special Entity", type: "company"}]

      inputs = [
        build_input("special entity has strong profit and growth"),
        build_input("Unrelated text with no mention of the actor")
      ]

      assert {:ok, [profile]} = BehavioralModel.profile_actors(actors, inputs)
      # Should find indicators from the first input but not the second
      assert profile.evidence_indicators != []
    end
  end

  # ---------------------------------------------------------------------------
  # compliance_probability/1
  # ---------------------------------------------------------------------------

  describe "compliance_probability/1" do
    test "high security trait = higher compliance" do
      high_security = %{
        driver_distribution: %{
          status: 0.05,
          control: 0.05,
          security: 0.7,
          gain: 0.1,
          ideology: 0.05,
          legacy: 0.05
        },
        volatility: 0.1
      }

      low_security = %{
        driver_distribution: %{
          status: 0.05,
          control: 0.7,
          security: 0.05,
          gain: 0.1,
          ideology: 0.05,
          legacy: 0.05
        },
        volatility: 0.1
      }

      high_p = BehavioralModel.compliance_probability(high_security)
      low_p = BehavioralModel.compliance_probability(low_security)

      assert high_p > low_p
    end

    test "compliance probability is bounded [0, 1]" do
      profile = %{
        driver_distribution: %{
          status: 0.167,
          control: 0.167,
          security: 0.167,
          gain: 0.167,
          ideology: 0.167,
          legacy: 0.165
        },
        volatility: 0.5
      }

      p = BehavioralModel.compliance_probability(profile)
      assert p >= 0.0 and p <= 1.0
    end

    test "sigmoid produces values strictly in (0, 1)" do
      extreme_high = %{
        driver_distribution: %{security: 1.0, control: 0.0, gain: 1.0, status: 0.0, ideology: 0.0, legacy: 0.0},
        volatility: 0.0
      }

      extreme_low = %{
        driver_distribution: %{security: 0.0, control: 1.0, gain: 0.0, status: 0.0, ideology: 0.0, legacy: 0.0},
        volatility: 1.0
      }

      assert BehavioralModel.compliance_probability(extreme_high) > 0.0
      assert BehavioralModel.compliance_probability(extreme_high) < 1.0
      assert BehavioralModel.compliance_probability(extreme_low) > 0.0
      assert BehavioralModel.compliance_probability(extreme_low) < 1.0
    end
  end

  # ---------------------------------------------------------------------------
  # volatility/1
  # ---------------------------------------------------------------------------

  describe "volatility/1" do
    test "uniform driver distribution = higher entropy = higher volatility" do
      uniform = %{
        driver_distribution: %{
          status: 0.167,
          control: 0.167,
          security: 0.167,
          gain: 0.167,
          ideology: 0.167,
          legacy: 0.165
        },
        evidence_indicators: []
      }

      concentrated = %{
        driver_distribution: %{
          status: 0.01,
          control: 0.01,
          security: 0.01,
          gain: 0.95,
          ideology: 0.01,
          legacy: 0.01
        },
        evidence_indicators: []
      }

      uniform_v = BehavioralModel.volatility(uniform)
      concentrated_v = BehavioralModel.volatility(concentrated)

      assert uniform_v >= concentrated_v
    end

    test "volatility is bounded [0, 1]" do
      profile = %{
        driver_distribution: %{
          status: 0.167,
          control: 0.167,
          security: 0.167,
          gain: 0.167,
          ideology: 0.167,
          legacy: 0.165
        },
        evidence_indicators: [
          %{text: "profit", category: :driver, target: :gain, weight: 1.0, source: "s1"},
          %{text: "revenue", category: :driver, target: :gain, weight: 1.0, source: "s1"}
        ]
      }

      v = BehavioralModel.volatility(profile)
      assert v >= 0.0 and v <= 1.0
    end

    test "consistent evidence reduces volatility" do
      # All indicators point to same driver
      consistent = %{
        driver_distribution: %{
          status: 0.1,
          control: 0.1,
          security: 0.1,
          gain: 0.5,
          ideology: 0.1,
          legacy: 0.1
        },
        evidence_indicators: [
          %{text: "profit", category: :driver, target: :gain, weight: 1.0, source: "s1"},
          %{text: "revenue", category: :driver, target: :gain, weight: 1.0, source: "s2"},
          %{text: "growth", category: :driver, target: :gain, weight: 1.0, source: "s3"}
        ]
      }

      # Indicators point to different drivers
      inconsistent = %{
        driver_distribution: %{
          status: 0.2,
          control: 0.2,
          security: 0.2,
          gain: 0.2,
          ideology: 0.1,
          legacy: 0.1
        },
        evidence_indicators: [
          %{text: "profit", category: :driver, target: :gain, weight: 1.0, source: "s1"},
          %{text: "power", category: :driver, target: :control, weight: 1.0, source: "s2"},
          %{text: "protect", category: :driver, target: :security, weight: 1.0, source: "s3"}
        ]
      }

      consistent_v = BehavioralModel.volatility(consistent)
      inconsistent_v = BehavioralModel.volatility(inconsistent)

      assert consistent_v <= inconsistent_v
    end
  end

  # ---------------------------------------------------------------------------
  # Driver/fear distribution normalization
  # ---------------------------------------------------------------------------

  describe "softmax distribution properties" do
    test "driver distribution sums to approximately 1.0" do
      actor = build_actor()
      inputs = [build_input("Revenue profit growth acquisition return")]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)

      sum = profile.driver_distribution |> Map.values() |> Enum.sum()
      assert_in_delta sum, 1.0, 0.01
    end

    test "fear distribution sums to approximately 1.0" do
      actor = build_actor()
      inputs = [build_input("Lawsuit prosecution penalty bankruptcy debt")]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)

      sum = profile.fear_distribution |> Map.values() |> Enum.sum()
      assert_in_delta sum, 1.0, 0.01
    end

    test "all distribution values are non-negative" do
      actor = build_actor()
      inputs = [build_input("Mixed signals with profit and lawsuit")]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)

      assert Enum.all?(Map.values(profile.driver_distribution), &(&1 >= 0.0))
      assert Enum.all?(Map.values(profile.fear_distribution), &(&1 >= 0.0))
    end
  end

  # ---------------------------------------------------------------------------
  # Fear vector detection
  # ---------------------------------------------------------------------------

  describe "fear vector detection" do
    test "legal-related text yields :legal fear" do
      actor = build_actor()
      inputs = [build_input("Facing lawsuit and prosecution with regulatory penalty and violation concerns")]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)
      assert profile.fear_vector == :legal
    end

    test "financial loss text yields :financial_loss fear" do
      actor = build_actor()
      inputs = [build_input("Risk of bankruptcy and debt with insolvent default scenario")]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)
      assert profile.fear_vector == :financial_loss
    end
  end

  # ---------------------------------------------------------------------------
  # Confidence
  # ---------------------------------------------------------------------------

  describe "confidence scoring" do
    test "more indicators = higher confidence" do
      actor = build_actor()
      few_inputs = [build_input("profit")]
      many_inputs = [build_input("profit revenue growth acquisition return power authority control influence dominate")]

      assert {:ok, few_profile} = BehavioralModel.profile(actor, few_inputs)
      assert {:ok, many_profile} = BehavioralModel.profile(actor, many_inputs)

      assert many_profile.confidence > few_profile.confidence
    end

    test "confidence is bounded [0, 1]" do
      actor = build_actor()

      inputs = [
        build_input(
          "profit revenue growth acquisition return " <>
            "power authority control influence dominate " <> "protect safe stable preserve defend"
        )
      ]

      assert {:ok, profile} = BehavioralModel.profile(actor, inputs)
      assert profile.confidence >= 0.0 and profile.confidence <= 1.0
    end
  end
end
