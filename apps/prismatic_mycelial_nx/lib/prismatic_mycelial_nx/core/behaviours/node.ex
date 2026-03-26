defmodule PrismaticMycelialNx.Core.Behaviours.Node do
  @moduledoc """
  Behaviour for graph nodes in the dependency system.

  Nodes represent computational units that can have dependencies
  and produce outputs that other nodes consume.

  ## Required Callbacks

  - `id/1` - Unique node identifier
  - `compute/2` - Execute node computation
  - `dependencies/1` - List of dependency node IDs

  ## Optional Callbacks

  - `validate/1` - Validate node configuration
  - `serialize/1` - Serialize for persistence
  - `deserialize/1` - Deserialize from storage

  ## Example Implementation

      defmodule MyApp.ComputeNode do
        use PrismaticMycelialNx.Core.Behaviours.Node

        defstruct [:id, :function, :deps, :metadata]

        @impl true
        def id(%__MODULE__{id: id}), do: id

        @impl true
        def compute(%__MODULE__{function: func}, inputs) do
          try do
            {:ok, func.(inputs)}
          rescue
            e -> {:error, Exception.message(e)}
          end
        end

        @impl true
        def dependencies(%__MODULE__{deps: deps}), do: deps
      end

  ## Flow Integration

      nodes
      |> Flow.from_enumerable()
      |> Flow.map(fn node ->
           inputs = gather_inputs(node)
           MyApp.ComputeNode.compute(node, inputs)
         end)
  """

  @type t :: struct()
  @type node_id :: term()
  @type inputs :: %{node_id() => term()}
  @type compute_result :: {:ok, term()} | {:error, term()}

  @doc """
  Returns the unique identifier for this node.

  ## Examples

      iex> MyNode.id(%MyNode{id: "node-123"})
      "node-123"
  """
  @callback id(t()) :: node_id()

  @doc """
  Executes the node's computation with given inputs.

  ## Parameters

  - `node` - The node to execute
  - `inputs` - Map of dependency_id => result

  ## Returns

  - `{:ok, result}` on success
  - `{:error, reason}` on failure

  ## Examples

      iex> MyNode.compute(node, %{"dep-1" => 10, "dep-2" => 20})
      {:ok, 30}
  """
  @callback compute(t(), inputs()) :: compute_result()

  @doc """
  Returns list of dependency node IDs.

  ## Examples

      iex> MyNode.dependencies(%MyNode{deps: ["a", "b"]})
      ["a", "b"]
  """
  @callback dependencies(t()) :: [node_id()]

  @doc """
  Validates node configuration.

  ## Returns

  - `:ok` if valid
  - `{:error, errors}` with list of validation errors
  """
  @callback validate(t()) :: :ok | {:error, [term()]}

  @doc """
  Serializes node for persistence.

  ## Returns

  Binary representation of the node.
  """
  @callback serialize(t()) :: binary()

  @doc """
  Deserializes node from storage.

  ## Returns

  - `{:ok, node}` on success
  - `{:error, reason}` on failure
  """
  @callback deserialize(binary()) :: {:ok, t()} | {:error, term()}

  @optional_callbacks [validate: 1, serialize: 1, deserialize: 1]

  @doc """
  Injects default implementations when used.

  ## Options

  - None currently supported

  ## Example

      use PrismaticMycelialNx.Core.Behaviours.Node
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMycelialNx.Core.Behaviours.Node

      @impl true
      def validate(_node), do: :ok

      @impl true
      def serialize(node), do: :erlang.term_to_binary(node)

      @impl true
      def deserialize(binary) do
        {:ok, :erlang.binary_to_term(binary, [:safe])}
      rescue
        _ -> {:error, :invalid_binary}
      end

      defoverridable validate: 1, serialize: 1, deserialize: 1
    end
  end
end
