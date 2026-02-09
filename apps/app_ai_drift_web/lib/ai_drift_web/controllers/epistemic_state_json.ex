defmodule AppAiDriftWeb.EpistemicStateJSON do
  @moduledoc """
  JSON serialization for Epistemic Engine state exposure.

  **CANONICAL SPECIFICATION**:
  - EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_2026-02-09.md
  - EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_HOTFIX_2026-02-10.md

  **FIELD MAPPING** (Canonical 2026-02-10):
  - epistemic_status := state_type (database)
  - confidence_score := confidence (database)
  - uncertainty_score := uncertainty (database)
  - bifurcation_detected := computed (state_type == "bifurcating")

  **ALPINE STYLE**: Minimal, explicit, exact canonical field projection only.
  """

  alias AppAiDrift.Epistemic.State

  @doc """
  Renders a list of epistemic states with pagination.
  """
  def index(%{states: states, limit: limit, offset: offset, total: total}) do
    %{
      data: Enum.map(states, &epistemic_state_json/1),
      pagination: %{
        limit: limit,
        offset: offset,
        total: total
      }
    }
  end

  @doc """
  Renders a single epistemic state.
  """
  def show(%{state: state}) do
    epistemic_state_json(state)
  end

  # Private function: Project database schema to canonical API fields
  defp epistemic_state_json(%State{} = state) do
    %{
      # Identity fields (direct mapping)
      tenant_id: state.tenant_id,
      system_id: state.system_id,
      bucket_start: state.bucket_start,
      bucket_size_sec: state.bucket_size_sec,
      engine_version: state.engine_version,
      ruleset_hash: state.ruleset_hash,

      # State fields (canonical mapping per 2026-02-10 hotfix)
      epistemic_status: state.state_type,
      confidence_score: state.confidence,
      uncertainty_score: state.uncertainty,
      bifurcation_detected: state.state_type == "bifurcating",

      # Metadata fields (direct mapping)
      observed_at: state.observed_at,
      last_event_at: state.last_event_at,
      inserted_at: state.inserted_at
    }
  end
end
