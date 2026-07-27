defmodule Prismatic.Evidence.Reference.EdgeType do
  @moduledoc """
  Typed relationship registry for the platform reference graph.

  A reference edge type is never an arbitrary string. Every type registered
  here declares its inverse, cycle policy and transitivity so the resolver
  can enforce the core invariant: every valid edge resolves in both
  directions, and hierarchical edges cannot form cycles.

  Outgoing canonical edges are authored once (`Reference.Edge.create/1`);
  the inverse is derived deterministically from this registry — never
  hand-authored, so it can't drift out of sync with its forward edge.
  """

  @type cycle_policy :: :forbidden | :detect | :allowed
  @type t :: %__MODULE__{
          type: atom(),
          inverse: atom(),
          cycle_policy: cycle_policy(),
          transitive?: boolean(),
          hierarchical?: boolean(),
          description: String.t()
        }

  @enforce_keys [:type, :inverse, :cycle_policy, :transitive?, :hierarchical?, :description]
  defstruct [:type, :inverse, :cycle_policy, :transitive?, :hierarchical?, :description]

  @registry [
    %{
      type: :parent_of,
      inverse: :child_of,
      cycle_policy: :forbidden,
      transitive?: false,
      hierarchical?: true,
      description: "Strict hierarchy — a node may not be its own ancestor."
    },
    %{
      type: :contains,
      inverse: :contained_by,
      cycle_policy: :forbidden,
      transitive?: true,
      hierarchical?: true,
      description: "Structural containment (section within document, module within app)."
    },
    %{
      type: :references,
      inverse: :referenced_by,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "Generic reference; A mentions/points at B."
    },
    %{
      type: :cites,
      inverse: :cited_by,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "A cites B as a source of a claim."
    },
    %{
      type: :depends_on,
      inverse: :dependency_of,
      cycle_policy: :detect,
      transitive?: true,
      hierarchical?: false,
      description: "Build/runtime dependency; cycles are a real defect to surface, not forbid."
    },
    %{
      type: :implements,
      inverse: :implemented_by,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "A (code) implements B (spec/decision/policy)."
    },
    %{
      type: :tests,
      inverse: :tested_by,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "A (test) exercises B (code/behavior)."
    },
    %{
      type: :documents,
      inverse: :documented_by,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "A (doc) explains B."
    },
    %{
      type: :routes_to,
      inverse: :routed_from,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "A (route/link) navigates to B."
    },
    %{
      type: :supersedes,
      inverse: :superseded_by,
      cycle_policy: :forbidden,
      transitive?: false,
      hierarchical?: false,
      description: "A replaces B; B's status should move to :superseded."
    },
    %{
      type: :derived_from,
      inverse: :source_of,
      cycle_policy: :forbidden,
      transitive?: false,
      hierarchical?: false,
      description: "A was generated/extracted from B."
    },
    %{
      type: :evidence_for,
      inverse: :supported_by,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "A is evidence supporting claim B."
    },
    %{
      type: :contradicts,
      inverse: :contradicted_by,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "A conflicts with B; both directions carry the same meaning."
    },
    %{
      type: :related_to,
      inverse: :related_to,
      cycle_policy: :allowed,
      transitive?: false,
      hierarchical?: false,
      description: "Symmetric, untyped-strength relation. Self-inverse."
    },
    %{
      type: :alias_of,
      inverse: :has_alias,
      cycle_policy: :forbidden,
      transitive?: false,
      hierarchical?: false,
      description: "A is an alias identity for canonical node B."
    },
    %{
      type: :redirects_to,
      inverse: :redirected_from,
      cycle_policy: :forbidden,
      transitive?: false,
      hierarchical?: false,
      description: "A route/page permanently redirects to B."
    }
  ]

  # Kept as plain maps, not pre-built %EdgeType{} structs: constructing a
  # struct of the module currently being compiled, inside that same
  # module's attribute evaluation, fails at compile time (the struct isn't
  # defined yet from the compiler's point of view). `get/1` builds the
  # struct lazily at call time instead, once the module is fully compiled.
  @by_type Map.new(@registry, fn m -> {m.type, m} end)
  @all_types Map.keys(@by_type)
  @all_relationship_atoms Enum.uniq(Enum.flat_map(@registry, fn m -> [m.type, m.inverse] end))
  @inverse_map Enum.reduce(@registry, %{}, fn m, acc ->
                 acc |> Map.put(m.type, m.inverse) |> Map.put(m.inverse, m.type)
               end)

  @doc """
  Forward-authorable edge type atoms — the values `Reference.Edge.create/1`
  accepts for `edge_type`. Edges are authored once, in the forward
  direction only (see `Reference.Edge` moduledoc), so this deliberately
  excludes inverse-only atoms like `:child_of` or `:cited_by` — those are
  never a valid `edge_type` to author with, only ever a derived
  `inverse_edge_type` value. See `all_relationship_atoms/0` for the full
  vocabulary including inverses.
  """
  @spec all_types() :: [atom()]
  def all_types, do: @all_types

  @doc """
  Every relationship atom appearing anywhere in the registry, forward or
  inverse (e.g. both `:cites` and `:cited_by`). This is the value set
  `EdgeSchema.inverse_edge_type` is constrained to — narrower
  `all_types/0` would reject every derived inverse at insert time, since
  an inverse atom is never itself a `type:` key in the registry.
  """
  @spec all_relationship_atoms() :: [atom()]
  def all_relationship_atoms, do: @all_relationship_atoms

  @doc """
  Safely parses a user-supplied string (CLI flag, JSON payload, form
  input) into a registered forward-authorable edge type atom, or `nil` if
  it doesn't match one. Deliberately does NOT use
  `String.to_existing_atom/1` — that raises whenever the target atom
  hasn't been interned into the VM's atom table yet, which depends on
  unrelated module-load ordering (e.g. a freshly started `mix refs.*`
  process where nothing has referenced this module's atoms yet), not on
  whether the type is actually registered. Comparing against
  `all_types/0`'s already-loaded atoms (via `Atom.to_string/1`) sidesteps
  that entirely, and this call itself guarantees `all_types/0`'s atoms
  are loaded from here on.
  """
  @spec from_string(String.t()) :: atom() | nil
  def from_string(s) when is_binary(s) do
    Enum.find(all_types(), fn t -> Atom.to_string(t) == s end)
  end

  @doc "Look up the full type definition. Returns `nil` for an unregistered type."
  @spec get(atom()) :: t() | nil
  def get(type) when is_atom(type) do
    case Map.get(@by_type, type) do
      nil -> nil
      m -> struct(__MODULE__, m)
    end
  end

  @doc """
  The inverse of any registered relationship atom — forward or inverse.
  Bidirectional by construction (`inverse(:cites) == :cited_by` and
  `inverse(:cited_by) == :cites`), so `inverse(inverse(x)) == x` holds for
  every registered atom, not just forward-authorable ones. Raises
  `ArgumentError` for an atom that appears nowhere in the registry — there
  is no safe default to fall back to for a name that was never registered.
  """
  @spec inverse(atom()) :: atom()
  def inverse(type) do
    case Map.fetch(@inverse_map, type) do
      {:ok, inverse} -> inverse
      :error -> raise ArgumentError, "unregistered edge type: #{inspect(type)}"
    end
  end

  @spec valid_type?(atom()) :: boolean()
  def valid_type?(type), do: Map.has_key?(@by_type, type)

  @spec cycle_policy(atom()) :: cycle_policy() | nil
  def cycle_policy(type), do: get(type) && get(type).cycle_policy

  @spec hierarchical?(atom()) :: boolean()
  def hierarchical?(type), do: match?(%__MODULE__{hierarchical?: true}, get(type))
end
