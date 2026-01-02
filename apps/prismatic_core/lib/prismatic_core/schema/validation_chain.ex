defmodule PrismaticCore.Schema.ValidationChain do
  @moduledoc """
  Ecto schema for validation chains.

  Validation chains manage complex multi-step validation proofs with
  dependency tracking and consciousness-level awareness.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticCore.Schema.Investigation
  alias PrismaticCore.Schema.ValidationSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @consciousness_levels ~w(l1_reaction l2_pattern l3_prediction l4_reflection l5_meta_reflection l6_abstraction l7_transposition l8_epistemic_resonance l9_self_recursive l10_trans_ontological l11_annihilation l12_singularity)a

  schema "validation_chains" do
    field(:chain_name, :string)
    field(:chain_data, :map)
    field(:dependency_graph, :map)
    field(:execution_order, {:array, :integer})
    field(:final_result, :boolean)
    field(:confidence_aggregate, :decimal)
    field(:weakest_link_confidence, :decimal)
    field(:total_steps, :integer)
    field(:completed_steps, :integer, default: 0)
    field(:failed_steps, :integer, default: 0)
    field(:consciousness_level, Ecto.Enum, values: @consciousness_levels, default: :l6_abstraction)
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)

    belongs_to(:investigation, Investigation)
    belongs_to(:session, ValidationSession)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.ValidationChain.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.ValidationChain.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.ValidationChain.changeset(arg_3, %{})
    result
  """
  def changeset(chain, attrs) do
    chain
    |> cast(attrs, [
      :investigation_id,
      :session_id,
      :chain_name,
      :chain_data,
      :dependency_graph,
      :execution_order,
      :final_result,
      :confidence_aggregate,
      :weakest_link_confidence,
      :total_steps,
      :completed_steps,
      :failed_steps,
      :consciousness_level,
      :started_at,
      :completed_at
    ])
    |> validate_required([:chain_name, :chain_data, :total_steps, :consciousness_level])
    |> validate_inclusion(:consciousness_level, @consciousness_levels)
    |> validate_number(:total_steps, greater_than: 0)
    |> validate_number(:completed_steps, greater_than_or_equal_to: 0)
    |> validate_number(:failed_steps, greater_than_or_equal_to: 0)
    |> validate_number(:confidence_aggregate, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:weakest_link_confidence, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> foreign_key_constraint(:investigation_id)
    |> foreign_key_constraint(:session_id)
    |> validate_chain_consistency()
  end

  @doc """
  Creates a changeset for a new validation chain.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Creates changeset given attrs.

    iex> PrismaticCore.Schema.ValidationChain.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.ValidationChain.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.ValidationChain.create_changeset(%{})
    {:ok, struct}
  """
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("completed_steps", 0)
      |> Map.put_new("failed_steps", 0)
      |> Map.put_new("consciousness_level", "l6_abstraction")

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Starts a validation chain.
  """
  @spec start_chain_changeset(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts chain changeset given chain.

    iex> PrismaticCore.Schema.ValidationChain.start_chain_changeset(arg_1)
    result

    iex> PrismaticCore.Schema.ValidationChain.start_chain_changeset(arg_2)
    result

    iex> PrismaticCore.Schema.ValidationChain.start_chain_changeset(arg_3)
    result
  """
  def start_chain_changeset(chain) do
    changeset(chain, %{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @doc """
  Updates chain progress.
  """
  @spec update_progress_changeset(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Updates progress changeset given chain and given completed steps and given failed steps.

    iex> PrismaticCore.Schema.ValidationChain.update_progress_changeset(arg_1, arg_1, arg_1, arg_1)
    {:ok, updated}

    iex> PrismaticCore.Schema.ValidationChain.update_progress_changeset(arg_2, arg_2, arg_2, arg_2)
    {:ok, updated}

    iex> PrismaticCore.Schema.ValidationChain.update_progress_changeset(arg_3, arg_3, arg_3, arg_3)
    {:ok, updated}
  """
  def update_progress_changeset(chain, completed_steps, failed_steps, confidence_aggregate \\ nil) do
    attrs = %{
      completed_steps: completed_steps,
      failed_steps: failed_steps
    }

    attrs =
      if confidence_aggregate do
        Map.put(attrs, :confidence_aggregate, confidence_aggregate)
      else
        attrs
      end

    # Check if chain is complete
    total_processed = completed_steps + failed_steps

    attrs =
      if total_processed >= chain.total_steps do
        attrs
        |> Map.put(:final_result, completed_steps > failed_steps)
        |> Map.put(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
      else
        attrs
      end

    changeset(chain, attrs)
  end

  @doc """
  Completes a validation chain.
  """
  @spec complete_chain_changeset(term(), term(), term(), term()) :: term()
  @doc """
  Executes complete chain changeset.

    iex> PrismaticCore.Schema.ValidationChain.complete_chain_changeset(arg_1, arg_1, "id_1", "id_1")
    result

    iex> PrismaticCore.Schema.ValidationChain.complete_chain_changeset(arg_2, arg_2, "id_2", "id_2")
    result

    iex> PrismaticCore.Schema.ValidationChain.complete_chain_changeset(arg_3, arg_3, "id_3", "id_3")
    result
  """
  def complete_chain_changeset(chain, final_result, confidence_aggregate, weakest_link_confidence) do
    changeset(chain, %{
      final_result: final_result,
      confidence_aggregate: confidence_aggregate,
      weakest_link_confidence: weakest_link_confidence,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  # Private helper functions

  defp validate_chain_consistency(changeset) do
    completed = get_field(changeset, :completed_steps) || 0
    failed = get_field(changeset, :failed_steps) || 0
    total = get_field(changeset, :total_steps) || 0

    if completed + failed > total do
      add_error(changeset, :completed_steps, "completed + failed steps cannot exceed total steps")
    else
      changeset
    end
  end
end
