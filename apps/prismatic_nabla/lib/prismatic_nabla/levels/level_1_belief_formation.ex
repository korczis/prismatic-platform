defmodule PrismaticNabla.Levels.BeliefFormation do
  @moduledoc """
  # Level 1 - Belief Formation

  Transforms raw signals from Level 0 into first-order propositional beliefs
  with confidence, provenance, and decay tracking.

  ## Overview

  Belief Formation is the first level where meaning is assigned. Raw signals
  become structured beliefs with subjects, predicates, and values. This is
  where NABLA begins to "understand" input, but with strict adherence to
  Axiom 1 (Signal Plurality) - at least 2 signals required.

  ## CRITICAL DESIGN PRINCIPLE

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  Axiom 1 ENFORCED: No single signal is meaningful.              │
  │                                                                 │
  │  < 2 signals → No beliefs formed, warning returned              │
  │  >= 2 signals → Beliefs formed with fused confidence            │
  │                                                                 │
  │  Every belief tracks its provenance (which signals support it). │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Core Functions

  | Function | Description | Axiom |
  |----------|-------------|-------|
  | **Signal Grouping** | Group related signals | N/A |
  | **Proposition Extraction** | Convert to subject-predicate-value | N/A |
  | **Confidence Fusion** | Dempster-Shafer combination | N/A |
  | **Provenance Tracking** | Record signal sources | N/A |
  | **Modal Bonus** | Multi-modal signals boost confidence | Axiom 2 |

  ## Belief Schema

  ```elixir
  %{
    id: "bel-...",                    # Unique identifier
    content: %{                        # Propositional content
      subject: :user_123,
      predicate: :has_value,
      value: "active"
    },
    level: 1,                          # Formation level
    type: :factual,                    # Belief type
    confidence: 0.75,                  # Fused confidence
    supporting_signals: [...],         # Provenance
    contradicting_signals: [],         # For Axiom 2
    derived_from: ["sig-1", "sig-2"],  # Signal IDs
    timestamp: ~U[...],                # Axiom 4
    decay_rate: 0.01                   # Time decay rate
  }
  ```

  ## Belief Types

  | Type | Predicate Patterns | Example |
  |------|-------------------|---------|
  | `:factual` | Default | "X is Y" |
  | `:goal` | wants, desires, intends | "User wants Z" |
  | `:meta` | believes, thinks | "A believes B" |
  | `:normative` | should, must, ought | "X should Y" |
  | `:hypothetical` | might, could, possibly | "X might be Y" |

  ## Confidence Fusion Algorithm

  Uses Dempster-Shafer inspired combination:

  ```
  combined = 1 - (1-a)(1-b)   # Mass function combination
  modal_bonus = min(0.1, (modality_count - 1) * 0.05)
  final = min(1.0, combined + modal_bonus)
  ```

  ## Usage Example

      # Process signals into beliefs
      iex> signals = [%{modality: :textual, content: %{key: "name"}}, ...]
      iex> {:ok, result} = BeliefFormation.process(%{signals: signals}, %{})
      iex> length(result.beliefs) > 0
      true

      # Insufficient signals returns warning
      iex> {:ok, result} = BeliefFormation.process(%{signals: [%{}]}, %{})
      iex> result.warning
      :insufficient_signals

  ## Cross-References

  - `PrismaticNabla.Levels.RawPerception` - Level 0, provides input signals
  - `PrismaticNabla.Levels.RecursiveBelief` - Level 2, builds on our beliefs
  - `PrismaticNabla.Types.Signal` - Input signal structure
  - `PrismaticNabla.Types.Belief` - Output belief structure
  - `PrismaticNabla.Axioms` - Axiom 1 enforced here

  See: NABLA-Infinity Architecture Specification, Section 1.1 (Belief Formation)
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
  Processes Level 0 output to form beliefs with empty context.
  Convenience wrapper for process/2.
  """
  @spec process(map()) :: {:ok, map()} | {:error, atom()}
  def process(input), do: process(input, %{})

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
