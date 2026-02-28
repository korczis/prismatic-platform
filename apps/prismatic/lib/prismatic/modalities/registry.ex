defmodule Prismatic.Modalities.Registry do
  @moduledoc """
  DSL for defining modalities and their resonance connections.

  Provides a declarative way to define dynamic state modalities with their properties,
  decay models, and resonance relationships. Modalities defined here can be seeded
  into the database for use by agents and societies.

  ## Usage

      use Prismatic.Modalities.Registry

      defmodality :focus_level,
        layer: :l3_cognitive,
        name: "Focus Level",
        description: "Current level of focused attention",
        dtype: :scalar,
        domain: %{min: 0.0, max: 1.0, default: 0.5},
        decay: :exponential,
        decay_params: %{half_life: 600},
        unit: "normalized",
        tags: ["cognitive", "attention"]

      defresonance :focus_level,
        influences: [
          {:cognitive_clarity, 0.4, delay: 0},
          {:task_engagement, 0.5, delay: 30},
          {:mental_fatigue, -0.3, delay: 0}
        ]

  ## Modality Layers (12 Total)

  - `:l1_biological` - Physiological states (heart rate, breathing, sleep)
  - `:l2_affective` - Emotional states (joy, fear, anger, trust)
  - `:l3_cognitive` - Thinking states (attention, memory, reasoning)
  - `:l4_social` - Interpersonal states (rapport, empathy, trust)
  - `:l5_metacognitive` - Self-awareness states (introspection, monitoring)
  - `:l6_motivational` - Drive states (achievement, affiliation, power)
  - `:l7_attentional` - Focus states (selective, divided, sustained)
  - `:l8_temporal` - Time perception (urgency, flow, time pressure)
  - `:l9_spatial` - Spatial awareness (location, orientation, proximity)
  - `:l10_epistemic` - Knowledge states (certainty, confusion, curiosity)
  - `:l11_existential` - Existential states (purpose, meaning, significance)
  - `:l12_transcendent` - Peak states (flow, transcendence, unity)

  ## Data Types

  - `:scalar` - Single numeric value
  - `:vector` - Multi-dimensional array
  - `:enum` - Discrete categorical values
  - `:boolean` - True/false states
  - `:complex` - Custom structured data

  ## Decay Models

  - `:exponential` - Exponential decay with rate or half_life
  - `:linear` - Linear decay with rate
  - `:step` - Step function with threshold
  - `:logistic` - Logistic decay with rate and midpoint
  - `:none` - No automatic decay
  """

  @doc """
  Defines a new modality.

  ## Options

  - `:layer` - Modality layer (required, e.g., :l1_biological)
  - `:name` - Display name (required)
  - `:description` - Detailed description (optional)
  - `:dtype` - Data type (required, :scalar, :vector, :enum, :boolean, :complex)
  - `:domain` - Domain specification (required, dtype-specific)
  - `:decay` - Decay model (optional, default: :exponential)
  - `:decay_params` - Decay parameters (required if decay != :none)
  - `:unit` - Measurement unit (optional, e.g., "bpm", "ms")
  - `:tags` - List of tags (optional)
  - `:metadata` - Additional metadata (optional)
  """
  defmacro defmodality(slug, opts) do
    quote do
      @modalities {unquote(slug), unquote(opts)}
    end
  end

  @doc """
  Defines resonance connections from a modality to other modalities.

  Resonance represents how changes in one modality influence others.

  ## Options

  - `:influences` - List of {target_slug, weight, delay} tuples
    - `target_slug` - The modality being influenced
    - `weight` - Influence strength (-1.0 to +1.0)
      - Positive: increase in source → increase in target
      - Negative: increase in source → decrease in target
    - `delay` - Propagation delay in seconds

  ## Example

      defresonance :stress,
        influences: [
          {:cortisol_level, 0.7, delay: 300},      # Stress → cortisol up (5 min)
          {:heart_rate_variability, -0.6, delay: 0}, # Stress → HRV down (immediate)
          {:cognitive_clarity, -0.4, delay: 30}    # Stress → clarity down (30s)
        ]
  """
  defmacro defresonance(slug, opts) do
    quote do
      @resonances {unquote(slug), unquote(opts)}
    end
  end

  defmacro __using__(_opts) do
    quote do
      import Prismatic.Modalities.Registry

      Module.register_attribute(__MODULE__, :modalities, accumulate: true)
      Module.register_attribute(__MODULE__, :resonances, accumulate: true)

      @before_compile Prismatic.Modalities.Registry
    end
  end

  defmacro __before_compile__(_env) do
    quote do
      def all_modalities, do: @modalities |> Enum.reverse()
      def all_resonances, do: @resonances |> Enum.reverse()

      @spec get_modality(term()) :: {:ok, term()} | {:error, term()}
      def get_modality(slug) do
        Enum.find(all_modalities(), fn {s, _opts} -> s == slug end)
      end

      @spec get_resonance(term()) :: {:ok, term()} | {:error, term()}
      def get_resonance(slug) do
        Enum.find(all_resonances(), fn {s, _opts} -> s == slug end)
      end

      @spec count_modalities() :: non_neg_integer()
      def count_modalities do
        length(all_modalities())
      end

      @spec count_resonances() :: non_neg_integer()
      def count_resonances do
        all_resonances()
        |> Enum.map(fn {_slug, opts} ->
          influences = Keyword.get(opts, :influences, [])
          length(influences)
        end)
        |> Enum.sum()
      end
    end
  end
end
