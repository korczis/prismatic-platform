defmodule PrismaticAlgorithms.Adapters.BlackboardAdapter do
  @moduledoc """
  Blackboard integration adapter for PrismaticAlgorithms.

  Provides publish/subscribe patterns for sharing algorithm results,
  preprocessing statistics, and model parameters across the platform
  through the PrismaticBlackboard system.

  ## Architecture

  ```
  PrismaticAlgorithms (Pure)
          |
          v
  BlackboardAdapter (Side Effects Boundary)
          |
          +---> Publish Results
          +---> Subscribe to Requests
          +---> Share Model Parameters
          +---> Broadcast Statistics
          |
          v
  PrismaticBlackboard (Platform State)
  ```

  ## Design Principles

  - **Purity Preservation**: Core algorithms remain pure
  - **Lazy Integration**: Only activates when blackboard is available
  - **Async Publishing**: Non-blocking result publication
  - **Request-Response**: Handles preprocessing requests from other components
  - **Statistics Aggregation**: Collects and shares algorithm performance metrics

  ## Topics

  | Topic | Purpose |
  |-------|---------|
  | `algorithms.preprocessing.results` | Preprocessing results |
  | `algorithms.preprocessing.requests` | Preprocessing requests |
  | `algorithms.reduction.results` | Dimensionality reduction results |
  | `algorithms.calibration.results` | Calibration results |
  | `algorithms.statistics` | Algorithm performance statistics |
  | `algorithms.models` | Shared model parameters |

  ## Usage

      # Publish preprocessing result
      :ok = BlackboardAdapter.publish_result(:preprocessing, result)

      # Subscribe to preprocessing requests
      :ok = BlackboardAdapter.subscribe(:preprocessing_requests)

      # Share model parameters
      :ok = BlackboardAdapter.share_model(:pca, pca_model)

  """

  use GenServer

  alias PrismaticAlgorithms.Preprocessing

  @typedoc "Blackboard event types"
  @type event_type ::
          :preprocessing_result
          | :reduction_result
          | :calibration_result
          | :model_update
          | :statistics_update
          | :request

  @typedoc "Blackboard message structure"
  @type blackboard_message :: %{
          type: event_type(),
          source: String.t(),
          timestamp: DateTime.t(),
          payload: map(),
          correlation_id: String.t(),
          metadata: map()
        }

  @typedoc "Adapter state"
  @type state :: %{
          blackboard_available: boolean(),
          subscriptions: [String.t()],
          pending_requests: map(),
          statistics: map(),
          configuration: map()
        }

  # Topic definitions
  @topics %{
    preprocessing_results: "algorithms.preprocessing.results",
    preprocessing_requests: "algorithms.preprocessing.requests",
    reduction_results: "algorithms.reduction.results",
    calibration_results: "algorithms.calibration.results",
    statistics: "algorithms.statistics",
    models: "algorithms.models"
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the blackboard adapter.

  ## Options

  - `:auto_subscribe` - Automatically subscribe to request topics (default: true)
  - `:statistics_interval` - Interval for statistics publishing in ms (default: 60000)
  - `:buffer_size` - Size of pending request buffer (default: 100)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if the blackboard integration is available.

  ## Examples

      iex> BlackboardAdapter.available?()
      true  # or false depending on blackboard availability

  """
  @spec available?() :: boolean()
  def available? do
    Code.ensure_loaded?(PrismaticBlackboard) and
      Process.whereis(PrismaticBlackboard) != nil
  end

  @doc """
  Publish algorithm result to the blackboard.

  ## Parameters

  - `result_type` - Type of result (:preprocessing, :reduction, :calibration)
  - `result` - The algorithm result to publish
  - `opts` - Additional options:
    - `:correlation_id` - Correlation ID for request-response tracking
    - `:metadata` - Additional metadata to include

  ## Returns

  `:ok` or `{:error, reason}`

  ## Examples

      {:ok, normalized} = Preprocessing.normalize(data, :zscore)
      :ok = BlackboardAdapter.publish_result(:preprocessing, %{
        algorithm: :normalize,
        method: :zscore,
        result: normalized
      })

  """
  @spec publish_result(atom(), map(), keyword()) :: :ok | {:error, term()}
  def publish_result(result_type, result, opts \\ []) do
    if available?() do
      GenServer.call(__MODULE__, {:publish_result, result_type, result, opts}, 15_000)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Publish preprocessing result with full context.

  Convenience function for publishing preprocessing results with
  standard formatting.

  ## Parameters

  - `algorithm` - Algorithm name (:normalize, :embed, :reduce, etc.)
  - `input_shape` - Shape of input data
  - `output_shape` - Shape of output data
  - `stats` - Computed statistics
  - `opts` - Additional options

  ## Examples

      :ok = BlackboardAdapter.publish_preprocessing(
        :normalize,
        {1000},
        {1000},
        %{mean: 0.0, std: 1.0}
      )

  """
  @spec publish_preprocessing(atom(), tuple(), tuple(), map(), keyword()) ::
          :ok | {:error, term()}
  def publish_preprocessing(algorithm, input_shape, output_shape, stats, opts \\ []) do
    result = %{
      algorithm: algorithm,
      input_shape: input_shape,
      output_shape: output_shape,
      statistics: stats,
      timestamp: DateTime.utc_now()
    }

    publish_result(:preprocessing, result, opts)
  end

  @doc """
  Subscribe to blackboard topics.

  ## Parameters

  - `topic_key` - Topic key (:preprocessing_requests, :statistics, etc.)

  ## Returns

  `:ok` or `{:error, reason}`

  ## Examples

      :ok = BlackboardAdapter.subscribe(:preprocessing_requests)

  """
  @spec subscribe(atom()) :: :ok | {:error, term()}
  def subscribe(topic_key) do
    if available?() do
      GenServer.call(__MODULE__, {:subscribe, topic_key}, 15_000)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Unsubscribe from a blackboard topic.
  """
  @spec unsubscribe(atom()) :: :ok | {:error, term()}
  def unsubscribe(topic_key) do
    if available?() do
      GenServer.call(__MODULE__, {:unsubscribe, topic_key}, 15_000)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Share a trained model on the blackboard.

  Publishes model parameters so other components can reuse
  preprocessing/reduction models.

  ## Parameters

  - `model_type` - Type of model (:pca, :normalization, :calibration)
  - `model_params` - Model parameters to share
  - `opts` - Additional options:
    - `:ttl` - Time to live in seconds (default: 3600)
    - `:version` - Model version

  ## Returns

  `:ok` or `{:error, reason}`

  ## Examples

      {:ok, pca_result} = Reduction.pca_reduce(data, 10)
      :ok = BlackboardAdapter.share_model(:pca, %{
        components: pca_result.components,
        explained_variance: pca_result.explained_variance
      })

  """
  @spec share_model(atom(), map(), keyword()) :: :ok | {:error, term()}
  def share_model(model_type, model_params, opts \\ []) do
    if available?() do
      GenServer.call(__MODULE__, {:share_model, model_type, model_params, opts}, 15_000)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Retrieve a shared model from the blackboard.

  ## Parameters

  - `model_type` - Type of model to retrieve
  - `opts` - Query options:
    - `:version` - Specific version to retrieve
    - `:latest` - Get latest version (default: true)

  ## Returns

  `{:ok, model_params}` or `{:error, reason}`

  """
  @spec get_model(atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_model(model_type, opts \\ []) do
    if available?() do
      GenServer.call(__MODULE__, {:get_model, model_type, opts}, 15_000)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Handle a preprocessing request from the blackboard.

  Processes incoming requests and publishes results back.

  ## Parameters

  - `request` - The preprocessing request
  - `handler_fn` - Function to process the request

  ## Returns

  `:ok` or `{:error, reason}`

  """
  @spec handle_request(map(), (map() -> {:ok, map()} | {:error, term()})) ::
          :ok | {:error, term()}
  def handle_request(request, handler_fn) do
    if available?() do
      GenServer.call(__MODULE__, {:handle_request, request, handler_fn}, 15_000)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Broadcast algorithm statistics.

  Publishes performance metrics and statistics for monitoring.

  ## Parameters

  - `stats` - Statistics map containing metrics
  - `opts` - Additional options

  ## Examples

      :ok = BlackboardAdapter.broadcast_statistics(%{
        preprocessing_count: 150,
        avg_processing_time_ms: 12.5,
        error_rate: 0.02
      })

  """
  @spec broadcast_statistics(map(), keyword()) :: :ok | {:error, term()}
  def broadcast_statistics(stats, opts \\ []) do
    if available?() do
      GenServer.call(__MODULE__, {:broadcast_statistics, stats, opts}, 15_000)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Get current adapter statistics.

  ## Returns

  Map of current statistics

  """
  @spec get_statistics() :: map()
  def get_statistics do
    if Process.whereis(__MODULE__) do
      GenServer.call(__MODULE__, :get_statistics, 15_000)
    else
      %{adapter_running: false}
    end
  end

  @doc """
  Execute preprocessing and publish result atomically.

  Convenience function that runs a preprocessing function and
  automatically publishes the result to the blackboard.

  ## Parameters

  - `preprocessing_fn` - Function that returns {:ok, result} | {:error, reason}
  - `algorithm_name` - Name of the algorithm for tracking
  - `opts` - Additional options

  ## Returns

  The result of the preprocessing function

  ## Examples

      {:ok, result} = BlackboardAdapter.preprocess_and_publish(
        fn -> Preprocessing.normalize(data, :zscore) end,
        :normalize,
        correlation_id: "req-123"
      )

  """
  @spec preprocess_and_publish(
          (-> {:ok, term()} | {:error, term()}),
          atom(),
          keyword()
        ) :: {:ok, term()} | {:error, term()}
  def preprocess_and_publish(preprocessing_fn, algorithm_name, opts \\ []) do
    start_time = System.monotonic_time(:microsecond)

    case preprocessing_fn.() do
      {:ok, result} = success ->
        end_time = System.monotonic_time(:microsecond)

        # Publish result asynchronously
        if available?() do
          spawn(fn ->
            publish_result(
              :preprocessing,
              %{
                algorithm: algorithm_name,
                result: result,
                processing_time_us: end_time - start_time
              },
              opts
            )
          end)
        end

        success

      {:error, _reason} = error ->
        error
    end
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    state = %{
      blackboard_available: available?(),
      subscriptions: [],
      pending_requests: %{},
      statistics: %{
        published_count: 0,
        received_requests: 0,
        shared_models: 0,
        errors: 0
      },
      configuration: build_configuration(opts)
    }

    # Auto-subscribe if enabled and blackboard available
    if state.configuration.auto_subscribe and state.blackboard_available do
      schedule_auto_subscribe()
    end

    # Schedule statistics publishing
    if state.configuration.statistics_interval > 0 do
      schedule_statistics_publish(state.configuration.statistics_interval)
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:publish_result, result_type, result, opts}, _from, state) do
    topic = get_topic(result_type)
    message = build_message(:result, result, opts)

    case publish_to_blackboard(topic, message) do
      :ok ->
        new_stats = update_statistics(state.statistics, :published)
        {:reply, :ok, %{state | statistics: new_stats}}

      {:error, reason} ->
        new_stats = update_statistics(state.statistics, :error)
        {:reply, {:error, reason}, %{state | statistics: new_stats}}
    end
  end

  @impl true
  def handle_call({:subscribe, topic_key}, _from, state) do
    topic = Map.get(@topics, topic_key)

    if topic do
      case subscribe_to_blackboard(topic) do
        :ok ->
          new_subscriptions = [topic | state.subscriptions] |> Enum.uniq()
          {:reply, :ok, %{state | subscriptions: new_subscriptions}}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    else
      {:reply, {:error, {:unknown_topic, topic_key}}, state}
    end
  end

  @impl true
  def handle_call({:unsubscribe, topic_key}, _from, state) do
    topic = Map.get(@topics, topic_key)

    if topic do
      case unsubscribe_from_blackboard(topic) do
        :ok ->
          new_subscriptions = Enum.reject(state.subscriptions, &(&1 == topic))
          {:reply, :ok, %{state | subscriptions: new_subscriptions}}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    else
      {:reply, {:error, {:unknown_topic, topic_key}}, state}
    end
  end

  @impl true
  def handle_call({:share_model, model_type, model_params, opts}, _from, state) do
    message =
      build_message(
        :model_update,
        %{
          model_type: model_type,
          params: model_params,
          version: Keyword.get(opts, :version, "1.0.0"),
          ttl: Keyword.get(opts, :ttl, 3600)
        },
        opts
      )

    case publish_to_blackboard(@topics.models, message) do
      :ok ->
        new_stats = Map.update!(state.statistics, :shared_models, &(&1 + 1))
        {:reply, :ok, %{state | statistics: new_stats}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_model, model_type, opts}, _from, state) do
    case query_blackboard(@topics.models, %{model_type: model_type}, opts) do
      {:ok, [model | _]} ->
        {:reply, {:ok, model.params}, state}

      {:ok, []} ->
        {:reply, {:error, :model_not_found}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:handle_request, request, handler_fn}, _from, state) do
    new_stats = update_statistics(state.statistics, :request)

    case handler_fn.(request) do
      {:ok, result} ->
        # Publish result back
        correlation_id = Map.get(request, :correlation_id, generate_correlation_id())
        publish_result(:preprocessing, result, correlation_id: correlation_id)
        {:reply, :ok, %{state | statistics: new_stats}}

      {:error, reason} ->
        {:reply, {:error, reason}, %{state | statistics: new_stats}}
    end
  end

  @impl true
  def handle_call({:broadcast_statistics, stats, _opts}, _from, state) do
    message = build_message(:statistics_update, stats, [])

    case publish_to_blackboard(@topics.statistics, message) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    {:reply, state.statistics, state}
  end

  @impl true
  def handle_info(:auto_subscribe, state) do
    if state.blackboard_available do
      # Subscribe to request topics
      subscribe_to_blackboard(@topics.preprocessing_requests)
      {:noreply, %{state | subscriptions: [@topics.preprocessing_requests | state.subscriptions]}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:publish_statistics, state) do
    if state.blackboard_available do
      broadcast_statistics(state.statistics, [])
    end

    schedule_statistics_publish(state.configuration.statistics_interval)
    {:noreply, state}
  end

  @impl true
  def handle_info({:blackboard_message, topic, message}, state) do
    handle_blackboard_message(topic, message)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec build_configuration(keyword()) :: map()
  defp build_configuration(opts) do
    %{
      auto_subscribe: Keyword.get(opts, :auto_subscribe, true),
      statistics_interval: Keyword.get(opts, :statistics_interval, 60_000),
      buffer_size: Keyword.get(opts, :buffer_size, 100)
    }
  end

  @spec schedule_auto_subscribe() :: reference()
  defp schedule_auto_subscribe do
    Process.send_after(self(), :auto_subscribe, 1000)
  end

  @spec schedule_statistics_publish(pos_integer()) :: reference()
  defp schedule_statistics_publish(interval) do
    Process.send_after(self(), :publish_statistics, interval)
  end

  @spec get_topic(atom()) :: String.t()
  defp get_topic(:preprocessing), do: @topics.preprocessing_results
  defp get_topic(:reduction), do: @topics.reduction_results
  defp get_topic(:calibration), do: @topics.calibration_results
  defp get_topic(:statistics), do: @topics.statistics
  defp get_topic(:models), do: @topics.models
  defp get_topic(_), do: @topics.preprocessing_results

  @spec build_message(event_type(), map(), keyword()) :: blackboard_message()
  defp build_message(type, payload, opts) do
    %{
      type: type,
      source: "prismatic_algorithms",
      timestamp: DateTime.utc_now(),
      payload: payload,
      correlation_id: Keyword.get(opts, :correlation_id, generate_correlation_id()),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @spec publish_to_blackboard(String.t(), blackboard_message()) :: :ok | {:error, term()}
  defp publish_to_blackboard(topic, message) do
    if Code.ensure_loaded?(PrismaticBlackboard) do
      try do
        # Try using put if publish is not available
        if function_exported?(PrismaticBlackboard, :publish, 2) do
          apply(PrismaticBlackboard, :publish, [topic, message])
        else
          frame = %{
            id: message.correlation_id,
            type: to_string(message.type),
            content: message.payload,
            metadata:
              Map.merge(message.metadata, %{
                source: message.source,
                timestamp: message.timestamp
              })
          }

          case PrismaticBlackboard.put(PrismaticBlackboard, frame) do
            :ok -> :ok
            {:error, reason} -> {:error, reason}
          end
        end
      rescue
        e -> {:error, {:blackboard_error, Exception.message(e)}}
      end
    else
      {:error, :blackboard_not_loaded}
    end
  end

  @spec subscribe_to_blackboard(String.t()) :: :ok | {:error, term()}
  defp subscribe_to_blackboard(topic) do
    if Code.ensure_loaded?(PrismaticBlackboard) and
         function_exported?(PrismaticBlackboard, :subscribe, 2) do
      try do
        apply(PrismaticBlackboard, :subscribe, [topic, self()])
      rescue
        e -> {:error, {:subscription_error, Exception.message(e)}}
      end
    else
      # Subscription not supported, but not an error
      :ok
    end
  end

  @spec unsubscribe_from_blackboard(String.t()) :: :ok | {:error, term()}
  defp unsubscribe_from_blackboard(topic) do
    if Code.ensure_loaded?(PrismaticBlackboard) and
         function_exported?(PrismaticBlackboard, :unsubscribe, 2) do
      try do
        apply(PrismaticBlackboard, :unsubscribe, [topic, self()])
      rescue
        e -> {:error, {:unsubscription_error, Exception.message(e)}}
      end
    else
      :ok
    end
  end

  @spec query_blackboard(String.t(), map(), keyword()) :: {:ok, [map()]} | {:error, term()}
  defp query_blackboard(topic, filter, opts) do
    if Code.ensure_loaded?(PrismaticBlackboard) do
      try do
        _time_window = Keyword.get(opts, :time_window, 3600)

        case PrismaticBlackboard.query(PrismaticBlackboard, %{topic: topic, filter: filter}, []) do
          {:ok, %{results: results}} -> {:ok, results}
          {:ok, results} when is_list(results) -> {:ok, results}
          {:error, reason} -> {:error, reason}
        end
      rescue
        e -> {:error, {:query_error, Exception.message(e)}}
      end
    else
      {:error, :blackboard_not_loaded}
    end
  end

  @spec handle_blackboard_message(String.t(), map()) :: :ok
  defp handle_blackboard_message(topic, message) do
    if topic == @topics.preprocessing_requests do
      handle_preprocessing_request(message)
    else
      :ok
    end
  end

  @spec handle_preprocessing_request(map()) :: :ok
  defp handle_preprocessing_request(request) do
    # Process preprocessing request
    case Map.get(request, :algorithm) do
      :normalize ->
        data = Map.get(request, :data)
        method = Map.get(request, :method, :zscore)

        if data do
          case Preprocessing.normalize(data, method) do
            {:ok, result} ->
              publish_result(
                :preprocessing,
                %{
                  algorithm: :normalize,
                  result: result,
                  request_id: Map.get(request, :correlation_id)
                }, correlation_id: Map.get(request, :correlation_id))

            {:error, _reason} ->
              :ok
          end
        end

      _ ->
        :ok
    end
  end

  @spec update_statistics(map(), atom()) :: map()
  defp update_statistics(stats, :published) do
    Map.update!(stats, :published_count, &(&1 + 1))
  end

  defp update_statistics(stats, :request) do
    Map.update!(stats, :received_requests, &(&1 + 1))
  end

  defp update_statistics(stats, :error) do
    Map.update!(stats, :errors, &(&1 + 1))
  end

  @spec generate_correlation_id() :: String.t()
  defp generate_correlation_id do
    "alg_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end
end
