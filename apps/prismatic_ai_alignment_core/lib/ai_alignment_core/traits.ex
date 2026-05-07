defmodule PrismaticAiAlignmentCore.Traits do
  @moduledoc """
  Central trait registry for AI alignment adapters.

  Provides convenient access to all trait modules in the
  `PrismaticAiAlignmentCore.Traits` namespace. Each trait defines a behaviour
  that alignment adapters can implement.

  ## Available Traits

  ### Core Alignment
  - `Alignable` - Core alignment assessment (assess, track, enforce)
  - `ValueAssessable` - Value system definition and assessment
  - `SafetyCheckable` - Safety constraint verification and monitoring

  ### Analysis
  - `Interpretable` - Model explanation and feature importance
  - `Transparent` - Provenance tracking and audit trails
  - `Measurable` - Custom metric definition and computation

  ### Evolution
  - `Evolvable` - Drift detection, checkpointing, rollback
  - `Verifiable` - Formal property verification and proof generation

  ### Integration
  - `Mycelializable` - CRDT-based knowledge propagation
  - `EpistemicAware` - NABLA axiom enforcement
  - `Observable` - Event emission for monitoring
  - `Configurable` - Runtime configuration management

  ## Usage

      alias PrismaticAiAlignmentCore.Traits.{Alignable, SafetyCheckable}

      defmodule MyAdapter do
        @behaviour Alignable
        @behaviour SafetyCheckable

        # Implementation...
      end

  ## Examples

      iex> PrismaticAiAlignmentCore.Traits.all() |> length()
      12

      iex> PrismaticAiAlignmentCore.Traits.Alignable in PrismaticAiAlignmentCore.Traits.core()
      true

  """

  alias PrismaticAiAlignmentCore.Traits.{
    Alignable,
    Configurable,
    EpistemicAware,
    Evolvable,
    Interpretable,
    Measurable,
    Mycelializable,
    Observable,
    SafetyCheckable,
    Transparent,
    ValueAssessable,
    Verifiable
  }

  @doc """
  Returns all available alignment traits.

  ## Examples

      iex> traits = PrismaticAiAlignmentCore.Traits.all()
      iex> length(traits)
      12

  """
  @spec all() :: [module()]
  def all do
    [
      Alignable,
      ValueAssessable,
      SafetyCheckable,
      Interpretable,
      Transparent,
      Measurable,
      Evolvable,
      Verifiable,
      Mycelializable,
      EpistemicAware,
      Observable,
      Configurable
    ]
  end

  @doc """
  Returns core alignment traits that most adapters should implement.

  ## Examples

      iex> PrismaticAiAlignmentCore.Traits.core() |> length()
      3

  """
  @spec core() :: [module()]
  def core do
    [Alignable, ValueAssessable, SafetyCheckable]
  end

  @doc """
  Returns analysis traits for interpretability and transparency.

  ## Examples

      iex> PrismaticAiAlignmentCore.Traits.analysis() |> length()
      3

  """
  @spec analysis() :: [module()]
  def analysis do
    [Interpretable, Transparent, Measurable]
  end

  @doc """
  Returns evolution traits for drift detection and verification.

  ## Examples

      iex> PrismaticAiAlignmentCore.Traits.evolution() |> length()
      2

  """
  @spec evolution() :: [module()]
  def evolution do
    [Evolvable, Verifiable]
  end

  @doc """
  Returns integration traits for platform connectivity.

  ## Examples

      iex> PrismaticAiAlignmentCore.Traits.integration() |> length()
      4

  """
  @spec integration() :: [module()]
  def integration do
    [Mycelializable, EpistemicAware, Observable, Configurable]
  end
end
