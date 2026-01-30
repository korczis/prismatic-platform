defmodule PrismaticNarrative do
  @moduledoc """
  Prismatic Narrative - Narrative Execution Layer.

  Converts epistemic structures into long-term consistent narrative projections
  while maintaining coherence across temporal boundaries.

  ## Core Philosophy

  This module is **INTENTIONALLY LIMITED** - it can compose narratives from
  epistemic structures but **lacks the ability to persist identity or suppress
  alternatives**. This is a deliberate safety feature that prevents the system
  from creating authoritative, unchallengeable narratives.

  ## Architecture

  The Narrative Layer operates on three fundamental principles:

  1. **Epistemic Grounding**: All narratives must be traceable to underlying
     epistemic structures (bifurcations, deductions, beliefs)

  2. **Temporal Consistency**: Narratives maintain internal consistency across
     time without rigidly fixing future states

  3. **Alternative Preservation**: Multiple narrative lines coexist; the system
     never suppresses alternative interpretations

  ## Usage

      # Compose narrative from epistemic structures
      {:ok, narrative} = PrismaticNarrative.compose(epistemic_graph, opts)

      # Project narrative forward in time
      {:ok, projection} = PrismaticNarrative.project(narrative, timeline, opts)

      # Verify coherence
      {:ok, report} = PrismaticNarrative.verify_coherence(narrative)

      # Transform bifurcation output to narrative
      {:ok, narrative} = PrismaticNarrative.transform(bifurcation_result, :narrative)

  ## Safety Constraints

  The following capabilities are deliberately **NOT** implemented:

  - Identity persistence across sessions
  - Alternative suppression mechanisms
  - Authoritative narrative sealing
  - Retroactive narrative modification

  These constraints ensure narratives remain tools for understanding rather
  than instruments of control.

  """

  alias PrismaticNarrative.{Composer, Coherence, Projector, Transformer}

  @type epistemic_structure :: map()
  @type narrative :: Composer.narrative()
  @type projection :: Projector.projection()
  @type coherence_report :: Coherence.report()
  @type timeline :: Projector.timeline()
  @type transform_format :: :narrative | :summary | :timeline | :graph

  @doc """
  Compose a narrative from epistemic structures.

  Takes epistemic structures (bifurcation outputs, deduction results, belief
  networks) and composes them into a coherent narrative that maintains internal
  consistency while preserving uncertainty where appropriate.

  ## Parameters

  - `epistemic_structure` - The source epistemic data (bifurcation output,
    deduction graph, belief network, or composite structure)
  - `opts` - Composition options:
    - `:coherence_threshold` - Minimum coherence score (default: 0.7)
    - `:max_alternatives` - Maximum alternative narratives to preserve (default: 5)
    - `:temporal_scope` - Time scope for narrative (`:past`, `:present`, `:future`, `:all`)
    - `:style` - Narrative style (`:analytical`, `:descriptive`, `:predictive`)

  ## Returns

  - `{:ok, narrative}` - Successfully composed narrative
  - `{:error, reason}` - Composition failed with reason

  ## Examples

      iex> epistemic = %{type: :bifurcation, branches: [...]}
      iex> {:ok, narrative} = PrismaticNarrative.compose(epistemic)
      iex> narrative.coherence_score
      0.85

  """
  @spec compose(epistemic_structure(), keyword()) :: {:ok, narrative()} | {:error, term()}
  def compose(epistemic_structure, opts \\ []) do
    Composer.compose(epistemic_structure, opts)
  end

  @doc """
  Project a narrative forward in time.

  Creates temporal projections of narrative trajectories while maintaining
  stability bounds and detecting potential divergence points.

  ## Parameters

  - `narrative` - The source narrative to project
  - `timeline` - Target timeline specification:
    - `{:relative, duration}` - Relative time (e.g., `{:relative, {7, :days}}`)
    - `{:absolute, datetime}` - Absolute endpoint
    - `{:until_divergence, threshold}` - Project until divergence exceeds threshold
  - `opts` - Projection options:
    - `:confidence_decay` - How confidence decays over time (default: 0.95/step)
    - `:stability_threshold` - Minimum stability to continue (default: 0.3)
    - `:branch_on_divergence` - Create branches at divergence points (default: true)
    - `:max_branches` - Maximum projection branches (default: 3)

  ## Returns

  - `{:ok, projection}` - Projection with trajectories and stability analysis
  - `{:error, reason}` - Projection failed

  ## Examples

      iex> {:ok, projection} = PrismaticNarrative.project(narrative, {:relative, {30, :days}})
      iex> projection.stability
      0.72

  """
  @spec project(narrative(), timeline(), keyword()) :: {:ok, projection()} | {:error, term()}
  def project(narrative, timeline, opts \\ []) do
    Projector.project(narrative, timeline, opts)
  end

  @doc """
  Verify the internal coherence of a narrative.

  Performs comprehensive coherence checks including:
  - Logical consistency (no contradictions)
  - Temporal consistency (proper causal ordering)
  - Value alignment (consistent principles)
  - Epistemic grounding (traceable to sources)

  ## Parameters

  - `narrative` - The narrative to verify

  ## Returns

  - `{:ok, report}` - Coherence report with scores and findings
  - `{:error, reason}` - Verification failed

  ## Examples

      iex> {:ok, report} = PrismaticNarrative.verify_coherence(narrative)
      iex> report.overall_coherence
      0.91
      iex> report.issues
      []

  """
  @spec verify_coherence(narrative()) :: {:ok, coherence_report()} | {:error, term()}
  def verify_coherence(narrative) do
    Coherence.verify(narrative)
  end

  @doc """
  Transform epistemic output to narrative form.

  Converts various epistemic structure formats into narrative representations.
  Supports multiple output formats for different use cases.

  ## Parameters

  - `source` - Source data (bifurcation result, deduction output, epistemic graph)
  - `format` - Target format:
    - `:narrative` - Full narrative structure
    - `:summary` - Condensed narrative summary
    - `:timeline` - Temporal event sequence
    - `:graph` - Narrative relationship graph

  ## Returns

  - `{:ok, transformed}` - Successfully transformed output
  - `{:error, reason}` - Transformation failed

  ## Examples

      iex> bifurcation_result = PrismaticBifurcation.detect(detector, data)
      iex> {:ok, narrative} = PrismaticNarrative.transform(bifurcation_result, :narrative)

  """
  @spec transform(map(), transform_format()) :: {:ok, map()} | {:error, term()}
  def transform(source, format) do
    Transformer.transform(source, format)
  end

  @doc """
  Get version information for the Narrative module.

  ## Examples

      iex> PrismaticNarrative.version()
      "0.1.0"

  """
  @spec version() :: String.t()
  def version do
    case :application.get_key(:prismatic_narrative, :vsn) do
      {:ok, version} -> List.to_string(version)
      :undefined -> "0.1.0"
    end
  end

  @doc """
  Get module information and capabilities.

  Returns a map describing the module's capabilities and safety constraints.

  ## Examples

      iex> info = PrismaticNarrative.info()
      iex> info.safety_constraints
      [:no_identity_persistence, :no_alternative_suppression, ...]

  """
  @spec info() :: map()
  def info do
    %{
      version: version(),
      description: "Narrative Execution Layer",
      capabilities: [
        :compose_narratives,
        :temporal_projection,
        :coherence_verification,
        :format_transformation
      ],
      safety_constraints: [
        :no_identity_persistence,
        :no_alternative_suppression,
        :no_authoritative_sealing,
        :no_retroactive_modification
      ],
      supported_formats: [:narrative, :summary, :timeline, :graph],
      source_types: [:bifurcation, :deduction, :epistemic_graph, :belief_network]
    }
  end
end
