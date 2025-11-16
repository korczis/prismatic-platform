defmodule PrismaticWeb.PromptEditorLive.Components.VariableFormComponent do
  @moduledoc """
  Component for auto-generated variable forms in the Prompt Hub editor.

  This component automatically generates form inputs based on variable specifications
  extracted from prompt templates. It supports all variable types defined in the
  VariableParser and provides real-time validation and error display.

  ## Features

  - **Auto-generated forms** based on variable specifications
  - **Type-specific inputs**: string → input, text → textarea, bool → toggle, enum → select, etc.
  - **Real-time validation**: Validate variables as user types
  - **Default value handling**: Apply and display default values
  - **Error display**: Show validation errors inline
  - **Accessibility**: WCAG 2.1 AA compliance with proper ARIA labels

  ## Supported Variable Types

  - `string` - Text input
  - `text` - Textarea
  - `int` - Number input
  - `float` - Number input with decimals
  - `bool` - Toggle/checkbox
  - `date` - Date picker
  - `datetime` - DateTime picker
  - `enum` - Select dropdown
  - `list[string]` - Multi-input for strings
  - `list[int]` - Multi-input for integers
  - `json` - JSON editor textarea
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  @doc """
  Renders the variable form component.

  ## Assigns

  - `variables` - Map of variable specifications from VariableParser
  - `variable_values` - Current values for each variable
  - `errors` - Validation errors (optional)
  - `target` - LiveView target for events (optional)
  """
  attr :variables, :map, required: true, doc: "Variable specifications from VariableParser"
  attr :variable_values, :map, default: %{}, doc: "Current variable values"
  attr :errors, :map, default: %{}, doc: "Validation errors for variables"
  attr :target, :any, default: nil, doc: "LiveView target for events"

  @spec variable_form_component(term()) :: term()
  def variable_form_component(assigns) do
    ~H"""
    <div class="space-y-4">
      <div :if={map_size(@variables) == 0} class="text-center py-8">
        <.icon name="hero-variable" class="mx-auto h-12 w-12 text-gray-400" />
        <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No variables detected</h3>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
          Use {{VARIABLE}} syntax in your prompt to define variables
        </p>
        <div class="mt-4 text-xs text-gray-400 dark:text-gray-500">
          <p class="font-mono">Examples:</p>
          <p class="font-mono">{"{{NAME}} - Simple string variable"}</p>
          <p class="font-mono" phx-no-curly-interpolation>{{AGE:int=25}} - Integer with default</p>
          <p class="font-mono" phx-no-curly-interpolation>
            {{STATUS:enum(active,inactive)}} - Enum selection
          </p>
        </div>
      </div>

      <div
        :for={{var_name, var_spec} <- @variables}
        class="border border-gray-200 dark:border-gray-600 rounded-lg p-4 space-y-3"
      >
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-2">
            <h4 class="text-sm font-medium text-gray-900 dark:text-white">
              {var_name}
            </h4>
            <span :if={Map.get(var_spec, "required", false)} class="text-xs text-red-500">*</span>
          </div>
          <div class="flex items-center space-x-2">
            <span class="text-xs px-2 py-1 bg-blue-100 text-blue-800 rounded-full dark:bg-blue-900 dark:text-blue-200">
              {Map.get(var_spec, "type", "string")}
            </span>
            <span
              :if={Map.has_key?(var_spec, "default")}
              class="text-xs px-2 py-1 bg-gray-100 text-gray-600 rounded-full dark:bg-gray-700 dark:text-gray-300"
            >
              default
            </span>
          </div>
        </div>

        <p :if={Map.get(var_spec, "description")} class="text-xs text-gray-500 dark:text-gray-400">
          {Map.get(var_spec, "description")}
        </p>

        <div class="space-y-2">
          <.variable_input
            var_name={var_name}
            var_spec={var_spec}
            value={Map.get(@variable_values, var_name, get_default_value(var_spec))}
            error={Map.get(@errors, var_name)}
            target={@target}
          />

          <div
            :if={Map.get(@errors, var_name)}
            class="text-xs text-red-600 dark:text-red-400 flex items-center"
          >
            <.icon name="hero-exclamation-circle" class="w-3 h-3 mr-1" />
            {Map.get(@errors, var_name)}
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a type-specific input for a variable.
  """
  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :error, :string, default: nil
  attr :target, :any, default: nil

  @spec variable_input(term()) :: term()
  def variable_input(assigns) do
    type = Map.get(assigns.var_spec, "type", "string")
    assigns = assign(assigns, :input_type, type)

    ~H"""
    <div class="variable-input">
      <%= case @input_type do %>
        <% "string" -> %>
          <.string_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% "text" -> %>
          <.text_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% "int" -> %>
          <.number_input
            var_name={@var_name}
            var_spec={@var_spec}
            value={@value}
            target={@target}
            type="int"
          />
        <% "float" -> %>
          <.number_input
            var_name={@var_name}
            var_spec={@var_spec}
            value={@value}
            target={@target}
            type="float"
          />
        <% "bool" -> %>
          <.boolean_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% "date" -> %>
          <.date_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% "datetime" -> %>
          <.datetime_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% "enum" -> %>
          <.enum_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% "list[string]" -> %>
          <.list_string_input
            var_name={@var_name}
            var_spec={@var_spec}
            value={@value}
            target={@target}
          />
        <% "list[int]" -> %>
          <.list_int_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% "json" -> %>
          <.json_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
        <% _ -> %>
          <.string_input var_name={@var_name} var_spec={@var_spec} value={@value} target={@target} />
      <% end %>
    </div>
    """
  end

  # Type-specific input components

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec string_input(term()) :: term()
  def string_input(assigns) do
    ~H"""
    <input
      type="text"
      id={"var-#{@var_name}"}
      placeholder={get_placeholder(@var_spec, "Enter text...")}
      value={@value || ""}
      phx-change="update_variable"
      phx-value-variable={@var_name}
      phx-target={@target}
      class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400"
      aria-label={"Value for #{@var_name}"}
    />
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec text_input(term()) :: term()
  def text_input(assigns) do
    ~H"""
    <textarea
      id={"var-#{@var_name}"}
      placeholder={get_placeholder(@var_spec, "Enter multi-line text...")}
      phx-change="update_variable"
      phx-value-variable={@var_name}
      phx-target={@target}
      rows="3"
      class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400"
      aria-label={"Multi-line text for #{@var_name}"}
    >{@value || ""}</textarea>
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil
  attr :type, :string, required: true

  @spec number_input(term()) :: term()
  def number_input(assigns) do
    step = if assigns.type == "float", do: "0.01", else: "1"
    assigns = assign(assigns, :step, step)

    ~H"""
    <input
      type="number"
      id={"var-#{@var_name}"}
      placeholder={get_placeholder(@var_spec, "Enter number...")}
      value={@value || ""}
      step={@step}
      phx-change="update_variable"
      phx-value-variable={@var_name}
      phx-target={@target}
      class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400"
      aria-label={"Number value for #{@var_name}"}
    />
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec boolean_input(term()) :: term()
  def boolean_input(assigns) do
    checked =
      case assigns.value do
        true -> true
        "true" -> true
        _ -> false
      end

    assigns = assign(assigns, :checked, checked)

    ~H"""
    <label class="flex items-center space-x-2 cursor-pointer">
      <input
        type="checkbox"
        id={"var-#{@var_name}"}
        checked={@checked}
        phx-change="update_variable"
        phx-value-variable={@var_name}
        phx-value-value={if @checked, do: "false", else: "true"}
        phx-target={@target}
        class="w-4 h-4 text-blue-600 bg-gray-100 border-gray-300 rounded focus:ring-blue-500 dark:focus:ring-blue-600 dark:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
        aria-label={"Boolean value for #{@var_name}"}
      />
      <span class="text-sm text-gray-700 dark:text-gray-300">
        {if @checked, do: "True", else: "False"}
      </span>
    </label>
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec date_input(term()) :: term()
  def date_input(assigns) do
    ~H"""
    <input
      type="date"
      id={"var-#{@var_name}"}
      value={@value || ""}
      phx-change="update_variable"
      phx-value-variable={@var_name}
      phx-target={@target}
      class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
      aria-label={"Date value for #{@var_name}"}
    />
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec datetime_input(term()) :: term()
  def datetime_input(assigns) do
    ~H"""
    <input
      type="datetime-local"
      id={"var-#{@var_name}"}
      value={format_datetime_local(@value)}
      phx-change="update_variable"
      phx-value-variable={@var_name}
      phx-target={@target}
      class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
      aria-label={"DateTime value for #{@var_name}"}
    />
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec enum_input(term()) :: term()
  def enum_input(assigns) do
    enum_values = Map.get(assigns.var_spec, "enum_values", [])
    options = Enum.map(enum_values, &{&1, &1})
    assigns = assign(assigns, :options, options)

    ~H"""
    <select
      id={"var-#{@var_name}"}
      phx-change="update_variable"
      phx-value-variable={@var_name}
      phx-target={@target}
      class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
      aria-label={"Select value for #{@var_name}"}
    >
      <option value="">Select an option...</option>
      <option :for={{label, value} <- @options} value={value} selected={@value == value}>
        {label}
      </option>
    </select>
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec list_string_input(term()) :: list()
  def list_string_input(assigns) do
    list_value =
      case assigns.value do
        list when is_list(list) -> Enum.join(list, "\n")
        str when is_binary(str) -> str
        _ -> ""
      end

    assigns = assign(assigns, :list_value, list_value)

    ~H"""
    <div class="space-y-2">
      <textarea
        id={"var-#{@var_name}"}
        placeholder="Enter one item per line..."
        phx-change="update_variable"
        phx-value-variable={@var_name}
        phx-target={@target}
        rows="4"
        class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400"
        aria-label={"List of strings for #{@var_name}"}
      >{@list_value}</textarea>
      <p class="text-xs text-gray-500 dark:text-gray-400">
        Enter one item per line. Will be converted to a JSON array.
      </p>
    </div>
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec list_int_input(term()) :: list()
  def list_int_input(assigns) do
    list_value =
      case assigns.value do
        list when is_list(list) -> Enum.map_join(list, "\n", &to_string/1)
        str when is_binary(str) -> str
        _ -> ""
      end

    assigns = assign(assigns, :list_value, list_value)

    ~H"""
    <div class="space-y-2">
      <textarea
        id={"var-#{@var_name}"}
        placeholder="Enter one number per line..."
        phx-change="update_variable"
        phx-value-variable={@var_name}
        phx-target={@target}
        rows="4"
        class="w-full px-3 py-2 text-sm border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400"
        aria-label={"List of integers for #{@var_name}"}
      >{@list_value}</textarea>
      <p class="text-xs text-gray-500 dark:text-gray-400">
        Enter one number per line. Will be converted to a JSON array.
      </p>
    </div>
    """
  end

  attr :var_name, :string, required: true
  attr :var_spec, :map, required: true
  attr :value, :any, default: nil
  attr :target, :any, default: nil

  @spec json_input(term()) :: term()
  def json_input(assigns) do
    json_value =
      case assigns.value do
        map when is_map(map) or is_list(map) -> Jason.encode!(map, pretty: true)
        str when is_binary(str) -> str
        _ -> "{}"
      end

    assigns = assign(assigns, :json_value, json_value)

    ~H"""
    <div class="space-y-2">
      <textarea
        id={"var-#{@var_name}"}
        placeholder="Enter valid JSON..."
        phx-change="update_variable"
        phx-value-variable={@var_name}
        phx-target={@target}
        rows="6"
        class="w-full px-3 py-2 text-sm font-mono border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400"
        aria-label={"JSON data for #{@var_name}"}
      >{@json_value}</textarea>
      <p class="text-xs text-gray-500 dark:text-gray-400">
        Enter valid JSON. Objects and arrays are supported.
      </p>
    </div>
    """
  end

  # Helper functions

  defp get_default_value(var_spec) do
    Map.get(var_spec, "default")
  end

  defp get_placeholder(var_spec, fallback) do
    case Map.get(var_spec, "default") do
      nil -> fallback
      default_val -> "Default: #{default_val}"
    end
  end

  defp format_datetime_local(nil), do: ""
  defp format_datetime_local(""), do: ""

  defp format_datetime_local(datetime_str) when is_binary(datetime_str) do
    case DateTime.from_iso8601(datetime_str) do
      {:ok, datetime, _offset} ->
        datetime
        |> DateTime.to_naive()
        |> NaiveDateTime.to_iso8601()
        |> String.replace("T", "T")
        |> String.slice(0, 16)

      {:error, _} ->
        datetime_str
    end
  end

  defp format_datetime_local(_), do: ""
end
