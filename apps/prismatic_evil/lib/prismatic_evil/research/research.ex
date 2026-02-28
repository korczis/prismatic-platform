defmodule PrismaticEvil.Research do
  @moduledoc """
  Research Simulation Module

  Provides simulation capabilities for studying epistemic attacks and their effects.
  All simulations are for research purposes only.

  ## Simulation Categories

  - Epistemic capture simulation
  - Consensus manufacturing simulation
  - Cognitive overload simulation
  - Trust exploitation simulation
  - Reality distortion simulation

  ## Ethical Framework

  All simulations must comply with the ethical guidelines in `docs/ethical_framework.md`.
  """

  @type simulation_result :: %{
          attack_type: atom(),
          target_profile: map(),
          simulation_timeline: [map()],
          predicted_effects: map(),
          countermeasure_effectiveness: map()
        }

  @doc """
  Simulates an epistemic attack for research purposes.

  ## Attack Types

  - `:epistemic_capture` - Systematic takeover of knowledge sources
  - `:consensus_manufacturing` - False consensus creation
  - `:cognitive_overload` - Decision paralysis through information flooding
  - `:trust_exploitation` - Abuse of established trust relationships
  - `:reality_distortion` - Systematic truth corruption
  """
  @spec simulate_attack(attack_type :: atom(), target_profile :: map(), opts :: keyword()) ::
          {:ok, simulation_result()} | {:error, term()}
  def simulate_attack(attack_type, target_profile, opts \\ []) do
    duration = Keyword.get(opts, :duration, 10)
    intensity = Keyword.get(opts, :intensity, :moderate)

    simulation = %{
      attack_type: attack_type,
      target_profile: anonymize_profile(target_profile),
      intensity: intensity,
      duration: duration,
      simulation_timeline: generate_timeline(attack_type, duration, intensity),
      predicted_effects: predict_effects(attack_type, target_profile, duration),
      countermeasure_effectiveness: assess_countermeasures(attack_type),
      research_metadata: %{
        simulated_at: DateTime.utc_now(),
        ethical_clearance: :research_only
      }
    }

    {:ok, simulation}
  end

  defp anonymize_profile(profile) do
    profile
    |> Map.drop([:name, :email, :id, :personal_data])
    |> Map.put(:anonymized, true)
  end

  defp generate_timeline(attack_type, duration, intensity) do
    intensity_value = intensity_to_value(intensity)

    1..duration
    |> Enum.map(fn step ->
      %{
        step: step,
        attack_phase: phase_for_step(attack_type, step, duration),
        intensity: intensity_value,
        predicted_impact: step / duration * intensity_value
      }
    end)
  end

  defp phase_for_step(_attack_type, step, duration) do
    progress = step / duration

    cond do
      progress < 0.2 -> :initiation
      progress < 0.5 -> :escalation
      progress < 0.8 -> :saturation
      true -> :maintenance
    end
  end

  defp predict_effects(attack_type, _target_profile, duration) do
    base_effect = effect_baseline(attack_type)

    %{
      cognitive_degradation: min(1.0, base_effect * duration * 0.05),
      decision_quality_impact: min(1.0, base_effect * duration * 0.04),
      belief_shift_probability: min(1.0, base_effect * duration * 0.03),
      recovery_time_estimate: duration * 0.5
    }
  end

  defp effect_baseline(:epistemic_capture), do: 0.7
  defp effect_baseline(:consensus_manufacturing), do: 0.6
  defp effect_baseline(:cognitive_overload), do: 0.8
  defp effect_baseline(:trust_exploitation), do: 0.75
  defp effect_baseline(:reality_distortion), do: 0.65
  defp effect_baseline(_), do: 0.5

  defp assess_countermeasures(attack_type) do
    %{
      critical_thinking: countermeasure_effectiveness(attack_type, :critical_thinking),
      source_verification: countermeasure_effectiveness(attack_type, :source_verification),
      information_diversity: countermeasure_effectiveness(attack_type, :information_diversity),
      emotional_regulation: countermeasure_effectiveness(attack_type, :emotional_regulation)
    }
  end

  defp countermeasure_effectiveness(:epistemic_capture, :source_verification), do: 0.8
  defp countermeasure_effectiveness(:consensus_manufacturing, :information_diversity), do: 0.75
  defp countermeasure_effectiveness(:cognitive_overload, :emotional_regulation), do: 0.7
  defp countermeasure_effectiveness(:trust_exploitation, :critical_thinking), do: 0.65
  defp countermeasure_effectiveness(:reality_distortion, :source_verification), do: 0.8
  defp countermeasure_effectiveness(_, _), do: 0.5

  defp intensity_to_value(:low), do: 0.3
  defp intensity_to_value(:moderate), do: 0.6
  defp intensity_to_value(:high), do: 0.9
  defp intensity_to_value(_), do: 0.5
end
