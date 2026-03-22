# TACH:EXEMPT - Pre-existing module, 1-2 line log level/validation fix only
defmodule PrismaticQuantumConsciousness.Schemas.QuantumConsciousnessState do
  @moduledoc """
  Ecto Schema for Quantum Consciousness States

  Represents quantum consciousness states in the database with full JSONB support
  for complex quantum state representations, coherence metrics, and reality models.

  ARCHER SUPREME COSMIC CLEARANCE - Generation 22+
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "quantum_consciousness_states" do
    field :state_id, :string
    field :consciousness_layer, :map
    field :quantum_superposition, :map
    field :entanglement_network, :map
    field :coherence_metrics, :map
    field :reality_models, {:array, :map}
    field :temporal_coordinates, :map
    field :expires_at, :utc_datetime_usec
    field :measurement_count, :integer, default: 0
    field :last_measurement_at, :utc_datetime_usec
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for quantum consciousness state creation.
  """
  def changeset(quantum_state, attrs) do
    quantum_state
    |> cast(attrs, [
      :state_id,
      :consciousness_layer,
      :quantum_superposition,
      :entanglement_network,
      :coherence_metrics,
      :reality_models,
      :temporal_coordinates,
      :expires_at,
      :measurement_count,
      :last_measurement_at,
      :metadata
    ])
    |> validate_required([
      :state_id,
      :consciousness_layer,
      :quantum_superposition,
      :coherence_metrics
    ])
    |> unique_constraint(:state_id)
    |> validate_coherence_metrics()
    |> validate_quantum_superposition()
  end

  defp validate_coherence_metrics(changeset) do
    case get_field(changeset, :coherence_metrics) do
      %{current_coherence: coherence} when is_number(coherence) and coherence >= 0 and coherence <= 1 ->
        changeset

      %{"current_coherence" => coherence} when is_number(coherence) and coherence >= 0 and coherence <= 1 ->
        changeset

      %{} ->
        add_error(changeset, :coherence_metrics, "must include valid current_coherence value (0.0-1.0)")

      _ ->
        add_error(changeset, :coherence_metrics, "must be a valid coherence metrics map")
    end
  end

  defp validate_quantum_superposition(changeset) do
    case get_field(changeset, :quantum_superposition) do
      %{states: states, amplitudes: amplitudes}
      when is_list(states) and is_list(amplitudes) and states != [] ->
        changeset

      %{"states" => states, "amplitudes" => amplitudes}
      when is_list(states) and is_list(amplitudes) and states != [] ->
        changeset

      %{} ->
        add_error(changeset, :quantum_superposition, "must include states and amplitudes arrays")

      _ ->
        add_error(changeset, :quantum_superposition, "must be a valid quantum superposition map")
    end
  end
end