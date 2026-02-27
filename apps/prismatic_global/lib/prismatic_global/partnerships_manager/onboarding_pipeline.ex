defmodule PrismaticGlobal.PartnershipsManager.OnboardingPipeline do
  @moduledoc """
  Partner Onboarding Pipeline

  Manages the 5-phase partner onboarding process:
  1. Due Diligence
  2. Legal Framework
  3. Pilot Deployment
  4. Full Integration
  5. Joint Go-to-Market
  """

  @phases [
    :due_diligence,
    :legal_framework,
    :pilot_deployment,
    :full_integration,
    :joint_go_to_market
  ]

  @doc """
  Creates a new onboarding pipeline for a partner.

  Returns the pipeline structure with all phases initialized.
  """
  @spec create_pipeline(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def create_pipeline(partner_name, config) when is_binary(partner_name) and is_map(config) do
    if partner_name == "" do
      {:error, "Partner name cannot be empty"}
    else
      pipeline = %{
        partner_name: partner_name,
        pipeline_id: generate_pipeline_id(),
        current_phase: :due_diligence,
        phases: initialize_phases(config),
        status: :active,
        config: config,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      {:ok, pipeline}
    end
  end

  @doc """
  Gets the current status of an onboarding pipeline.
  """
  @spec get_status(map()) :: map()
  def get_status(pipeline) when is_map(pipeline) do
    completed_phases = pipeline.phases
    |> Enum.count(fn phase -> phase.status == :completed end)

    %{
      partner_name: pipeline.partner_name,
      pipeline_id: pipeline.pipeline_id,
      current_phase: pipeline.current_phase,
      status: pipeline.status,
      progress: completed_phases / length(@phases),
      completed_phases: completed_phases,
      total_phases: length(@phases),
      phases: pipeline.phases,
      created_at: pipeline.created_at,
      updated_at: pipeline.updated_at
    }
  end

  @doc """
  Advances the pipeline to the specified phase.

  Validates that the transition is valid (sequential phases only).
  """
  @spec advance_phase(map(), atom()) :: {:ok, map()} | {:error, String.t()}
  def advance_phase(pipeline, target_phase) when is_map(pipeline) and is_atom(target_phase) do
    if valid_phase_transition?(pipeline.current_phase, target_phase) do
      updated_phases = Enum.map(pipeline.phases, fn phase ->
        cond do
          phase.name == pipeline.current_phase ->
            %{phase | status: :completed, completed_at: DateTime.utc_now()}

          phase.name == target_phase ->
            %{phase | status: :in_progress, started_at: DateTime.utc_now()}

          true ->
            phase
        end
      end)

      updated_pipeline = %{pipeline |
        current_phase: target_phase,
        phases: updated_phases,
        updated_at: DateTime.utc_now()
      }

      {:ok, updated_pipeline}
    else
      {:error, "Invalid phase transition from #{pipeline.current_phase} to #{target_phase}"}
    end
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp initialize_phases(config) do
    configured_phases = Map.get(config, :phases, [])

    if configured_phases != [] do
      Enum.map(configured_phases, fn phase ->
        Map.merge(phase, %{
          started_at: nil,
          completed_at: nil
        })
      end)
    else
      Enum.map(@phases, fn phase_name ->
        %{
          name: phase_name,
          status: if(phase_name == :due_diligence, do: :in_progress, else: :pending),
          duration_weeks: duration_for(phase_name),
          started_at: if(phase_name == :due_diligence, do: DateTime.utc_now(), else: nil),
          completed_at: nil
        }
      end)
    end
  end

  defp duration_for(phase) do
    case phase do
      :due_diligence -> 2
      :legal_framework -> 4
      :pilot_deployment -> 6
      :full_integration -> 8
      :joint_go_to_market -> 4
    end
  end

  defp valid_phase_transition?(current, target) do
    current_index = Enum.find_index(@phases, &(&1 == current))
    target_index = Enum.find_index(@phases, &(&1 == target))

    current_index != nil and target_index != nil and target_index == current_index + 1
  end

  defp generate_pipeline_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end
