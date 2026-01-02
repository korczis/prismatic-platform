defmodule PrismaticCore.Behaviours.BlackboardFrameProtocol do
  @moduledoc """
  Unified Blackboard Frame Protocol - Cross-Domain Communication Standard.

  This behaviour provides a standardized interface for frame-based communication
  across all Prismatic Platform blackboard implementations, enabling consistent
  message handling for:

  - **Prismatic Blackboard**: Biological memory architecture frames
  - **NABLA Blackboard**: Cognitive processing entries
  - **Orchestrator Frames**: Investigation workflow frames
  - **MCP Coordination**: Tool execution frames

  ## Design Principles

  1. **Protocol Versioning**: All frames carry version info for evolution
  2. **Domain Tagging**: Frames declare their origin domain
  3. **Serialization Ready**: JSON/binary encoding built-in
  4. **Validation Chain**: Multi-level validation (structure → type → semantic)
  5. **Transformation Pipeline**: Adapters convert between frame formats

  ## Core Frame Structure

  Every frame conforming to this protocol MUST include:

  - `id` - Unique identifier (UUID)
  - `version` - Protocol version (semver string)
  - `domain` - Origin domain (:nabla, :blackboard, :orchestrator, :mcp)
  - `type` - Frame type atom
  - `level` - Processing level (:raw, :features, :analysis, :decisions)
  - `payload` - Domain-specific content map
  - `metadata` - Standard metadata (timestamps, provenance, confidence)

  ## Callbacks

  Required:
  - `new/3` - Create new frame from type, level, payload
  - `valid?/1` - Validate frame structure
  - `to_wire/1` - Serialize for transport
  - `from_wire/1` - Deserialize from transport

  Optional:
  - `transform/2` - Convert to different frame format
  - `merge/2` - Merge two frames
  - `validate_semantic/1` - Domain-specific validation

  ## Implementation Example

      defmodule MyBlackboard.Frame do
        use PrismaticCore.Behaviours.BlackboardFrameProtocol, domain: :my_domain

        @impl true
        def new(type, level, payload) do
          %{
            id: generate_id(),
            version: "1.0.0",
            domain: :my_domain,
            type: type,
            level: level,
            payload: payload,
            metadata: default_metadata()
          }
        end

        @impl true
        def valid?(%{id: id, type: type, level: level}) do
          is_binary(id) and is_atom(type) and level in valid_levels()
        end

        @impl true
        def to_wire(frame), do: Jason.encode(frame)

        @impl true
        def from_wire(data), do: Jason.decode(data, keys: :atoms)
      end

  ## Cross-Domain Usage

      # NABLA publishes frame
      nabla_frame = NablaFrame.new(:belief, :analysis, %{confidence: 0.95})

      # Convert to Orchestrator format
      {:ok, orch_frame} = BlackboardFrameProtocol.transform(nabla_frame, :orchestrator)

      # Serialize for MCP transport
      {:ok, wire} = OrchestratorFrame.to_wire(orch_frame)

      # Receive at MCP endpoint
      {:ok, received} = MCPFrame.from_wire(wire)

  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Unique frame identifier"
  @type frame_id :: String.t()

  @typedoc "Protocol version (semver)"
  @type version :: String.t()

  @typedoc "Domain of origin"
  @type domain ::
          :nabla
          | :blackboard
          | :orchestrator
          | :mcp
          | :monte_carlo
          | :compliance
          | :osint
          | :custom

  @typedoc "Frame type (domain-specific)"
  @type frame_type :: atom()

  @typedoc "Processing level"
  @type level :: :raw | :features | :analysis | :decisions

  @typedoc "Frame payload (domain-specific content)"
  @type payload :: map()

  @typedoc "Confidence score (0.0 to 1.0)"
  @type confidence :: float()

  @typedoc "Provenance tracking"
  @type provenance :: %{
          optional(:session_id) => String.t(),
          optional(:agent_id) => String.t(),
          optional(:parent_frame_id) => frame_id(),
          optional(:source) => String.t(),
          optional(:correlation_id) => String.t()
        }

  @typedoc "Standard metadata"
  @type metadata :: %{
          created_at: DateTime.t(),
          confidence: confidence(),
          provenance: provenance(),
          ttl: non_neg_integer() | :infinity,
          tags: [atom()]
        }

  @typedoc "Complete frame structure"
  @type frame :: %{
          id: frame_id(),
          version: version(),
          domain: domain(),
          type: frame_type(),
          level: level(),
          payload: payload(),
          metadata: metadata()
        }

  @typedoc "Serialized frame (wire format)"
  @type wire_frame :: binary() | map()

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, [validation_error()]}

  @typedoc "Validation error"
  @type validation_error :: {atom(), String.t()}

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Create a new frame with the given type, level, and payload.

  ## Parameters

  - `type` - Frame type (domain-specific atom)
  - `level` - Processing level
  - `payload` - Domain-specific content

  ## Returns

  Complete frame structure with generated id and default metadata.
  """
  @callback new(frame_type(), level(), payload()) :: frame()

  @doc """
  Validate frame structure.

  Checks that all required fields are present and correctly typed.

  ## Parameters

  - `frame` - Frame to validate

  ## Returns

  `true` if valid, `false` otherwise.
  """
  @callback valid?(frame()) :: boolean()

  @doc """
  Serialize frame for transport.

  Converts frame to wire format (JSON or binary).

  ## Parameters

  - `frame` - Frame to serialize

  ## Returns

  `{:ok, wire_frame}` or `{:error, reason}`.
  """
  @callback to_wire(frame()) :: {:ok, wire_frame()} | {:error, term()}

  @doc """
  Deserialize frame from transport.

  Converts wire format back to frame structure.

  ## Parameters

  - `wire` - Serialized frame data

  ## Returns

  `{:ok, frame}` or `{:error, reason}`.
  """
  @callback from_wire(wire_frame()) :: {:ok, frame()} | {:error, term()}

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Transform frame to a different domain format.

  ## Parameters

  - `frame` - Source frame
  - `target_domain` - Target domain for transformation

  ## Returns

  `{:ok, transformed_frame}` or `{:error, reason}`.
  """
  @callback transform(frame(), domain()) :: {:ok, frame()} | {:error, term()}

  @doc """
  Merge two frames into one.

  Combines payloads and metadata according to domain rules.

  ## Parameters

  - `frame1` - First frame
  - `frame2` - Second frame to merge

  ## Returns

  `{:ok, merged_frame}` or `{:error, reason}`.
  """
  @callback merge(frame(), frame()) :: {:ok, frame()} | {:error, term()}

  @doc """
  Perform domain-specific semantic validation.

  Goes beyond structural validation to check business rules.

  ## Parameters

  - `frame` - Frame to validate

  ## Returns

  `:ok` or `{:error, errors}`.
  """
  @callback validate_semantic(frame()) :: validation_result()

  @doc """
  Get the domain this frame belongs to.
  """
  @callback domain() :: domain()

  @doc """
  Get supported frame types for this domain.
  """
  @callback supported_types() :: [frame_type()]

  @optional_callbacks [
    transform: 2,
    merge: 2,
    validate_semantic: 1,
    domain: 0,
    supported_types: 0
  ]

  # ===========================================================================
  # Protocol Constants
  # ===========================================================================

  @protocol_version "1.0.0"
  @valid_levels [:raw, :features, :analysis, :decisions]
  @valid_domains [:nabla, :blackboard, :orchestrator, :mcp, :monte_carlo, :compliance, :osint, :custom]

  @doc """
  Current protocol version.
  """
  @spec protocol_version() :: version()
  def protocol_version, do: @protocol_version

  @doc """
  Valid processing levels.
  """
  @spec valid_levels() :: [level()]
  def valid_levels, do: @valid_levels

  @doc """
  Valid domains.
  """
  @spec valid_domains() :: [domain()]
  def valid_domains, do: @valid_domains

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to implement the BlackboardFrameProtocol.

  Provides default implementations for optional callbacks and common utilities.

  ## Options

  - `:domain` - The domain for this implementation (required)
  - `:types` - List of supported frame types (optional)
  """
  defmacro __using__(opts) do
    domain = Keyword.fetch!(opts, :domain)
    types = Keyword.get(opts, :types, [:generic])

    quote do
      @behaviour PrismaticCore.Behaviours.BlackboardFrameProtocol

      @frame_domain unquote(domain)
      @frame_types unquote(types)

      @doc """
      Get the domain for this frame implementation.
      """
      @impl PrismaticCore.Behaviours.BlackboardFrameProtocol
      def domain, do: @frame_domain

      @doc """
      Get supported frame types.
      """
      @impl PrismaticCore.Behaviours.BlackboardFrameProtocol
      def supported_types, do: @frame_types

      @doc """
      Transform frame to target domain.
      Default: wraps payload in new frame for target domain.
      """
      @impl PrismaticCore.Behaviours.BlackboardFrameProtocol
      def transform(frame, target_domain) do
        transformed = %{
          id: generate_id(),
          version: PrismaticCore.Behaviours.BlackboardFrameProtocol.protocol_version(),
          domain: target_domain,
          type: frame.type,
          level: frame.level,
          payload: Map.merge(frame.payload, %{source_frame_id: frame.id, source_domain: frame.domain}),
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.truncate(:second),
            confidence: Map.get(frame.metadata, :confidence, 1.0),
            provenance: Map.merge(
              Map.get(frame.metadata, :provenance, %{}),
              %{parent_frame_id: frame.id, source: to_string(@frame_domain)}
            ),
            ttl: Map.get(frame.metadata, :ttl, :infinity),
            tags: Map.get(frame.metadata, :tags, [])
          }
        }

        {:ok, transformed}
      end

      @doc """
      Merge two frames.
      Default: combines payloads, takes higher confidence.
      """
      @impl PrismaticCore.Behaviours.BlackboardFrameProtocol
      def merge(frame1, frame2) do
        merged = %{
          id: generate_id(),
          version: PrismaticCore.Behaviours.BlackboardFrameProtocol.protocol_version(),
          domain: @frame_domain,
          type: frame1.type,
          level: max_level(frame1.level, frame2.level),
          payload: Map.merge(frame1.payload, frame2.payload),
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.truncate(:second),
            confidence: max(
              Map.get(frame1.metadata, :confidence, 0.0),
              Map.get(frame2.metadata, :confidence, 0.0)
            ),
            provenance: %{
              parent_frame_id: frame1.id,
              merged_from: [frame1.id, frame2.id]
            },
            ttl: min_ttl(
              Map.get(frame1.metadata, :ttl, :infinity),
              Map.get(frame2.metadata, :ttl, :infinity)
            ),
            tags: Enum.uniq(
              Map.get(frame1.metadata, :tags, []) ++ Map.get(frame2.metadata, :tags, [])
            )
          }
        }

        {:ok, merged}
      end

      @doc """
      Semantic validation.
      Default: always passes.
      """
      @impl PrismaticCore.Behaviours.BlackboardFrameProtocol
      def validate_semantic(_frame), do: :ok

      # Private helpers

      defp generate_id do
        if Code.ensure_loaded?(Ecto.UUID) do
          Ecto.UUID.generate()
        else
          "frame-" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
        end
      end

      defp default_metadata do
        %{
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          confidence: 1.0,
          provenance: %{},
          ttl: :infinity,
          tags: []
        }
      end

      defp max_level(l1, l2) do
        levels = [:raw, :features, :analysis, :decisions]
        idx1 = Enum.find_index(levels, &(&1 == l1)) || 0
        idx2 = Enum.find_index(levels, &(&1 == l2)) || 0
        Enum.at(levels, max(idx1, idx2))
      end

      defp min_ttl(:infinity, ttl), do: ttl
      defp min_ttl(ttl, :infinity), do: ttl
      defp min_ttl(ttl1, ttl2), do: min(ttl1, ttl2)

      defoverridable transform: 2, merge: 2, validate_semantic: 1, domain: 0, supported_types: 0
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  @doc """
  Validate a frame against the protocol specification.

  Performs structural validation of all required fields.

  ## Parameters

  - `frame` - Frame to validate

  ## Returns

  `:ok` or `{:error, errors}`.
  """
  @spec validate(frame()) :: validation_result()
  @doc """
  Executes validate.

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.validate(arg_1)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.validate(arg_2)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.validate(arg_3)
    result
  """
  def validate(frame) do
    errors =
      []
      |> validate_id(frame)
      |> validate_version(frame)
      |> validate_domain(frame)
      |> validate_type(frame)
      |> validate_level(frame)
      |> validate_payload(frame)
      |> validate_metadata(frame)

    case errors do
      [] -> :ok
      [_ | _] -> {:error, errors}
    end
  end

  defp validate_id(errors, %{id: id}) when is_binary(id) and byte_size(id) > 0, do: errors
  defp validate_id(errors, _), do: [{:id, "must be a non-empty string"} | errors]

  defp validate_version(errors, %{version: v}) when is_binary(v), do: errors
  defp validate_version(errors, _), do: [{:version, "must be a string"} | errors]

  defp validate_domain(errors, %{domain: d}) when d in @valid_domains, do: errors
  defp validate_domain(errors, _), do: [{:domain, "must be one of #{inspect(@valid_domains)}"} | errors]

  defp validate_type(errors, %{type: t}) when is_atom(t), do: errors
  defp validate_type(errors, _), do: [{:type, "must be an atom"} | errors]

  defp validate_level(errors, %{level: l}) when l in @valid_levels, do: errors
  defp validate_level(errors, _), do: [{:level, "must be one of #{inspect(@valid_levels)}"} | errors]

  defp validate_payload(errors, %{payload: p}) when is_map(p), do: errors
  defp validate_payload(errors, _), do: [{:payload, "must be a map"} | errors]

  defp validate_metadata(errors, %{metadata: m}) when is_map(m) do
    cond do
      not Map.has_key?(m, :created_at) ->
        [{:metadata, "must contain :created_at"} | errors]

      not is_float(Map.get(m, :confidence, 1.0)) and not is_integer(Map.get(m, :confidence, 1.0)) ->
        [{:metadata, ":confidence must be a number"} | errors]

      true ->
        errors
    end
  end

  defp validate_metadata(errors, _), do: [{:metadata, "must be a map"} | errors]

  @doc """
  Create a minimal valid frame for testing.

  ## Parameters

  - `domain` - Domain for the frame
  - `type` - Frame type
  - `opts` - Optional overrides

  ## Returns

  Valid frame structure.
  """
  @spec build(domain(), frame_type(), keyword()) :: frame()
  @doc """
  Executes build.

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.build(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.build(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.build(arg_3, arg_3, arg_3)
    result
  """
  def build(domain, type, opts \\ []) do
    %{
      id: Keyword.get(opts, :id, generate_default_id()),
      version: Keyword.get(opts, :version, @protocol_version),
      domain: domain,
      type: type,
      level: Keyword.get(opts, :level, :raw),
      payload: Keyword.get(opts, :payload, %{}),
      metadata: Keyword.get(opts, :metadata, %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        confidence: 1.0,
        provenance: %{},
        ttl: :infinity,
        tags: []
      })
    }
  end

  defp generate_default_id do
    "frame-" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
  end

  @doc """
  Check protocol version compatibility.

  ## Parameters

  - `version1` - First version
  - `version2` - Second version

  ## Returns

  `:compatible`, `:minor_diff`, or `:incompatible`.
  """
  @spec version_compatible?(version(), version()) :: :compatible | :minor_diff | :incompatible
  def version_compatible?(v1, v2) when is_binary(v1) and is_binary(v2) do
    case {parse_version(v1), parse_version(v2)} do
      {{major, _, _}, {major, _, _}} when major == major -> :compatible
      {{major1, minor1, _}, {major2, minor2, _}} when major1 == major2 and abs(minor1 - minor2) <= 1 -> :minor_diff
      _ -> :incompatible
    end
  end

  defp parse_version(version) do
    case String.split(version, ".") do
      [major, minor, patch] ->
        {String.to_integer(major), String.to_integer(minor), String.to_integer(patch)}

      _ ->
        {0, 0, 0}
    end
  end

  @doc """
  Extract correlation chain from frame provenance.

  Traces the lineage of a frame through parent frame IDs.

  ## Parameters

  - `frame` - Frame to trace

  ## Returns

  List of frame IDs in the chain.
  """
  @spec correlation_chain(frame()) :: [frame_id()]
  @doc """
  Executes correlation chain.

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.correlation_chain(arg_1)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.correlation_chain(arg_2)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.correlation_chain(arg_3)
    result
  """
  def correlation_chain(frame) do
    provenance = get_in(frame, [:metadata, :provenance]) || %{}

    chain = [frame.id]

    chain =
      case Map.get(provenance, :parent_frame_id) do
        nil -> chain
        parent_id -> chain ++ [parent_id]
      end

    chain =
      case Map.get(provenance, :merged_from) do
        nil -> chain
        merged_ids when is_list(merged_ids) -> chain ++ merged_ids
        _ -> chain
      end

    Enum.uniq(chain)
  end

  @doc """
  Apply a transformation pipeline to a frame.

  ## Parameters

  - `frame` - Input frame
  - `transforms` - List of transform functions

  ## Returns

  `{:ok, transformed_frame}` or `{:error, reason}`.
  """
  @spec pipeline(frame(), [(frame() -> {:ok, frame()} | {:error, term()})]) ::
          {:ok, frame()} | {:error, term()}
  def pipeline(frame, transforms) do
    Enum.reduce_while(transforms, {:ok, frame}, fn transform, {:ok, current_frame} ->
      case transform.(current_frame) do
        {:ok, new_frame} -> {:cont, {:ok, new_frame}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  @doc """
  Create a frame router that dispatches to domain-specific handlers.

  ## Parameters

  - `handlers` - Map of domain -> handler module

  ## Returns

  Function that routes frames to appropriate handlers.
  """
  @spec create_router(%{domain() => module()}) :: (frame() -> {:ok, term()} | {:error, term()})
  @doc """
  Creates router given handlers.

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.create_router(arg_1)
    {:ok, struct}

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.create_router(arg_2)
    {:ok, struct}

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.create_router(arg_3)
    {:ok, struct}
  """
  def create_router(handlers) when is_map(handlers) do
    fn frame ->
      case Map.get(handlers, frame.domain) do
        nil -> {:error, {:unknown_domain, frame.domain}}
        handler -> handler.handle(frame)
      end
    end
  end

  @doc """
  Filter frames by criteria.

  ## Parameters

  - `frames` - List of frames
  - `criteria` - Filter criteria

  ## Options

  - `:domain` - Filter by domain
  - `:type` - Filter by type
  - `:level` - Filter by level
  - `:min_confidence` - Minimum confidence
  - `:tags` - Required tags (all must match)

  ## Returns

  Filtered list of frames.
  """
  @spec filter([frame()], keyword()) :: [frame()]
  @doc """
  Executes filter.

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.filter(arg_1, arg_1)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.filter(arg_2, arg_2)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.filter(arg_3, arg_3)
    result
  """
  def filter(frames, criteria) do
    frames
    |> filter_by_domain(Keyword.get(criteria, :domain))
    |> filter_by_type(Keyword.get(criteria, :type))
    |> filter_by_level(Keyword.get(criteria, :level))
    |> filter_by_confidence(Keyword.get(criteria, :min_confidence))
    |> filter_by_tags(Keyword.get(criteria, :tags))
  end

  defp filter_by_domain(frames, nil), do: frames
  defp filter_by_domain(frames, domain), do: Enum.filter(frames, &(&1.domain == domain))

  defp filter_by_type(frames, nil), do: frames
  defp filter_by_type(frames, type), do: Enum.filter(frames, &(&1.type == type))

  defp filter_by_level(frames, nil), do: frames
  defp filter_by_level(frames, level), do: Enum.filter(frames, &(&1.level == level))

  defp filter_by_confidence(frames, nil), do: frames

  defp filter_by_confidence(frames, min_confidence) do
    Enum.filter(frames, fn frame ->
      Map.get(frame.metadata, :confidence, 0.0) >= min_confidence
    end)
  end

  defp filter_by_tags(frames, nil), do: frames
  defp filter_by_tags(frames, []), do: frames

  defp filter_by_tags(frames, required_tags) do
    Enum.filter(frames, fn frame ->
      frame_tags = Map.get(frame.metadata, :tags, [])
      Enum.all?(required_tags, &(&1 in frame_tags))
    end)
  end

  @doc """
  Aggregate statistics from a list of frames.

  ## Parameters

  - `frames` - List of frames

  ## Returns

  Statistics map with counts, confidence metrics, and domain breakdown.
  """
  @spec aggregate_stats([frame()]) :: map()
  @doc """
  Executes aggregate stats.

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.aggregate_stats(arg_1)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.aggregate_stats(arg_2)
    result

    iex> PrismaticCore.Behaviours.BlackboardFrameProtocol.aggregate_stats(arg_3)
    result
  """
  def aggregate_stats([]), do: %{count: 0, domains: %{}, types: %{}, levels: %{}, avg_confidence: 0.0}

  def aggregate_stats(frames) do
    {confidence_sum, count} =
      Enum.reduce(frames, {0.0, 0}, fn frame, {sum, cnt} ->
        {sum + Map.get(frame.metadata, :confidence, 0.0), cnt + 1}
      end)

    %{
      count: count,
      domains: group_count(frames, :domain),
      types: group_count(frames, :type),
      levels: group_count(frames, :level),
      avg_confidence: if(count > 0, do: confidence_sum / count, else: 0.0)
    }
  end

  defp group_count(frames, field) do
    frames
    |> Enum.group_by(&Map.get(&1, field))
    |> Map.new(fn {key, items} -> {key, length(items)} end)
  end
end
