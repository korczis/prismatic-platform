defmodule PrismaticNabla.Hypothesis do
  @moduledoc """
  # Level 1: Hypothesis Types & Validation

  Implements structured conjectures with single-type enforcement.

  ## Hypothesis Types (ONLY THESE)

  1. `:existence` - Does X exist?
  2. `:identity` - Is X = Y?
  3. `:relation` - Is X related to Y?
  4. `:control` - Does X control Y?
  5. `:behavior` - Does X behave as pattern P?
  6. `:risk` - Does X pose risk R?

  ## Rules

  - Each hypothesis must have **exactly one type**
  - Each hypothesis must have an **explicit subject**
  - Each hypothesis must **declare its assumptions**
  - **Cross-type inference is FORBIDDEN**
  """

  @types [:existence, :identity, :relation, :control, :behavior, :risk]

  @type hypothesis_type :: :existence | :identity | :relation | :control | :behavior | :risk

  @type t :: %__MODULE__{
          id: String.t(),
          type: hypothesis_type(),
          subject: term(),
          statement: String.t(),
          assumptions: [map()],
          supporting_signals: [map()],
          confidence: float(),
          state: atom(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @enforce_keys [:id, :type, :subject]
  defstruct [
    :id,
    :type,
    :subject,
    statement: "",
    assumptions: [],
    supporting_signals: [],
    confidence: 0.0,
    state: :seeded,
    created_at: nil,
    updated_at: nil
  ]

  @doc """
  Returns all valid hypothesis types.
  """
  @spec types() :: [hypothesis_type()]
  def types, do: @types

  @doc """
  Creates a new hypothesis with validation.
  """
  @spec create(hypothesis_type(), term(), [map()], keyword()) ::
          {:ok, t()} | {:error, term()}
  def create(type, subject, signals, opts \\ []) do
    with :ok <- validate_type(type),
         :ok <- validate_subject(subject),
         :ok <- validate_signals(signals) do
      now = DateTime.utc_now()

      hypothesis = %__MODULE__{
        id: generate_id(),
        type: type,
        subject: subject,
        statement: Keyword.get(opts, :statement, ""),
        assumptions: Keyword.get(opts, :assumptions, []),
        supporting_signals: signals,
        confidence: 0.0,
        state: :seeded,
        created_at: now,
        updated_at: now
      }

      {:ok, hypothesis}
    end
  end

  @doc """
  Validates that cross-type inference is not attempted.
  """
  @spec prevent_cross_type_inference(t(), t()) :: :ok | {:violation, String.t()}
  def prevent_cross_type_inference(%__MODULE__{type: type1}, %__MODULE__{type: type2})
      when type1 != type2 do
    {:violation, "Cross-type inference from #{type1} to #{type2} is forbidden"}
  end

  def prevent_cross_type_inference(_, _), do: :ok

  # Private

  defp validate_type(type) when type in @types, do: :ok
  defp validate_type(type), do: {:error, {:invalid_type, type}}

  defp validate_subject(nil), do: {:error, :subject_required}
  defp validate_subject(""), do: {:error, :subject_required}
  defp validate_subject(_), do: :ok

  defp validate_signals([]), do: {:error, :signals_required}
  defp validate_signals(signals) when length(signals) < 2, do: {:error, :insufficient_signals}
  defp validate_signals(_), do: :ok

  defp generate_id do
    "hyp-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
