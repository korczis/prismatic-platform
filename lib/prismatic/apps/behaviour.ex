defmodule Prismatic.Apps.Behaviour do
  @moduledoc """
  Defines the behaviour for all Prismatic Application modules.

  An Application is a functional unit within a Society that executes specific tasks.
  Each Application must provide prompts, execution logic, and result handling.
  """

  @type params :: map()
  @type result :: {:ok, any()} | {:error, term()}
  @type prompt :: %{
    id: String.t(),
    name: String.t(),
    description: String.t(),
    template: String.t(),
    parameters: [parameter()],
    examples: [map()]
  }
  @type parameter :: %{
    name: String.t(),
    type: :string | :integer | :float | :boolean | :list | :map,
    required: boolean(),
    default: any(),
    description: String.t(),
    validation: map()
  }

  @doc """
  Returns application metadata including name, description, and capabilities.
  """
  @callback metadata() :: %{
    name: String.t(),
    description: String.t(),
    category: atom(),
    icon: String.t(),
    version: String.t(),
    author: String.t(),
    tags: [String.t()]
  }

  @doc """
  Lists all available prompts for this application.
  """
  @callback list_prompts() :: [prompt()]

  @doc """
  Retrieves a specific prompt by ID.
  """
  @callback get_prompt(prompt_id :: String.t()) :: {:ok, prompt()} | {:error, :not_found}

  @doc """
  Validates parameters for a prompt execution.
  """
  @callback validate_params(prompt_id :: String.t(), params()) :: :ok | {:error, term()}

  @doc """
  Executes a prompt with the given parameters.
  """
  @callback execute(prompt_id :: String.t(), params()) :: result()

  @doc """
  Renders the execution result for display in the UI.
  """
  @callback render_result(result :: any()) :: %{
    type: :text | :markdown | :json | :html | :chart | :table,
    content: any(),
    metadata: map()
  }

  @doc """
  Returns the execution history for this application.
  """
  @callback get_history(limit :: non_neg_integer()) :: [%{
    id: String.t(),
    prompt_id: String.t(),
    params: params(),
    result: any(),
    executed_at: DateTime.t(),
    duration_ms: non_neg_integer()
  }]

  @doc """
  Cleans up any resources used by the application.
  """
  @callback cleanup() :: :ok

  @doc """
  Optional callback for handling real-time updates during execution.
  """
  @callback handle_progress(progress :: map()) :: :ok

  @optional_callbacks [handle_progress: 1, cleanup: 0]

  defmacro __using__(opts) do
    quote do
      @behaviour Prismatic.Apps.Behaviour

      require Logger
      alias Prismatic.PromptHub

      @app_id Keyword.get(unquote(opts), :app_id, __MODULE__ |> Module.split() |> List.last() |> Macro.underscore())
      @society Keyword.get(unquote(opts), :society, :unknown)

      # Public API

      def run(prompt_id, params \\ %{}) do
        with :ok <- validate_params(prompt_id, params),
             {:ok, prompt} <- get_prompt(prompt_id) do
          start_time = System.monotonic_time(:millisecond)

          result = execute(prompt_id, params)

          duration = System.monotonic_time(:millisecond) - start_time
          log_execution(prompt_id, params, result, duration)

          result
        else
          {:error, reason} -> {:error, reason}
        end
      end

      def run!(prompt_id, params \\ %{}) do
        case run(prompt_id, params) do
          {:ok, result} -> result
          {:error, reason} -> raise "Execution failed: #{inspect(reason)}"
        end
      end

      # Helper functions

      defp log_execution(prompt_id, params, result, duration) do
        Logger.info("""
        Application execution completed:
          App: #{@app_id}
          Prompt: #{prompt_id}
          Duration: #{duration}ms
          Success: #{match?({:ok, _}, result)}
        """)

        # Store in execution history
        history_entry = %{
          id: Ecto.UUID.generate(),
          app_id: @app_id,
          prompt_id: prompt_id,
          params: params,
          result: result,
          executed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          duration_ms: duration
        }

        # You can implement persistent storage here
        :ok
      end

      # Default implementations

      @impl Prismatic.Apps.Behaviour
      def validate_params(prompt_id, params) do
        case get_prompt(prompt_id) do
          {:ok, prompt} ->
            validate_prompt_params(prompt.parameters, params)
          {:error, _} = error ->
            error
        end
      end

      @impl Prismatic.Apps.Behaviour
      def render_result(result) do
        %{
          type: :json,
          content: result,
          metadata: %{
            rendered_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }
        }
      end

      @impl Prismatic.Apps.Behaviour
      def get_history(limit \\ 100) do
        # Default implementation - override for persistent storage
        []
      end

      @impl Prismatic.Apps.Behaviour
      def cleanup do
        :ok
      end

      # Private helpers

      defp validate_prompt_params(parameters, params) do
        Enum.reduce_while(parameters, :ok, fn param, _acc ->
          case validate_parameter(param, Map.get(params, param.name)) do
            :ok -> {:cont, :ok}
            error -> {:halt, error}
          end
        end)
      end

      defp validate_parameter(%{required: true} = param, nil) do
        {:error, "Required parameter '#{param.name}' is missing"}
      end

      defp validate_parameter(%{type: type} = param, value) when not is_nil(value) do
        if valid_type?(type, value) do
          :ok
        else
          {:error, "Parameter '#{param.name}' must be of type #{type}"}
        end
      end

      defp validate_parameter(_param, _value), do: :ok

      defp valid_type?(:string, value), do: is_binary(value)
      defp valid_type?(:integer, value), do: is_integer(value)
      defp valid_type?(:float, value), do: is_float(value) or is_integer(value)
      defp valid_type?(:boolean, value), do: is_boolean(value)
      defp valid_type?(:list, value), do: is_list(value)
      defp valid_type?(:map, value), do: is_map(value)
      defp valid_type?(_, _), do: false

      defoverridable [validate_params: 2, render_result: 1, get_history: 1, cleanup: 0]
    end
  end
end
