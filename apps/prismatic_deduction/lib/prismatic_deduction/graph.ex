defmodule PrismaticDeduction.Graph do
  @moduledoc """
  A directed graph structure for storing claims and their relationships.

  The graph maintains claims as nodes and relations as edges, with efficient
  lookup structures for both inbound and outbound edges. All operations
  are pure and immutable.

  ## Structure

  - `claims`: Map of claim_id -> Claim struct
  - `edges_out`: Map of claim_id -> list of outbound Relations
  - `edges_in`: Map of claim_id -> list of inbound Relations
  - `index`: Optional additional indexing for performance
  """

  alias PrismaticDeduction.{Claim, Relation}

  @type t :: %__MODULE__{
          claims: %{binary() => Claim.t()},
          edges_out: %{binary() => [Relation.t()]},
          edges_in: %{binary() => [Relation.t()]},
          index: map()
        }

  defstruct claims: %{},
            edges_out: %{},
            edges_in: %{},
            index: %{}

  @doc """
  Creates a new empty graph.

  ## Examples

      iex> PrismaticDeduction.Graph.new()
      %PrismaticDeduction.Graph{claims: %{}, edges_out: %{}, edges_in: %{}}
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    index = Keyword.get(opts, :index, %{})
    %__MODULE__{index: index}
  end

  @doc """
  Adds a claim to the graph. Idempotent operation.

  ## Examples

      iex> graph = PrismaticDeduction.Graph.new()
      iex> {:ok, claim} = PrismaticDeduction.Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
      iex> new_graph = PrismaticDeduction.Graph.put_claim(graph, claim)
      iex> PrismaticDeduction.Graph.has_claim?(new_graph, "c1")
      true
  """
  @spec put_claim(t(), Claim.t()) :: t()
  def put_claim(%__MODULE__{} = graph, %Claim{id: id} = claim) do
    claims = Map.put(graph.claims, id, claim)
    edges_out = Map.put_new(graph.edges_out, id, [])
    edges_in = Map.put_new(graph.edges_in, id, [])

    %{graph | claims: claims, edges_out: edges_out, edges_in: edges_in}
  end

  @doc """
  Adds a relation to the graph.

  Both claims referenced by the relation must exist in the graph.
  """
  @spec put_relation(t(), Relation.t()) :: {:ok, t()} | {:error, atom()}
  def put_relation(%__MODULE__{} = graph, %Relation{from_id: from_id, to_id: to_id} = relation) do
    with :ok <- validate_claim_exists(graph, from_id),
         :ok <- validate_claim_exists(graph, to_id) do
      edges_out = Map.update(graph.edges_out, from_id, [relation], &[relation | &1])
      edges_in = Map.update(graph.edges_in, to_id, [relation], &[relation | &1])

      # Add symmetric relation for contradicts
      {edges_out, edges_in} =
        if Relation.symmetric?(relation.type) do
          inverse = Relation.inverse(relation)
          edges_out = Map.update(edges_out, to_id, [inverse], &[inverse | &1])
          edges_in = Map.update(edges_in, from_id, [inverse], &[inverse | &1])
          {edges_out, edges_in}
        else
          {edges_out, edges_in}
        end

      new_graph = %{graph | edges_out: edges_out, edges_in: edges_in}
      {:ok, new_graph}
    end
  end

  @doc """
  Retrieves a claim by ID.
  """
  @spec get_claim(t(), binary()) :: {:ok, Claim.t()} | {:error, :not_found}
  def get_claim(%__MODULE__{claims: claims}, id) do
    case Map.get(claims, id) do
      nil -> {:error, :not_found}
      claim -> {:ok, claim}
    end
  end

  @doc """
  Checks if a claim exists in the graph.
  """
  @spec has_claim?(t(), binary()) :: boolean()
  def has_claim?(%__MODULE__{claims: claims}, id) do
    Map.has_key?(claims, id)
  end

  @doc """
  Returns all claims in the graph.
  """
  @spec all_claims(t()) :: [Claim.t()]
  def all_claims(%__MODULE__{claims: claims}) do
    Map.values(claims)
  end

  @doc """
  Returns all relations in the graph.
  """
  @spec all_relations(t()) :: [Relation.t()]
  def all_relations(%__MODULE__{edges_out: edges_out}) do
    edges_out
    |> Map.values()
    |> List.flatten()
    |> Enum.uniq()
  end

  @doc """
  Returns outbound neighbors (claims that this claim relates to).
  """
  @spec outbound_neighbors(t(), binary()) :: [Relation.t()]
  def outbound_neighbors(%__MODULE__{edges_out: edges_out}, id) do
    Map.get(edges_out, id, [])
  end

  @doc """
  Returns inbound neighbors (claims that relate to this claim).
  """
  @spec inbound_neighbors(t(), binary()) :: [Relation.t()]
  def inbound_neighbors(%__MODULE__{edges_in: edges_in}, id) do
    Map.get(edges_in, id, [])
  end

  @doc """
  Returns all neighbors (both inbound and outbound).
  """
  @spec neighbors(t(), binary()) :: %{inbound: [Relation.t()], outbound: [Relation.t()]}
  def neighbors(%__MODULE__{} = graph, id) do
    %{
      inbound: inbound_neighbors(graph, id),
      outbound: outbound_neighbors(graph, id)
    }
  end

  @doc """
  Returns the number of claims in the graph.
  """
  @spec claim_count(t()) :: non_neg_integer()
  def claim_count(%__MODULE__{claims: claims}) do
    map_size(claims)
  end

  @doc """
  Returns the number of relations in the graph.
  """
  @spec relation_count(t()) :: non_neg_integer()
  def relation_count(%__MODULE__{} = graph) do
    length(all_relations(graph))
  end

  # Validates that a claim exists in the graph.
  @spec validate_claim_exists(t(), binary()) :: :ok | {:error, :claim_not_found}
  defp validate_claim_exists(%__MODULE__{} = graph, id) do
    if has_claim?(graph, id) do
      :ok
    else
      {:error, :claim_not_found}
    end
  end

  @doc """
  Filters claims by a predicate function.
  """
  @spec filter_claims(t(), (Claim.t() -> boolean())) :: [Claim.t()]
  def filter_claims(%__MODULE__{claims: claims}, predicate) do
    claims
    |> Map.values()
    |> Enum.filter(predicate)
  end

  @doc """
  Filters relations by a predicate function.
  """
  @spec filter_relations(t(), (Relation.t() -> boolean())) :: [Relation.t()]
  def filter_relations(%__MODULE__{} = graph, predicate) do
    graph
    |> all_relations()
    |> Enum.filter(predicate)
  end

  @doc """
  Finds claims with a specific predicate.
  """
  @spec claims_with_predicate(t(), atom() | binary()) :: [Claim.t()]
  def claims_with_predicate(%__MODULE__{} = graph, predicate) do
    filter_claims(graph, fn claim -> claim.predicate == predicate end)
  end

  @doc """
  Finds relations of a specific type.
  """
  @spec relations_of_type(t(), Relation.relation_type()) :: [Relation.t()]
  def relations_of_type(%__MODULE__{} = graph, type) do
    filter_relations(graph, fn relation -> relation.type == type end)
  end
end
