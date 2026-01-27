defprotocol PrismaticMycelialNx.Core.Protocols.Inspectable do
  @moduledoc """
  Protocol for runtime introspection.

  Provides standardized introspection capabilities for entities,
  enabling runtime validation, capability discovery, and debugging.

  ## Usage

      defimpl PrismaticMycelialNx.Core.Protocols.Inspectable, for: MyApp.Pipeline do
        def info(pipeline) do
          %{
            name: pipeline.name,
            stages: length(pipeline.stages),
            status: pipeline.status,
            throughput: pipeline.metrics.throughput
          }
        end

        def validate(pipeline) do
          errors = []
          errors = if pipeline.name == nil, do: [{:missing, :name} | errors], else: errors
          errors = if pipeline.stages == [], do: [{:empty, :stages} | errors], else: errors

          case errors do
            [] -> :ok
            _ -> {:error, errors}
          end
        end

        def capabilities(pipeline) do
          base = [:process, :batch]
          if pipeline.cacheable?, do: [:cache | base], else: base
        end
      end

  ## Flow Integration

      pipelines
      |> Flow.from_enumerable()
      |> Flow.filter(fn p -> Inspectable.validate(p) == :ok end)
      |> Flow.map(&Inspectable.info/1)
  """

  @doc """
  Returns detailed information about the entity.

  Useful for debugging, monitoring, and telemetry.

  ## Returns

  Map containing relevant information about the entity.

  ## Examples

      iex> Inspectable.info(%Pipeline{name: "my_pipe", stages: 3})
      %{name: "my_pipe", stages: 3, status: :running}
  """
  @spec info(t()) :: map()
  def info(entity)

  @doc """
  Validates the entity configuration.

  ## Returns

  - `:ok` if valid
  - `{:error, errors}` with list of validation errors

  ## Examples

      iex> Inspectable.validate(%Pipeline{name: "test"})
      :ok

      iex> Inspectable.validate(%Pipeline{name: nil})
      {:error, [{:missing, :name}]}
  """
  @spec validate(t()) :: :ok | {:error, [term()]}
  def validate(entity)

  @doc """
  Returns the capabilities of this entity.

  Capabilities indicate what operations the entity supports.

  ## Returns

  List of capability atoms.

  ## Examples

      iex> Inspectable.capabilities(%CachingPipeline{})
      [:process, :batch, :cache]
  """
  @spec capabilities(t()) :: [atom()]
  def capabilities(entity)
end

# Default implementation for Map
defimpl PrismaticMycelialNx.Core.Protocols.Inspectable, for: Map do
  def info(entity) do
    %{
      type: :map,
      keys: Map.keys(entity),
      size: map_size(entity)
    }
  end

  def validate(_entity), do: :ok

  def capabilities(_entity), do: [:read, :write]
end

# Implementation for Struct (Any)
defimpl PrismaticMycelialNx.Core.Protocols.Inspectable, for: Any do
  defmacro __deriving__(module, _struct, _opts) do
    quote do
      defimpl PrismaticMycelialNx.Core.Protocols.Inspectable, for: unquote(module) do
        def info(entity) do
          %{
            type: unquote(module),
            fields: Map.from_struct(entity)
          }
        end

        def validate(_entity), do: :ok

        def capabilities(_entity), do: [:read]
      end
    end
  end

  def info(entity) do
    %{
      type: :unknown,
      value: inspect(entity)
    }
  end

  def validate(_entity), do: :ok

  def capabilities(_entity), do: []
end
