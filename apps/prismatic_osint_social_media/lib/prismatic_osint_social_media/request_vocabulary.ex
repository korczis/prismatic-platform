defmodule PrismaticOsintSocialMedia.RequestVocabulary do
  @moduledoc """
  The closed vocabularies of an `OperationRequest`, defined once.

  `OperationRequest.new/1` validates `environment`, `data_classification`,
  `expected_impact` and each `evidence_requirements` entry against them, and
  `PolicyEngine` checks the same lists (environment as a boundary, the rest as
  request shape). A value is accepted as one of the listed atoms or as its
  string form; strings are looked up in an explicit string-to-atom table built
  from the lists here, so no atom is ever created from input.
  """

  @vocabularies %{
    environment: [:production, :staging, :lab_fixture, :development],
    data_classification: [:unclassified, :confidential, :restricted],
    expected_impact: [:low, :medium, :high, :critical],
    evidence_requirement: [
      :dom_capture,
      :sha256_hash,
      :screenshot_capture,
      :chain_of_custody,
      :full_audit_log,
      :signed_approval
    ]
  }

  @by_string Map.new(@vocabularies, fn {name, atoms} ->
               {name, Map.new(atoms, &{Atom.to_string(&1), &1})}
             end)

  @type vocabulary ::
          :environment | :data_classification | :expected_impact | :evidence_requirement

  @doc "The atoms `vocabulary` admits, in declaration order."
  @spec values(vocabulary()) :: [atom()]
  def values(vocabulary), do: Map.fetch!(@vocabularies, vocabulary)

  @doc """
  `{:ok, atom}` when `value` is an atom of `vocabulary` or the string form of
  one; `:error` for anything else.
  """
  @spec cast(vocabulary(), term()) :: {:ok, atom()} | :error
  def cast(vocabulary, value) when is_atom(value) do
    if value in values(vocabulary), do: {:ok, value}, else: :error
  end

  def cast(vocabulary, value) when is_binary(value) do
    @by_string |> Map.fetch!(vocabulary) |> Map.fetch(value)
  end

  def cast(_vocabulary, _value), do: :error
end
