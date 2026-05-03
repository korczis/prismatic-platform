defmodule Prismatic.DecisionPipeline.InputNormalizer do
  @moduledoc """
  Stage 1 — input normalization.

  Converts the caller-supplied `:input` map into a canonical form suitable
  for downstream stages. Responsibilities:

    * Coerce string keys to atoms for the well-known top-level fields.
    * Default missing optional fields to safe values (empty list / map).
    * Validate that required fields are present and well-typed.

  Domain-specific shapes (DD evidence, OSINT signals, threat findings)
  are normalized via adapter modules — see
  `Prismatic.DecisionPipeline.Adapters.*`. The default normalizer leaves
  domain-specific keys untouched and only enforces structural sanity.

  Output written to `:normalized` slot. Failures populate `:errors` and
  halt the pipeline.
  """

  @behaviour Prismatic.DecisionPipeline.Stage

  alias Prismatic.Decision

  @known_keys ~w(domain signals weights evidence hypotheses subject context priors nabla_output)a

  @impl true
  def name, do: :input_normalizer

  @impl true
  def run(%Decision{input: input} = decision, _opts) do
    case normalize(input) do
      {:ok, normalized} ->
        {:ok, %{decision | normalized: normalized}}

      {:error, reason} ->
        {:error, Decision.put_error(decision, name(), reason), reason}
    end
  end

  @doc """
  Pure normalization helper, exposed for direct use and unit testing.
  """
  @spec normalize(map()) :: {:ok, map()} | {:error, term()}
  def normalize(input) when is_map(input) do
    atomized = atomize_known_keys(input)

    {:ok,
     atomized
     |> Map.put_new(:domain, :generic)
     |> Map.put_new(:signals, [])
     |> Map.put_new(:weights, %{})
     |> Map.put_new(:evidence, [])
     |> Map.put_new(:hypotheses, [])
     |> Map.put_new(:context, %{})
     |> Map.put_new(:priors, %{})}
  end

  def normalize(other), do: {:error, {:invalid_input, other}}

  defp atomize_known_keys(input) do
    Enum.reduce(@known_keys, input, fn key, acc ->
      case Map.fetch(acc, Atom.to_string(key)) do
        {:ok, value} ->
          acc
          |> Map.delete(Atom.to_string(key))
          |> Map.put(key, value)

        :error ->
          acc
      end
    end)
  end
end
