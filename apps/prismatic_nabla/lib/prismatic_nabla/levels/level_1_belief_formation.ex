defmodule PrismaticNabla.Levels.BeliefFormation do
  @moduledoc """
  # Level 1 - Belief Formation

  Transforms raw signals from Level 0 into first-order propositional beliefs
  with confidence, provenance, and decay tracking.

  ## Core Functions

  - Proposition extraction from signals
  - Confidence scoring based on signal quality
  - Provenance tracking for auditability
  - Time decay initialization

  ## Output Schema

  ```
  belief(subject, predicate, value, timestamp, confidence, source, decay_rate)
  ```

  ## Algorithms

  - Segmentation-to-symbols via pattern matching
  - Confidence fusion using Dempster-Shafer / Bayesian updates
  - Provenance graph construction
  """

  @behaviour PrismaticNabla.Levels.LevelBehaviour

  alias PrismaticNabla.Types.{Signal, Belief}

  @impl true
  def level, do: 1

  @impl true
  def name, do: "Belief Formation"

  @impl true
  def description do
    "Transforms raw signals into first-order propositional beliefs"
  end

  @doc """
  Processes Level 0 output to form beliefs.
  """
  @impl true
  def process(input, context) do
    context = context || %{}
    signals = extract_signals(input)

    if length(signals) < 2 do
      # Axiom 1: No single signal is meaningful
      {:ok,
       %{
         beliefs: [],
         confidence: 0.0,
         warning: :insufficient_signals,
         metadata: %{signal_count: length(signals)}
       }}
    else
      beliefs = form_beliefs(signals, context)
      avg_confidence = calculate_average_confidence(beliefs)

      {:ok,
       %{
         beliefs: beliefs,
         belief_count: length(beliefs),
         confidence: avg_confidence,
         signal_count: length(signals),
         modalities_used: extract_modalities(signals),
         metadata: %{
           formation_timestamp: DateTime.utc_now(),
           decay_rate: Map.get(context, :decay_rate, 0.01)
         }
       }}
    end
  end

  @doc """
  Forms beliefs from a list of signals.
  """
  @spec form_beliefs([Signal.t()], map()) :: [Belief.t()]
  def form_beliefs(signals, context) do
    # Group signals by semantic similarity
    grouped = group_signals(signals)

    # Form beliefs from each group
    Enum.flat_map(grouped, fn {_key, group_signals} ->
      if length(group_signals) >= 1 do
        form_belief_from_group(group_signals, context)
      else
        []
      end
    end)
  end

  # Private functions

  defp extract_signals(%{signals: signals}) when is_list(signals), do: signals
  defp extract_signals(%{previous_output: %{signals: signals}}), do: signals
  defp extract_signals(signals) when is_list(signals), do: signals
  defp extract_signals(_), do: []

  defp group_signals(signals) do
    signals
    |> Enum.group_by(&signal_group_key/1)
  end

  defp signal_group_key(signal) do
    content = Map.get(signal, :content, %{})

    cond do
      is_map(content) and Map.has_key?(content, :key) ->
        Map.get(content, :key)

      is_map(content) and Map.has_key?(content, :type) ->
        Map.get(content, :type)

      is_binary(content) ->
        String.slice(content, 0, 20)

      true ->
        :default
    end
  end

  defp form_belief_from_group(signals, context) do
    now = DateTime.utc_now()
    _primary_signal = List.first(signals)

    content = extract_proposition(signals)
    confidence = fuse_confidence(signals)

    belief = %{
      id: generate_id(),
      content: content,
      level: 1,
      type: determine_belief_type(content),
      confidence: confidence,
      supporting_signals: signals,
      contradicting_signals: [],
      derived_from: Enum.map(signals, & &1.id) |> Enum.reject(&is_nil/1),
      timestamp: now,
      last_updated: now,
      decay_rate: Map.get(context, :decay_rate, 0.01),
      metadata: %{
        modalities: Enum.map(signals, & &1.modality) |> Enum.uniq(),
        source_count: length(signals)
      }
    }

    [belief]
  end

  defp extract_proposition(signals) do
    # Combine signal contents into a proposition
    contents =
      signals
      |> Enum.map(& &1.content)
      |> Enum.reject(&is_nil/1)

    case contents do
      [] ->
        %{subject: :unknown, predicate: :exists, value: nil}

      [single] when is_map(single) ->
        normalize_proposition(single)

      [single] when is_binary(single) ->
        %{subject: :text, predicate: :states, value: single}

      multiple ->
        %{subject: :composite, predicate: :comprises, value: multiple}
    end
  end

  defp normalize_proposition(content) when is_map(content) do
    %{
      subject: Map.get(content, :subject, Map.get(content, :key, :unknown)),
      predicate: Map.get(content, :predicate, :has_value),
      value: Map.get(content, :value, content)
    }
  end

  defp fuse_confidence(signals) do
    # Dempster-Shafer-inspired confidence fusion
    confidences = Enum.map(signals, &Map.get(&1, :confidence, 0.5))

    if Enum.empty?(confidences) do
      0.0
    else
      # Combined confidence using mass function combination
      combined =
        Enum.reduce(confidences, 1.0, fn c, acc ->
          # Combine masses: result = 1 - (1-a)(1-b)
          1.0 - (1.0 - acc) * (1.0 - c)
        end)

      # Multi-modal bonus (Axiom: convergence increases confidence)
      modality_count =
        signals
        |> Enum.map(& &1.modality)
        |> Enum.uniq()
        |> length()

      modal_bonus = min(0.1, (modality_count - 1) * 0.05)

      Float.round(min(1.0, combined + modal_bonus), 3)
    end
  end

  defp determine_belief_type(content) when is_map(content) do
    predicate = Map.get(content, :predicate, :unknown)

    cond do
      predicate in [:wants, :desires, :intends] -> :goal
      predicate in [:believes, :thinks] -> :meta
      predicate in [:should, :must, :ought] -> :normative
      predicate in [:might, :could, :possibly] -> :hypothetical
      true -> :factual
    end
  end

  defp determine_belief_type(_), do: :factual

  defp calculate_average_confidence(beliefs) do
    if Enum.empty?(beliefs) do
      0.0
    else
      beliefs
      |> Enum.map(&Map.get(&1, :confidence, 0.5))
      |> Enum.sum()
      |> Kernel./(length(beliefs))
      |> Float.round(3)
    end
  end

  defp extract_modalities(signals) do
    signals
    |> Enum.map(&Map.get(&1, :modality))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp generate_id do
    "bel-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
