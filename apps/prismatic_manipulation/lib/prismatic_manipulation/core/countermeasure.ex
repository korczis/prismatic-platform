defmodule PrismaticManipulation.Core.Countermeasure do
  @moduledoc """
  Countermeasure definition for manipulation techniques.

  A countermeasure provides guidance on how to defend against
  or mitigate a specific manipulation technique.
  """

  @type effectiveness :: :low | :medium | :high | :very_high

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          effectiveness: effectiveness(),
          implementation: String.t(),
          examples: [String.t()],
          technique_ids: [String.t()]
        }

  defstruct [:id, :name, :description, :effectiveness, :implementation, examples: [], technique_ids: []]

  @doc """
  Create a new countermeasure.
  """
  @spec new(keyword()) :: t()
  def new(attrs) do
    struct!(__MODULE__, attrs)
  end
end

defmodule PrismaticManipulation.Core.Countermeasures do
  @moduledoc """
  Countermeasure library for manipulation techniques.
  """

  alias PrismaticManipulation.Core.{Countermeasure, Technique}

  @countermeasures [
    %Countermeasure{
      id: "cm_pause_reflect",
      name: "Pause and Reflect",
      description: "Take time before making decisions, especially under pressure",
      effectiveness: :high,
      implementation: "When feeling pressured, pause for 24 hours before any commitment",
      examples: ["Urgent sales pressure", "Time-limited offers"],
      technique_ids: ["emotional.urgency", "emotional.fear", "cognitive.scarcity"]
    },
    %Countermeasure{
      id: "cm_verify_claims",
      name: "Verify Claims Independently",
      description: "Check facts through multiple independent sources",
      effectiveness: :very_high,
      implementation: "Cross-reference any claim with at least 2-3 independent sources",
      examples: ["Statistics", "Expert quotes", "News claims"],
      technique_ids: ["informational.disinformation", "informational.misinformation", "emotional.authority"]
    },
    %Countermeasure{
      id: "cm_question_source",
      name: "Question the Source",
      description: "Consider the motivations and credibility of information sources",
      effectiveness: :high,
      implementation: "Ask: Who benefits? What's their track record? What might they be hiding?",
      examples: ["Anonymous claims", "Sponsored content"],
      technique_ids: ["informational.propaganda", "social.consensus"]
    },
    %Countermeasure{
      id: "cm_diverse_perspectives",
      name: "Seek Diverse Perspectives",
      description: "Actively seek out opposing viewpoints",
      effectiveness: :high,
      implementation: "Deliberately read sources that challenge your existing beliefs",
      examples: ["Echo chambers", "Filter bubbles"],
      technique_ids: ["social.isolation", "social.polarization", "cognitive.confirmation"]
    },
    %Countermeasure{
      id: "cm_emotional_awareness",
      name: "Emotional Awareness",
      description: "Recognize when emotions are being targeted",
      effectiveness: :medium,
      implementation: "When feeling strong emotions about content, pause and analyze why",
      examples: ["Outrage-inducing content", "Fear appeals"],
      technique_ids: ["emotional.fear", "emotional.guilt", "social.polarization"]
    }
  ]

  @doc """
  Get countermeasures for a technique.
  """
  @spec for_technique(Technique.t() | String.t()) :: [Countermeasure.t()]
  def for_technique(%Technique{id: id}), do: for_technique(id)

  def for_technique(technique_id) when is_binary(technique_id) do
    Enum.filter(@countermeasures, fn cm ->
      technique_id in cm.technique_ids
    end)
  end

  @doc """
  List all countermeasures.
  """
  @spec all() :: [Countermeasure.t()]
  def all, do: @countermeasures

  @doc """
  Get a countermeasure by ID.
  """
  @spec get(String.t()) :: {:ok, Countermeasure.t()} | {:error, :not_found}
  def get(id) do
    case Enum.find(@countermeasures, &(&1.id == id)) do
      nil -> {:error, :not_found}
      cm -> {:ok, cm}
    end
  end
end
