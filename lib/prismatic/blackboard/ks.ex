defmodule Prismatic.Blackboard.KS do
  @moduledoc """
  Knowledge Source behaviour and registry for the Blackboard system.

  Knowledge Sources (KS) are pluggable reasoning components that watch for
  specific patterns in the blackboard and contribute new information when
  their preconditions are met. This module defines the behaviour contract
  and provides registration/discovery mechanisms.

  ## Knowledge Source Lifecycle

  1. **Registration** - KS registers with patterns and metadata
  2. **Watching** - KS monitors blackboard for precondition matches
  3. **Activation** - Agenda schedules KS when preconditions met
  4. **Execution** - KS processes frames and produces results
  5. **Contribution** - Results written back to blackboard

  ## Implementation

      defmodule MyKS do
        @behaviour Prismatic.Blackboard.KS

        def id, do: :my_knowledge_source

        def preconditions do
          {:and, [
            {:frame_exists, level: :raw, type: :user_input},
            {:slot_match, :text, &(String.length(&1) > 10)}
          ]}
        end

        def salience(_frames), do: 100

        def apply(frames, _context) do
          # Process frames and return results
          {:ok, [result_frame]}
        end

        def timeout, do: 30_000
        def budgets, do: %{tokens: 1000, cost_cents: 50}
        def tags, do: [:nlp, :analysis]
      end

  ## Configuration

      config :prismatic, Prismatic.Blackboard.KS,
        auto_discovery: true,
        discovery_paths: ["lib/my_app/knowledge_sources"],
        default_timeout: 30_000,
        default_budgets: %{tokens: 1000, cost_cents: 100}

  """

  alias Prismatic.Blackboard.Types.{Frame, Activation}

  @type ks_id :: atom()
  @type frames :: [Frame.t()]
  @type context :: map()
  @type precondition :: term()
  @type budget :: map()
  @type salience :: non_neg_integer()

  @doc """
  Returns the unique identifier for this Knowledge Source.

  Should be a unique atom that identifies this KS across the system.
  Used for registration, metrics, and debugging.

  ## Examples

      def id, do: :natural_language_processor

  """
  @callback id() :: ks_id()

  @doc """
  Returns the preconditions that must be met for this KS to activate.

  Preconditions are expressed as a pattern matching DSL that can include:
  - Frame existence checks
  - Slot value matching
  - Temporal constraints
  - Complex boolean expressions

  ## Examples

      # Simple frame existence
      def preconditions do
        {:frame_exists, level: :raw, type: :text_input}
      end

      # Complex pattern with slot matching
      def preconditions do
        {:and, [
          {:frame_exists, level: :raw, type: :image},
          {:slot_match, :format, fn format -> format in ["jpg", "png"] end}
        ]}
      end

      # Temporal pattern
      def preconditions do
        {:sequence, [
          {:frame_exists, level: :raw, type: :question},
          {:frame_created_after, level: :features, type: :context, seconds: 60}
        ]}
      end

  """
  @callback preconditions() :: precondition()

  @doc """
  Calculates the salience (priority) for this activation.

  Given the frames that triggered the preconditions, returns a numeric
  priority value. Higher values indicate higher priority.

  ## Examples

      def salience(frames) do
        # Higher priority for urgent frames
        if Enum.any?(frames, &(&1.tags |> Enum.member?(:urgent))) do
          200
        else
          100
        end
      end

  """
  @callback salience(frames()) :: salience()

  @doc """
  Applies this Knowledge Source to the matching frames.

  This is the core reasoning logic that processes the input frames
  and produces new frames as output. Should be deterministic and
  side-effect free.

  ## Examples

      def apply(frames, context) do
        text_frame = Enum.find(frames, &(&1.type == :text_input))
        text = text_frame.slots.text

        # Process text and create result frame
        result_frame = Frame.new(
          "analysis_" <> text_frame.id,
          :features,
          :text_analysis,
          %{
            sentiment: analyze_sentiment(text),
            entities: extract_entities(text),
            source_frame: text_frame.id
          }
        )

        {:ok, [result_frame]}
      end

  """
  @callback apply(frames(), context()) :: {:ok, frames()} | {:error, term()}

  @doc """
  Returns the timeout in milliseconds for this KS execution.

  If execution takes longer than this timeout, the activation will be
  cancelled and marked as failed.

  ## Examples

      def timeout, do: 30_000  # 30 seconds

  """
  @callback timeout() :: non_neg_integer()

  @doc """
  Returns budget constraints for this KS.

  Budgets control resource usage including tokens (for LLM calls),
  cost (in cents), and time (milliseconds).

  ## Examples

      def budgets do
        %{
          time_ms: 30_000,
          tokens: 1000,
          cost_cents: 50
        }
      end

  """
  @callback budgets() :: budget()

  @doc """
  Returns semantic tags for this KS.

  Tags are used for categorization, discovery, and monitoring.

  ## Examples

      def tags, do: [:nlp, :sentiment, :real_time]

  """
  @callback tags() :: [atom()]

  # Optional callbacks with default implementations

  @optional_callbacks [timeout: 0, budgets: 0, tags: 0]

  defmacro __using__(_opts) do
    quote do
      @behaviour Prismatic.Blackboard.KS

      def timeout, do: 30_000
      def budgets, do: %{time_ms: 30_000, tokens: 1000, cost_cents: 100}
      def tags, do: []

      defoverridable timeout: 0, budgets: 0, tags: 0
    end
  end

  # Registry and discovery functions

  @doc """
  Registers a Knowledge Source with the system.

  ## Examples

      iex> Prismatic.Blackboard.KS.register(MyKS)
      :ok

  """
  @spec register(module()) :: :ok | {:error, term()}
  def register(ks_module) when is_atom(ks_module) do
    case validate_ks_module(ks_module) do
      :ok ->
        Registry.register(__MODULE__, ks_module.id(), ks_module)
        :ok

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Unregisters a Knowledge Source.

  ## Examples

      iex> Prismatic.Blackboard.KS.unregister(:my_ks)
      :ok

  """
  @spec unregister(ks_id()) :: :ok
  def unregister(ks_id) when is_atom(ks_id) do
    Registry.unregister(__MODULE__, ks_id)
  end

  @doc """
  Lists all registered Knowledge Sources.

  ## Examples

      iex> Prismatic.Blackboard.KS.list_registered()
      [{:my_ks, MyKS}, {:other_ks, OtherKS}]

  """
  @spec list_registered() :: [{ks_id(), module()}]
  def list_registered do
    Registry.select(__MODULE__, [{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2"}}]}])
  end

  @doc """
  Gets a Knowledge Source module by ID.

  ## Examples

      iex> Prismatic.Blackboard.KS.get_module(:my_ks)
      {:ok, MyKS}

      iex> Prismatic.Blackboard.KS.get_module(:nonexistent)
      {:error, :not_found}

  """
  @spec get_module(ks_id()) :: {:ok, module()} | {:error, :not_found}
  def get_module(ks_id) when is_atom(ks_id) do
    case Registry.lookup(__MODULE__, ks_id) do
      [{_pid, module}] -> {:ok, module}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Auto-discovers Knowledge Sources in the specified paths.

  Scans for modules implementing the KS behaviour and registers them.

  ## Examples

      iex> Prismatic.Blackboard.KS.auto_discover(["lib/my_app/ks"])
      {:ok, [:ks1, :ks2, :ks3]}

  """
  @spec auto_discover([String.t()]) :: {:ok, [ks_id()]} | {:error, term()}
  def auto_discover(paths \\ ["lib/**/knowledge_sources"]) do
    discovered = []

    try do
      for path <- paths,
          file <- Path.wildcard(Path.join(path, "**/*.ex")),
          {:ok, content} <- [File.read(file)],
          module <- extract_ks_modules(content),
          Code.ensure_loaded?(module),
          function_exported?(module, :id, 0),
          reduce: discovered do
        acc ->
          case register(module) do
            :ok -> [module.id() | acc]
            {:error, _} -> acc
          end
      end
      |> then(&{:ok, &1})
    rescue
      e -> {:error, e}
    end
  end

  @doc """
  Validates that a module properly implements the KS behaviour.

  ## Examples

      iex> Prismatic.Blackboard.KS.validate_module(MyKS)
      :ok

      iex> Prismatic.Blackboard.KS.validate_module(InvalidModule)
      {:error, {:missing_callback, :id, 0}}

  """
  @spec validate_module(module()) :: :ok | {:error, term()}
  def validate_module(module) when is_atom(module) do
    validate_ks_module(module)
  end

  @doc """
  Gets metadata for a registered Knowledge Source.

  ## Examples

      iex> Prismatic.Blackboard.KS.get_metadata(:my_ks)
      {:ok, %{
        id: :my_ks,
        preconditions: {:frame_exists, level: :raw},
        timeout: 30000,
        budgets: %{tokens: 1000},
        tags: [:nlp]
      }}

  """
  @spec get_metadata(ks_id()) :: {:ok, map()} | {:error, :not_found}
  def get_metadata(ks_id) when is_atom(ks_id) do
    case get_module(ks_id) do
      {:ok, module} ->
        metadata = %{
          id: module.id(),
          preconditions: module.preconditions(),
          timeout: module.timeout(),
          budgets: module.budgets(),
          tags: module.tags()
        }

        {:ok, metadata}

      {:error, :not_found} = error ->
        error
    end
  end

  @doc """
  Checks if preconditions are satisfied by current frames.

  ## Examples

      iex> frames = [%Frame{level: :raw, type: :input}]
      iex> preconditions = {:frame_exists, level: :raw, type: :input}
      iex> Prismatic.Blackboard.KS.check_preconditions(preconditions, frames)
      {:ok, [%Frame{}]}

  """
  @spec check_preconditions(precondition(), [Frame.t()]) :: {:ok, [Frame.t()]} | {:error, :not_satisfied}
  def check_preconditions(preconditions, frames) when is_list(frames) do
    case evaluate_precondition(preconditions, frames) do
      {true, matching_frames} -> {:ok, matching_frames}
      {false, _} -> {:error, :not_satisfied}
    end
  end

  # Private implementation

  defp validate_ks_module(module) do
    required_callbacks = [
      {:id, 0},
      {:preconditions, 0},
      {:salience, 1},
      {:apply, 2}
    ]

    case Code.ensure_loaded(module) do
      {:module, ^module} ->
        missing_callbacks = Enum.filter(required_callbacks, fn {fun, arity} ->
          not function_exported?(module, fun, arity)
        end)

        case missing_callbacks do
          [] -> :ok
          [callback | _] -> {:error, {:missing_callback, callback}}
        end

      {:error, reason} ->
        {:error, {:module_load_error, reason}}
    end
  end

  defp extract_ks_modules(content) do
    # Simple regex to find modules that use the KS behaviour
    regex = ~r/defmodule\s+([A-Za-z0-9_.]+).*@behaviour\s+Prismatic\.Blackboard\.KS/s

    Regex.scan(regex, content)
    |> Enum.map(fn [_, module_name] ->
      String.to_atom("Elixir." <> module_name)
    end)
  end

  defp evaluate_precondition(precondition, frames) do
    case precondition do
      {:frame_exists, filters} ->
        matching = Enum.filter(frames, &frame_matches_filters?(&1, filters))
        {length(matching) > 0, matching}

      {:slot_match, slot_key, value_or_fun} ->
        matching = Enum.filter(frames, fn frame ->
          case Map.get(frame.slots, slot_key) do
            nil -> false
            value when is_function(value_or_fun) -> value_or_fun.(value)
            value -> value == value_or_fun
          end
        end)

        {length(matching) > 0, matching}

      {:and, conditions} ->
        results = Enum.map(conditions, &evaluate_precondition(&1, frames))
        all_satisfied = Enum.all?(results, fn {satisfied, _} -> satisfied end)
        all_frames = results |> Enum.flat_map(fn {_, frames} -> frames end) |> Enum.uniq()
        {all_satisfied, all_frames}

      {:or, conditions} ->
        results = Enum.map(conditions, &evaluate_precondition(&1, frames))
        any_satisfied = Enum.any?(results, fn {satisfied, _} -> satisfied end)
        matching_frames = results
        |> Enum.filter(fn {satisfied, _} -> satisfied end)
        |> Enum.flat_map(fn {_, frames} -> frames end)
        |> Enum.uniq()

        {any_satisfied, matching_frames}

      {:not, condition} ->
        {satisfied, matching} = evaluate_precondition(condition, frames)
        {not satisfied, if(satisfied, do: [], else: frames)}

      _ ->
        {false, []}
    end
  end

  defp frame_matches_filters?(frame, filters) do
    Enum.all?(filters, fn
      {:level, level} -> frame.level == level
      {:type, type} -> frame.type == type
      {:tag, tag} -> tag in frame.tags
      {:created_after, datetime} -> DateTime.compare(frame.meta.created_at, datetime) == :gt
      {:created_before, datetime} -> DateTime.compare(frame.meta.created_at, datetime) == :lt
      _ -> true
    end)
  end

  # Registry setup for KS discovery

  def child_spec(_opts) do
    Registry.child_spec(keys: :unique, name: __MODULE__)
  end
end