defmodule PrismaticDeduction.Logic.Modal do
  @moduledoc """
  Modal logic operators for enhanced logical reasoning.

  This module implements modal logic extensions for the Prismatic Deduction Engine,
  providing operators for necessity, possibility, and related modalities.

  ## Modal Operators

  - **Necessity** (Box/[]): A proposition that must be true in all accessible worlds
  - **Possibility** (Diamond/<>): A proposition that could be true in some accessible world
  - **Knowledge** (K): An agent knows a proposition
  - **Belief** (B): An agent believes a proposition

  ## Kripke Semantics

  Modal claims are evaluated using Kripke frame semantics:
  - Worlds: Different states or scenarios
  - Accessibility: Relations between worlds
  - Valuation: Truth values in each world

  ## Example

      iex> claim = PrismaticDeduction.Claim.new!(%{id: "c1", subject: :x, predicate: :positive, object: true})
      iex> modal = PrismaticDeduction.Logic.Modal.necessarily(claim)
      iex> modal.modality_type
      :necessity
  """

  alias PrismaticDeduction.Claim

  @type modality_type ::
          :necessity | :possibility | :knowledge | :belief | :obligation | :permission

  @type modal_claim :: %{
          base_claim: Claim.t(),
          modality_type: modality_type(),
          agent: term() | nil,
          world: term(),
          strength: float()
        }

  @type kripke_frame :: %{
          worlds: MapSet.t(),
          accessibility: %{term() => MapSet.t()},
          valuation: %{{term(), String.t()} => boolean()}
        }

  @doc """
  Creates a necessity modal claim (Box operator).

  Necessarily P: P is true in all accessible worlds.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :x, predicate: :value, object: 5})
      iex> modal = PrismaticDeduction.Logic.Modal.necessarily(claim)
      iex> modal.modality_type
      :necessity
  """
  @spec necessarily(Claim.t(), keyword()) :: modal_claim()
  def necessarily(%Claim{} = claim, opts \\ []) do
    world = Keyword.get(opts, :world, :actual)
    strength = Keyword.get(opts, :strength, 1.0)

    %{
      base_claim: claim,
      modality_type: :necessity,
      agent: nil,
      world: world,
      strength: strength
    }
  end

  @doc """
  Creates a possibility modal claim (Diamond operator).

  Possibly P: P is true in at least one accessible world.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :x, predicate: :value, object: 5})
      iex> modal = PrismaticDeduction.Logic.Modal.possibly(claim)
      iex> modal.modality_type
      :possibility
  """
  @spec possibly(Claim.t(), keyword()) :: modal_claim()
  def possibly(%Claim{} = claim, opts \\ []) do
    world = Keyword.get(opts, :world, :actual)
    strength = Keyword.get(opts, :strength, 1.0)

    %{
      base_claim: claim,
      modality_type: :possibility,
      agent: nil,
      world: world,
      strength: strength
    }
  end

  @doc """
  Creates a knowledge modal claim (K operator).

  Agent a knows P: In all worlds compatible with a's knowledge, P is true.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :x, predicate: :value, object: 5})
      iex> modal = PrismaticDeduction.Logic.Modal.knows(:agent_1, claim)
      iex> modal.modality_type
      :knowledge
      iex> modal.agent
      :agent_1
  """
  @spec knows(term(), Claim.t(), keyword()) :: modal_claim()
  def knows(agent, %Claim{} = claim, opts \\ []) do
    world = Keyword.get(opts, :world, :actual)
    strength = Keyword.get(opts, :strength, 1.0)

    %{
      base_claim: claim,
      modality_type: :knowledge,
      agent: agent,
      world: world,
      strength: strength
    }
  end

  @doc """
  Creates a belief modal claim (B operator).

  Agent a believes P: In all worlds compatible with a's beliefs, P is true.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :x, predicate: :value, object: 5})
      iex> modal = PrismaticDeduction.Logic.Modal.believes(:agent_1, claim)
      iex> modal.modality_type
      :belief
  """
  @spec believes(term(), Claim.t(), keyword()) :: modal_claim()
  def believes(agent, %Claim{} = claim, opts \\ []) do
    world = Keyword.get(opts, :world, :actual)
    strength = Keyword.get(opts, :strength, 1.0)

    %{
      base_claim: claim,
      modality_type: :belief,
      agent: agent,
      world: world,
      strength: strength
    }
  end

  @doc """
  Creates a deontic obligation claim (O operator).

  Obligatory P: P ought to be true.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :action, predicate: :required, object: true})
      iex> modal = PrismaticDeduction.Logic.Modal.obligatory(claim)
      iex> modal.modality_type
      :obligation
  """
  @spec obligatory(Claim.t(), keyword()) :: modal_claim()
  def obligatory(%Claim{} = claim, opts \\ []) do
    world = Keyword.get(opts, :world, :actual)
    strength = Keyword.get(opts, :strength, 1.0)

    %{
      base_claim: claim,
      modality_type: :obligation,
      agent: nil,
      world: world,
      strength: strength
    }
  end

  @doc """
  Creates a deontic permission claim (P operator).

  Permitted P: P is allowed to be true.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :action, predicate: :allowed, object: true})
      iex> modal = PrismaticDeduction.Logic.Modal.permitted(claim)
      iex> modal.modality_type
      :permission
  """
  @spec permitted(Claim.t(), keyword()) :: modal_claim()
  def permitted(%Claim{} = claim, opts \\ []) do
    world = Keyword.get(opts, :world, :actual)
    strength = Keyword.get(opts, :strength, 1.0)

    %{
      base_claim: claim,
      modality_type: :permission,
      agent: nil,
      world: world,
      strength: strength
    }
  end

  @doc """
  Creates an empty Kripke frame.

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> MapSet.size(frame.worlds)
      0
  """
  @spec new_kripke_frame() :: kripke_frame()
  def new_kripke_frame do
    %{
      worlds: MapSet.new(),
      accessibility: %{},
      valuation: %{}
    }
  end

  @doc """
  Adds a world to a Kripke frame.

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> frame = PrismaticDeduction.Logic.Modal.add_world(frame, :w1)
      iex> MapSet.member?(frame.worlds, :w1)
      true
  """
  @spec add_world(kripke_frame(), term()) :: kripke_frame()
  def add_world(frame, world) do
    %{frame | worlds: MapSet.put(frame.worlds, world)}
  end

  @doc """
  Adds an accessibility relation between worlds.

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> frame = frame |> PrismaticDeduction.Logic.Modal.add_world(:w1) |> PrismaticDeduction.Logic.Modal.add_world(:w2)
      iex> frame = PrismaticDeduction.Logic.Modal.add_accessibility(frame, :w1, :w2)
      iex> PrismaticDeduction.Logic.Modal.accessible?(frame, :w1, :w2)
      true
  """
  @spec add_accessibility(kripke_frame(), term(), term()) :: kripke_frame()
  def add_accessibility(frame, from_world, to_world) do
    current = Map.get(frame.accessibility, from_world, MapSet.new())
    updated = MapSet.put(current, to_world)
    %{frame | accessibility: Map.put(frame.accessibility, from_world, updated)}
  end

  @doc """
  Checks if one world is accessible from another.

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> PrismaticDeduction.Logic.Modal.accessible?(frame, :w1, :w2)
      false
  """
  @spec accessible?(kripke_frame(), term(), term()) :: boolean()
  def accessible?(frame, from_world, to_world) do
    frame.accessibility
    |> Map.get(from_world, MapSet.new())
    |> MapSet.member?(to_world)
  end

  @doc """
  Sets the truth value of a claim in a specific world.

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame() |> PrismaticDeduction.Logic.Modal.add_world(:w1)
      iex> frame = PrismaticDeduction.Logic.Modal.set_valuation(frame, :w1, "c1", true)
      iex> PrismaticDeduction.Logic.Modal.get_valuation(frame, :w1, "c1")
      true
  """
  @spec set_valuation(kripke_frame(), term(), String.t(), boolean()) :: kripke_frame()
  def set_valuation(frame, world, claim_id, value) do
    %{frame | valuation: Map.put(frame.valuation, {world, claim_id}, value)}
  end

  @doc """
  Gets the truth value of a claim in a specific world.

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> PrismaticDeduction.Logic.Modal.get_valuation(frame, :w1, "c1")
      nil
  """
  @spec get_valuation(kripke_frame(), term(), String.t()) :: boolean() | nil
  def get_valuation(frame, world, claim_id) do
    Map.get(frame.valuation, {world, claim_id})
  end

  @doc """
  Evaluates a modal claim in a Kripke frame.

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> frame = frame |> PrismaticDeduction.Logic.Modal.add_world(:w1) |> PrismaticDeduction.Logic.Modal.add_world(:w2)
      iex> frame = PrismaticDeduction.Logic.Modal.add_accessibility(frame, :w1, :w2)
      iex> frame = PrismaticDeduction.Logic.Modal.set_valuation(frame, :w2, "c1", true)
      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :x, predicate: :p, object: :o})
      iex> modal = PrismaticDeduction.Logic.Modal.possibly(claim, world: :w1)
      iex> PrismaticDeduction.Logic.Modal.evaluate(modal, frame)
      true
  """
  @spec evaluate(modal_claim(), kripke_frame()) :: boolean() | nil
  def evaluate(%{modality_type: :necessity, base_claim: claim, world: world}, frame) do
    accessible_worlds = Map.get(frame.accessibility, world, MapSet.new())

    if MapSet.size(accessible_worlds) == 0 do
      # Vacuously true if no accessible worlds
      true
    else
      Enum.all?(accessible_worlds, fn w ->
        get_valuation(frame, w, claim.id) == true
      end)
    end
  end

  def evaluate(%{modality_type: :possibility, base_claim: claim, world: world}, frame) do
    accessible_worlds = Map.get(frame.accessibility, world, MapSet.new())

    if MapSet.size(accessible_worlds) == 0 do
      # False if no accessible worlds
      false
    else
      Enum.any?(accessible_worlds, fn w ->
        get_valuation(frame, w, claim.id) == true
      end)
    end
  end

  def evaluate(%{modality_type: type, base_claim: claim, world: world}, frame)
      when type in [:knowledge, :belief] do
    # Knowledge and belief work like necessity for the agent's epistemic state
    accessible_worlds = Map.get(frame.accessibility, world, MapSet.new())

    if MapSet.size(accessible_worlds) == 0 do
      true
    else
      Enum.all?(accessible_worlds, fn w ->
        get_valuation(frame, w, claim.id) == true
      end)
    end
  end

  def evaluate(_, _), do: nil

  @doc """
  Checks modal logic axioms for a frame.

  Supported axiom schemas:
  - T (reflexivity): []P -> P
  - 4 (transitivity): []P -> [][]P
  - B (symmetry): P -> []<>P
  - D (seriality): []P -> <>P

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> frame = frame |> PrismaticDeduction.Logic.Modal.add_world(:w1)
      iex> frame = PrismaticDeduction.Logic.Modal.add_accessibility(frame, :w1, :w1)
      iex> PrismaticDeduction.Logic.Modal.satisfies_axiom?(frame, :T)
      true
  """
  @spec satisfies_axiom?(kripke_frame(), atom()) :: boolean()
  def satisfies_axiom?(frame, :T) do
    # Reflexivity: every world is accessible from itself
    Enum.all?(frame.worlds, fn w ->
      accessible?(frame, w, w)
    end)
  end

  def satisfies_axiom?(frame, :D) do
    # Seriality: every world has at least one accessible world
    Enum.all?(frame.worlds, fn w ->
      accessible_worlds = Map.get(frame.accessibility, w, MapSet.new())
      MapSet.size(accessible_worlds) > 0
    end)
  end

  def satisfies_axiom?(frame, :"4") do
    # Transitivity: if w1->w2 and w2->w3, then w1->w3
    Enum.all?(frame.worlds, fn w1 ->
      accessible_from_w1 = Map.get(frame.accessibility, w1, MapSet.new())

      Enum.all?(accessible_from_w1, fn w2 ->
        accessible_from_w2 = Map.get(frame.accessibility, w2, MapSet.new())

        Enum.all?(accessible_from_w2, fn w3 ->
          accessible?(frame, w1, w3)
        end)
      end)
    end)
  end

  def satisfies_axiom?(frame, :B) do
    # Symmetry: if w1->w2, then w2->w1
    Enum.all?(frame.worlds, fn w1 ->
      accessible_from_w1 = Map.get(frame.accessibility, w1, MapSet.new())

      Enum.all?(accessible_from_w1, fn w2 ->
        accessible?(frame, w2, w1)
      end)
    end)
  end

  def satisfies_axiom?(_, _), do: false

  @doc """
  Determines the modal logic system based on frame properties.

  Returns the name of the strongest modal system the frame supports:
  - K: Basic modal logic
  - T: K + reflexivity
  - S4: T + transitivity
  - S5: S4 + symmetry (equivalence relation)
  - D: K + seriality (deontic logic)

  ## Examples

      iex> frame = PrismaticDeduction.Logic.Modal.new_kripke_frame()
      iex> PrismaticDeduction.Logic.Modal.classify_frame(frame)
      :K
  """
  @spec classify_frame(kripke_frame()) :: atom()
  def classify_frame(frame) do
    t = satisfies_axiom?(frame, :T)
    four = satisfies_axiom?(frame, :"4")
    b = satisfies_axiom?(frame, :B)
    d = satisfies_axiom?(frame, :D)

    cond do
      t and four and b -> :S5
      t and four -> :S4
      t -> :T
      d -> :D
      true -> :K
    end
  end

  @doc """
  Converts a modal claim to a standard claim with modal metadata.

  ## Examples

      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :x, predicate: :p, object: :o})
      iex> modal = PrismaticDeduction.Logic.Modal.necessarily(claim)
      iex> {:ok, converted} = PrismaticDeduction.Logic.Modal.to_claim(modal)
      iex> converted.meta[:modal_type]
      :necessity
  """
  @spec to_claim(modal_claim()) :: {:ok, Claim.t()} | {:error, term()}
  def to_claim(%{
        base_claim: claim,
        modality_type: type,
        agent: agent,
        world: world,
        strength: strength
      }) do
    modal_meta = %{
      modal_type: type,
      modal_agent: agent,
      modal_world: world,
      modal_strength: strength
    }

    updated_meta = Map.merge(claim.meta, modal_meta)
    {:ok, %{claim | meta: updated_meta}}
  end
end
