defmodule PrismaticApi.Plugins.MiddlewareChain do
  @moduledoc """
  Composable middleware chain for request processing.

  Provides a flexible middleware system inspired by Plug but with
  additional features like conditional execution, error handling,
  and middleware composition.

  ## Features

  - **Composable**: Chain multiple middlewares together
  - **Conditional**: Execute middleware based on conditions
  - **Error Handling**: Unified error handling across the chain
  - **Metrics**: Built-in timing and metrics collection
  - **Debugging**: Middleware execution tracing

  ## Usage

  ```elixir
  # Define a middleware
  defmodule AuthMiddleware do
    use PrismaticApi.Plugins.Middleware

    @impl true
    def call(conn, opts) do
      # Authentication logic
      {:ok, conn}
    end
  end

  # Build a chain
  chain = MiddlewareChain.new()
  |> MiddlewareChain.add(AuthMiddleware)
  |> MiddlewareChain.add(RateLimitMiddleware, limit: 100)
  |> MiddlewareChain.add(LoggingMiddleware)

  # Execute
  {:ok, conn} = MiddlewareChain.execute(chain, conn)
  ```
  """

  @type middleware ::
          module()
          | {module(), keyword()}
          | (Plug.Conn.t() -> {:ok, Plug.Conn.t()} | {:error, term()})
  @type chain :: %__MODULE__{
          middlewares: [middleware_entry()],
          error_handler: error_handler(),
          metrics_enabled: boolean()
        }
  @type middleware_entry :: %{
          middleware: middleware(),
          options: keyword(),
          condition: condition() | nil,
          name: String.t()
        }
  @type condition :: (Plug.Conn.t() -> boolean())
  @type error_handler :: (Plug.Conn.t(), term() -> Plug.Conn.t())

  defstruct middlewares: [],
            error_handler: nil,
            metrics_enabled: true

  @type t :: %__MODULE__{
          middlewares: [middleware_entry()],
          error_handler: error_handler() | nil,
          metrics_enabled: boolean()
        }

  # Public API

  @doc """
  Creates a new empty middleware chain.
  """
  @spec new(keyword()) :: chain()
  def new(opts \\ []) do
    %__MODULE__{
      middlewares: [],
      error_handler: Keyword.get(opts, :error_handler),
      metrics_enabled: Keyword.get(opts, :metrics_enabled, true)
    }
  end

  @doc """
  Adds a middleware to the chain.

  ## Options

  - `:name` - Name for identification and debugging
  - `:condition` - Function that returns boolean to conditionally execute
  - Any other options are passed to the middleware
  """
  @spec add(chain(), middleware(), keyword()) :: chain()
  def add(%__MODULE__{} = chain, middleware, opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, middleware_name(middleware))
    {condition, opts} = Keyword.pop(opts, :condition, nil)

    entry = %{
      middleware: middleware,
      options: opts,
      condition: condition,
      name: name
    }

    %{chain | middlewares: chain.middlewares ++ [entry]}
  end

  @doc """
  Adds a middleware at a specific position.
  """
  @spec insert_at(chain(), pos_integer(), middleware(), keyword()) :: chain()
  def insert_at(%__MODULE__{} = chain, index, middleware, opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, middleware_name(middleware))
    {condition, opts} = Keyword.pop(opts, :condition, nil)

    entry = %{
      middleware: middleware,
      options: opts,
      condition: condition,
      name: name
    }

    middlewares = List.insert_at(chain.middlewares, index, entry)
    %{chain | middlewares: middlewares}
  end

  @doc """
  Removes a middleware by name.
  """
  @spec remove(chain(), String.t()) :: chain()
  def remove(%__MODULE__{} = chain, name) do
    middlewares = Enum.reject(chain.middlewares, &(&1.name == name))
    %{chain | middlewares: middlewares}
  end

  @doc """
  Sets the error handler for the chain.
  """
  @spec set_error_handler(chain(), error_handler()) :: chain()
  def set_error_handler(%__MODULE__{} = chain, handler) do
    %{chain | error_handler: handler}
  end

  @doc """
  Executes the middleware chain on a connection.
  """
  @spec execute(chain(), Plug.Conn.t()) :: {:ok, Plug.Conn.t()} | {:error, term()}
  def execute(%__MODULE__{} = chain, conn) do
    start_time = System.monotonic_time()

    result =
      Enum.reduce_while(chain.middlewares, {:ok, conn}, fn entry, {:ok, current_conn} ->
        if should_execute?(entry, current_conn) do
          case execute_middleware(entry, current_conn, chain.metrics_enabled) do
            {:ok, new_conn} ->
              {:cont, {:ok, new_conn}}

            {:halt, new_conn} ->
              {:halt, {:ok, new_conn}}

            {:error, reason} ->
              {:halt, {:error, {entry.name, reason}}}
          end
        else
          {:cont, {:ok, current_conn}}
        end
      end)

    duration = System.monotonic_time() - start_time

    if chain.metrics_enabled do
      emit_chain_metrics(chain, duration, result)
    end

    case result do
      {:ok, conn} ->
        {:ok, conn}

      {:error, {middleware_name, reason}} ->
        if chain.error_handler do
          {:ok, chain.error_handler.(conn, {middleware_name, reason})}
        else
          {:error, {middleware_name, reason}}
        end
    end
  end

  @doc """
  Executes the chain, raising on error.
  """
  @spec execute!(chain(), Plug.Conn.t()) :: Plug.Conn.t() | no_return()
  def execute!(%__MODULE__{} = chain, conn) do
    case execute(chain, conn) do
      {:ok, conn} ->
        conn

      {:error, {middleware, reason}} ->
        raise "Middleware #{middleware} failed: #{inspect(reason)}"
    end
  end

  @doc """
  Composes two chains into one.
  """
  @spec compose(chain(), chain()) :: chain()
  def compose(%__MODULE__{} = chain1, %__MODULE__{} = chain2) do
    %__MODULE__{
      middlewares: chain1.middlewares ++ chain2.middlewares,
      error_handler: chain2.error_handler || chain1.error_handler,
      metrics_enabled: chain1.metrics_enabled and chain2.metrics_enabled
    }
  end

  @doc """
  Returns the list of middleware names in the chain.
  """
  @spec middleware_names(chain()) :: [String.t()]
  def middleware_names(%__MODULE__{} = chain) do
    Enum.map(chain.middlewares, & &1.name)
  end

  # Private Functions

  defp should_execute?(%{condition: nil}, _conn), do: true
  defp should_execute?(%{condition: condition}, conn), do: condition.(conn)

  defp execute_middleware(entry, conn, metrics_enabled) do
    start_time = if metrics_enabled, do: System.monotonic_time(), else: nil

    result =
      case entry.middleware do
        fun when is_function(fun, 1) ->
          fun.(conn)

        fun when is_function(fun, 2) ->
          fun.(conn, entry.options)

        module when is_atom(module) ->
          if function_exported?(module, :call, 2) do
            module.call(conn, entry.options)
          else
            {:error, :invalid_middleware}
          end
      end

    if metrics_enabled and start_time do
      duration = System.monotonic_time() - start_time
      emit_middleware_metrics(entry.name, duration, result)
    end

    result
  rescue
    error in [RuntimeError, ArgumentError] ->
      {:error, error}
  end

  defp middleware_name(middleware) when is_atom(middleware) do
    middleware |> Module.split() |> List.last()
  end

  defp middleware_name(middleware) when is_function(middleware) do
    "anonymous_#{:erlang.phash2(middleware)}"
  end

  defp middleware_name({module, _opts}) when is_atom(module) do
    middleware_name(module)
  end

  defp emit_middleware_metrics(name, duration, result) do
    success = match?({:ok, _}, result) or match?({:halt, _}, result)

    :telemetry.execute(
      [:prismatic_api, :middleware, :execute],
      %{duration: duration},
      %{name: name, success: success}
    )
  end

  defp emit_chain_metrics(chain, duration, result) do
    success = match?({:ok, _}, result)

    :telemetry.execute(
      [:prismatic_api, :middleware_chain, :execute],
      %{duration: duration, middleware_count: length(chain.middlewares)},
      %{success: success}
    )
  end
end

defmodule PrismaticApi.Plugins.Middleware do
  @moduledoc """
  Behaviour for middleware modules.
  """

  @doc "Invoked for each request flowing through the middleware."
  @callback call(Plug.Conn.t(), keyword()) ::
              {:ok, Plug.Conn.t()} | {:halt, Plug.Conn.t()} | {:error, term()}

  @doc "Initialises middleware options at compile time (optional)."
  @callback init(keyword()) :: keyword()

  @optional_callbacks init: 1

  @doc """
  Adopts the `Middleware` behaviour and provides a default `init/1`
  implementation that returns its options unchanged.
  """
  @spec __using__(any()) :: Macro.t()
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticApi.Plugins.Middleware

      def init(opts), do: opts

      defoverridable init: 1
    end
  end
end
