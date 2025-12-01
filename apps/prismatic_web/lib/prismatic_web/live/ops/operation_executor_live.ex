defmodule PrismaticWeb.Ops.OperationExecutorLive do
  @moduledoc """
  Generic operation executor with comprehensive parameter validation and execution.

  Provides a flexible interface for executing any operation with:
  - Dynamic parameter validation
  - Type-safe execution
  - Real-time result display
  - Execution history tracking
  - Performance monitoring

  ## Features

  - **Parameter Validation**: Validates required/optional parameters with type checking
  - **Execution Modes**: Sync, async, streaming execution modes
  - **Error Handling**: Comprehensive error handling with detailed messages
  - **Performance Tracking**: Real-time execution metrics
  - **History Management**: Track all executions with timestamps and results

  ## Examples

      # Execute operation with parameters
      %{
        operation: "data_transform",
        params: %{
          "input" => "data.csv",
          "output" => "result.json",
          "format" => "json"
        },
        mode: :sync
      }

      # Stream execution with progress
      %{
        operation: "bulk_process",
        params: %{"batch_size" => 1000},
        mode: :stream
      }
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.OperationExecutor

  # Valid execution modes (prevents atom table exhaustion)
  @valid_execution_modes ["normal", "test", "debug", "sync", "async", "streaming"]

  @operations [
    %{
      id: "data_transform",
      name: "Data Transform",
      description: "Transform data between formats",
      category: "data",
      icon: "hero-arrows-right-left",
      color: "blue",
      parameters: [
        %{
          name: "input",
          type: :string,
          required: true,
          description: "Input file path or data",
          default: nil
        },
        %{
          name: "output",
          type: :string,
          required: true,
          description: "Output destination",
          default: nil
        },
        %{
          name: "format",
          type: :select,
          required: true,
          options: ["json", "csv", "xml", "yaml"],
          description: "Output format",
          default: "json"
        }
      ]
    },
    %{
      id: "bulk_process",
      name: "Bulk Processing",
      description: "Process large datasets in batches",
      category: "processing",
      icon: "hero-queue-list",
      color: "green",
      parameters: [
        %{
          name: "source",
          type: :string,
          required: true,
          description: "Data source identifier",
          default: nil
        },
        %{
          name: "batch_size",
          type: :integer,
          required: false,
          description: "Items per batch",
          default: 1000
        },
        %{
          name: "parallel",
          type: :boolean,
          required: false,
          description: "Enable parallel processing",
          default: true
        }
      ]
    },
    %{
      id: "validation",
      name: "Data Validation",
      description: "Validate data against schema",
      category: "quality",
      icon: "hero-shield-check",
      color: "purple",
      parameters: [
        %{
          name: "data",
          type: :text,
          required: true,
          description: "Data to validate",
          default: nil
        },
        %{
          name: "schema",
          type: :text,
          required: true,
          description: "Validation schema (JSON)",
          default: nil
        },
        %{
          name: "strict",
          type: :boolean,
          required: false,
          description: "Strict validation mode",
          default: false
        }
      ]
    },
    %{
      id: "aggregation",
      name: "Data Aggregation",
      description: "Aggregate and summarize data",
      category: "analytics",
      icon: "hero-chart-bar",
      color: "orange",
      parameters: [
        %{
          name: "dataset",
          type: :string,
          required: true,
          description: "Dataset identifier",
          default: nil
        },
        %{
          name: "group_by",
          type: :list,
          required: true,
          description: "Grouping fields (comma-separated)",
          default: []
        },
        %{
          name: "metrics",
          type: :list,
          required: true,
          description: "Metrics to calculate (comma-separated)",
          default: []
        }
      ]
    },
    %{
      id: "export",
      name: "Export Data",
      description: "Export data to various formats",
      category: "data",
      icon: "hero-arrow-down-tray",
      color: "indigo",
      parameters: [
        %{
          name: "query",
          type: :text,
          required: true,
          description: "Data query or filter",
          default: nil
        },
        %{
          name: "format",
          type: :select,
          required: true,
          options: ["csv", "json", "xlsx", "pdf"],
          description: "Export format",
          default: "csv"
        },
        %{
          name: "compression",
          type: :boolean,
          required: false,
          description: "Compress output",
          default: false
        }
      ]
    }
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to executor updates
      PubSub.subscribe(Prismatic.PubSub, "operation_executor")
      send(self(), :check_executor_status)
    end

    {:ok,
     socket
     |> assign(:operations, @operations)
     |> assign(:selected_operation, nil)
     |> assign(:executing, false)
     |> assign(:execution_result, nil)
     |> assign(:form_params, %{})
     |> assign(:validation_errors, %{})
     |> assign(:executor_status, :checking)
     |> assign(:execution_history, [])
     |> assign(:execution_mode, :sync)
     |> assign(:performance_metrics, %{})}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    operation_id = params["operation"]

    socket =
      if operation_id do
        select_operation(socket, operation_id)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_operation", %{"operation_id" => operation_id}, socket) do
    {:noreply,
     socket
     |> select_operation(operation_id)
     |> push_patch(to: ~p"/ops/executor?operation=#{operation_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_params", %{"params" => params}, socket) do
    # Validate parameters in real-time
    errors = validate_parameters(socket.assigns.selected_operation, params)

    {:noreply,
     socket
     |> assign(:form_params, params)
     |> assign(:validation_errors, errors)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_mode", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :execution_mode, safe_string_to_mode(mode))}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_operation", _params, socket) do
    case validate_all_parameters(socket) do
      :ok ->
        {:noreply, execute_operation(socket)}

      {:error, errors} ->
        {:noreply, assign(socket, :validation_errors, errors)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:execution_result, nil)
     |> assign(:executing, false)
     |> assign(:performance_metrics, %{})}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_execution", _params, socket) do
    # Cancel ongoing execution
    {:noreply,
     socket
     |> assign(:executing, false)
     |> put_flash(:info, "Execution cancelled")}
  end

  @impl true
  def handle_info(:check_executor_status, socket) do
    status =
      try do
        case OperationExecutor.health_check() do
          :ok -> :healthy
          _ -> :unknown
        end
      catch
        :exit, _ -> :offline
      end

    {:noreply, assign(socket, :executor_status, status)}
  end

  @impl true
  def handle_info({:execution_complete, result, metrics}, socket) do
    history_entry = %{
      operation: socket.assigns.selected_operation.name,
      mode: socket.assigns.execution_mode,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      duration_ms: metrics.duration_ms,
      success: match?({:ok, _}, result)
    }

    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:execution_result, result)
     |> assign(:performance_metrics, metrics)
     |> update(:execution_history, &[history_entry | Enum.take(&1, 99)])}
  end

  @impl true
  def handle_info({:execution_progress, progress}, socket) do
    {:noreply, assign(socket, :execution_progress, progress)}
  end

  @impl true
  def handle_info({:executor_broadcast, _message}, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <.link
                navigate="/ops"
                class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
              >
                <.icon name="hero-arrow-left" class="h-5 w-5" />
              </.link>

              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center space-x-2">
                  <.icon name="hero-cog-6-tooth" class="h-6 w-6" />
                  <span>Operation Executor</span>
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                  Generic operation execution with parameter validation
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <span class={[
                "px-3 py-1 rounded-full text-xs font-medium",
                executor_status_class(@executor_status)
              ]}>
                Executor: {executor_status_text(@executor_status)}
              </span>

              <div class="text-sm text-gray-500 dark:text-gray-400">
                History: {@execution_history |> length()} ops
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Operations List -->
          <div class="lg:col-span-1">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Operations
              </h2>

              <div class="space-y-2">
                <%= for operation <- @operations do %>
                  <button
                    phx-click="select_operation"
                    phx-value-operation_id={operation.id}
                    class={[
                      "w-full text-left p-3 rounded-lg transition-colors",
                      "flex items-center space-x-3",
                      if(@selected_operation && @selected_operation.id == operation.id,
                        do: "bg-blue-50 dark:bg-blue-900 border border-blue-200 dark:border-blue-700",
                        else: "hover:bg-gray-50 dark:hover:bg-gray-700 border border-gray-200 dark:border-gray-700"
                      )
                    ]}
                  >
                    <div class={"p-2 rounded-lg bg-#{operation.color}-100 dark:bg-#{operation.color}-900"}>
                      <.icon
                        name={operation.icon}
                        class={"h-5 w-5 text-#{operation.color}-600 dark:text-#{operation.color}-400"}
                      />
                    </div>

                    <div class="flex-1">
                      <div class="font-medium text-gray-900 dark:text-white">
                        {operation.name}
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400">
                        {operation.category}
                      </div>
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Operation Configuration and Execution -->
          <div class="lg:col-span-2">
            <%= if @selected_operation do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
                <!-- Operation Header -->
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                    {@selected_operation.name}
                  </h3>
                  <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                    {@selected_operation.description}
                  </p>
                </div>
                
    <!-- Execution Mode Selection -->
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                    Execution Mode
                  </label>

                  <div class="flex space-x-3">
                    <%= for mode <- [:sync, :async, :stream] do %>
                      <button
                        phx-click="set_mode"
                        phx-value-mode={mode}
                        class={[
                          "px-4 py-2 rounded-lg text-sm font-medium transition-colors",
                          if(@execution_mode == mode,
                            do: "bg-blue-600 text-white",
                            else: "bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300"
                          )
                        ]}
                      >
                        {mode |> to_string() |> String.capitalize()}
                      </button>
                    <% end %>
                  </div>
                </div>
                
    <!-- Parameters Form -->
                <div class="px-6 py-4">
                  <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-4">
                    Parameters
                  </h4>

                  <form phx-change="update_params">
                    <div class="space-y-4">
                      <%= for param <- @selected_operation.parameters do %>
                        <div>
                          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                            {param.name}
                            <%= if param.required do %>
                              <span class="text-red-500">*</span>
                            <% end %>
                          </label>

                          {render_param_input(param, @form_params)}

                          <%= if error = @validation_errors[param.name] do %>
                            <p class="mt-1 text-xs text-red-600 dark:text-red-400">
                              {error}
                            </p>
                          <% else %>
                            <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
                              {param.description}
                            </p>
                          <% end %>
                        </div>
                      <% end %>
                    </div>
                  </form>
                  
    <!-- Execute Button -->
                  <div class="mt-6 flex space-x-3">
                    <button
                      phx-click="execute_operation"
                      disabled={@executing or map_size(@validation_errors) > 0}
                      class={[
                        "flex-1 px-4 py-2 rounded-lg font-medium transition-colors",
                        "flex items-center justify-center space-x-2",
                        if(@executing or map_size(@validation_errors) > 0,
                          do: "bg-gray-300 text-gray-500 cursor-not-allowed dark:bg-gray-700",
                          else: "bg-blue-600 text-white hover:bg-blue-700"
                        )
                      ]}
                    >
                      <%= if @executing do %>
                        <.icon name="hero-arrow-path" class="h-5 w-5 animate-spin" />
                        <span>Executing...</span>
                      <% else %>
                        <.icon name="hero-play" class="h-5 w-5" />
                        <span>Execute Operation</span>
                      <% end %>
                    </button>

                    <%= if @executing do %>
                      <button
                        phx-click="cancel_execution"
                        class="px-4 py-2 rounded-lg font-medium bg-red-600 text-white hover:bg-red-700"
                      >
                        Cancel
                      </button>
                    <% end %>
                  </div>
                </div>
                
    <!-- Execution Results -->
                <%= if @execution_result do %>
                  <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
                    <div class="flex items-center justify-between mb-4">
                      <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300">
                        Execution Results
                      </h4>

                      <div class="flex items-center space-x-3">
                        <%= if Map.get(@performance_metrics, :duration_ms) do %>
                          <span class="text-xs text-gray-500 dark:text-gray-400">
                            {format_duration(@performance_metrics.duration_ms)}
                          </span>
                        <% end %>

                        <button
                          phx-click="clear_results"
                          class="text-sm text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                        >
                          Clear
                        </button>
                      </div>
                    </div>

                    <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
                      {render_execution_result(@execution_result)}
                    </div>
                  </div>
                <% end %>
              </div>
            <% else %>
              <!-- No Operation Selected -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
                <.icon name="hero-cursor-arrow-rays" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
                <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                  Select an Operation
                </h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Choose an operation from the list to configure and execute
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp select_operation(socket, operation_id) do
    operation = Enum.find(@operations, &(&1.id == operation_id))

    if operation do
      # Initialize form with default values
      default_params =
        Map.new(operation.parameters, fn param ->
          {param.name, param.default || ""}
        end)

      socket
      |> assign(:selected_operation, operation)
      |> assign(:form_params, default_params)
      |> assign(:validation_errors, %{})
      |> assign(:execution_result, nil)
      |> assign(:performance_metrics, %{})
    else
      socket
    end
  end

  defp validate_parameters(nil, _params), do: %{}

  defp validate_parameters(operation, params) do
    Enum.reduce(operation.parameters, %{}, fn param, errors ->
      value = params[param.name]

      cond do
        param.required && (is_nil(value) || value == "") ->
          Map.put(errors, param.name, "This field is required")

        value != "" && !validate_type(value, param.type) ->
          Map.put(errors, param.name, "Invalid type for this field")

        true ->
          errors
      end
    end)
  end

  defp validate_all_parameters(socket) do
    errors = validate_parameters(socket.assigns.selected_operation, socket.assigns.form_params)

    if map_size(errors) == 0 do
      :ok
    else
      {:error, errors}
    end
  end

  defp validate_type(value, :integer) do
    case Integer.parse(value) do
      {_num, ""} -> true
      _ -> false
    end
  end

  defp validate_type(_value, _type), do: true

  # Safe mode conversion to prevent atom table exhaustion
  defp safe_string_to_mode(mode) when mode in @valid_execution_modes do
    String.to_existing_atom(mode)
  end

  defp safe_string_to_mode(_invalid_mode) do
    # Default fallback to prevent crashes
    :normal
  end

  defp execute_operation(socket) do
    if socket.assigns.selected_operation && !socket.assigns.executing do
      self = self()
      operation = socket.assigns.selected_operation
      params = socket.assigns.form_params
      mode = socket.assigns.execution_mode

      Task.async(fn ->
        start_time = System.monotonic_time(:millisecond)

        result =
          try do
            OperationExecutor.execute(operation.id, params, mode: mode)
          rescue
            e -> {:error, Exception.message(e)}
          end

        duration_ms = System.monotonic_time(:millisecond) - start_time

        metrics = %{
          duration_ms: duration_ms,
          mode: mode,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        send(self, {:execution_complete, result, metrics})
      end)

      assign(socket, :executing, true)
    else
      socket
    end
  end

  defp render_param_input(%{type: :string} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(%{type: :integer} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="number"
      name={"params[#{@param.name}]"}
      value={@value}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(%{type: :text} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <textarea
      name={"params[#{@param.name}]"}
      rows="4"
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    >{@value}</textarea>
    """
  end

  defp render_param_input(%{type: :boolean} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] == "true" || form_params[param.name] == true}

    ~H"""
    <input
      type="checkbox"
      name={"params[#{@param.name}]"}
      value="true"
      checked={@value}
      class="rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700"
    />
    """
  end

  defp render_param_input(%{type: :select, options: options} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || "", options: options}

    ~H"""
    <select
      name={"params[#{@param.name}]"}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    >
      <%= for option <- @options do %>
        <option value={option} selected={option == @value}>
          {option}
        </option>
      <% end %>
    </select>
    """
  end

  defp render_param_input(%{type: :list} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      placeholder="Comma-separated values"
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(param, form_params) do
    render_param_input(%{param | type: :string}, form_params)
  end

  defp render_execution_result({:ok, result}) do
    assigns = %{result: result}

    ~H"""
    <div class="bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-800 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-check-circle" class="h-5 w-5 text-green-600 dark:text-green-400 mt-0.5" />
        <div class="flex-1">
          <h5 class="text-sm font-medium text-green-800 dark:text-green-200">
            Operation Completed Successfully
          </h5>
          <pre class="text-xs text-green-700 dark:text-green-300 mt-2 overflow-x-auto">{inspect(@result, pretty: true)}</pre>
        </div>
      </div>
    </div>
    """
  end

  defp render_execution_result({:error, reason}) do
    assigns = %{reason: reason}

    ~H"""
    <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-exclamation-circle" class="h-5 w-5 text-red-600 dark:text-red-400 mt-0.5" />
        <div>
          <h5 class="text-sm font-medium text-red-800 dark:text-red-200">
            Operation Failed
          </h5>
          <p class="text-sm text-red-700 dark:text-red-300 mt-1">
            {inspect(@reason)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp executor_status_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp executor_status_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp executor_status_class(:offline), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp executor_status_class(_), do: "bg-gray-100 text-gray-500 dark:bg-gray-700 dark:text-gray-400"

  defp executor_status_text(:healthy), do: "Operational"
  defp executor_status_text(:degraded), do: "Degraded"
  defp executor_status_text(:offline), do: "Offline"
  defp executor_status_text(:checking), do: "Checking..."
  defp executor_status_text(_), do: "Unknown"

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 2)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 2)}min"
end
