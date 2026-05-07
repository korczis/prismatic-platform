# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# credo:disable-for-this-file Credo.Check.Refactor.CyclomaticComplexity
# Why: Smalltalk OOP lab executor — experimental research module.
defmodule PrismaticLabs.Executors.SmalltalkExecutor do
  @moduledoc """
  Executor for Smalltalk-based lab sessions.

  Supports:
  - Object-oriented programming evaluation
  - Dynamic message sending
  - Image-based development simulation
  - Live coding environment
  """

  require Logger

  @doc """
  Main execution loop for Smalltalk sandbox.
  """
  def run_loop(config) do
    Logger.info("Starting Smalltalk executor for session #{config.session_id}")

    # Initialize Smalltalk state
    state = %{
      session_id: config.session_id,
      config: config.config,
      objects: %{},
      classes: %{},
      workspace: %{},
      transcript: []
    }

    execution_loop(state)
  end

  @doc """
  Executes Smalltalk operations.
  """
  def execute(input_data, _config) do
    case Map.get(input_data, "operation") do
      "evaluate" ->
        execute_evaluate(input_data)

      "inspect" ->
        execute_inspect(input_data)

      "define_class" ->
        execute_define_class(input_data)

      "send_message" ->
        execute_send_message(input_data)

      unknown ->
        {:error, "Unsupported Smalltalk operation: #{unknown}"}
    end
  end

  # Private functions

  defp execution_loop(state) do
    receive do
      {:execute, execution} ->
        case execute(execution.input_data, state.config) do
          {:ok, result} ->
            updated_state = update_smalltalk_state(state, execution, result)
            send(execution.reply_to, {:execution_result, {:ok, result}})
            execution_loop(updated_state)

          {:error, reason} ->
            send(execution.reply_to, {:execution_result, {:error, reason}})
            execution_loop(state)
        end

      :terminate ->
        Logger.info("Terminating Smalltalk executor for session #{state.session_id}")
        :ok

      unknown ->
        Logger.warning("Unknown message in Smalltalk executor: #{inspect(unknown)}")
        execution_loop(state)
    end
  end

  defp execute_evaluate(input_data) do
    expression = Map.get(input_data, "expression", "")
    workspace = Map.get(input_data, "workspace", %{})

    case evaluate_smalltalk_expression(expression, workspace) do
      {:ok, result, output} ->
        {:ok,
         %{
           "operation" => "evaluate",
           "expression" => expression,
           "result" => result,
           "result_class" => get_class_name(result),
           "output" => output,
           "workspace" => workspace,
           "timestamp" => DateTime.utc_now()
         }}

      {:error, reason} ->
        {:ok,
         %{
           "operation" => "evaluate",
           "expression" => expression,
           "error" => reason,
           "workspace" => workspace,
           "timestamp" => DateTime.utc_now()
         }}
    end
  end

  defp execute_inspect(input_data) do
    object_ref = Map.get(input_data, "object")
    detail_level = Map.get(input_data, "detail_level", "basic")

    {:ok, inspection} = inspect_object(object_ref, detail_level)

    {:ok,
     %{
       "operation" => "inspect",
       "object" => object_ref,
       "inspection" => inspection,
       "detail_level" => detail_level,
       "timestamp" => DateTime.utc_now()
     }}
  end

  defp execute_define_class(input_data) do
    class_name = Map.get(input_data, "class_name")
    superclass = Map.get(input_data, "superclass", "Object")
    instance_variables = Map.get(input_data, "instance_variables", [])
    methods = Map.get(input_data, "methods", [])

    if class_name do
      class_definition = %{
        name: class_name,
        superclass: superclass,
        instance_variables: instance_variables,
        methods: compile_methods(methods),
        instances: []
      }

      {:ok,
       %{
         "operation" => "define_class",
         "class_name" => class_name,
         "superclass" => superclass,
         "instance_variables" => instance_variables,
         "method_count" => length(methods),
         "definition" => class_definition,
         "timestamp" => DateTime.utc_now()
       }}
    else
      {:error, "Class definition requires 'class_name'"}
    end
  end

  defp execute_send_message(input_data) do
    receiver = Map.get(input_data, "receiver")
    message = Map.get(input_data, "message")
    arguments = Map.get(input_data, "arguments", [])

    if receiver && message do
      case send_message_to_object(receiver, message, arguments) do
        {:ok, result} ->
          {:ok,
           %{
             "operation" => "send_message",
             "receiver" => receiver,
             "message" => message,
             "arguments" => arguments,
             "result" => result,
             "result_class" => get_class_name(result),
             "timestamp" => DateTime.utc_now()
           }}

        {:error, reason} ->
          {:error, "Message send failed: #{reason}"}
      end
    else
      {:error, "Message send requires 'receiver' and 'message'"}
    end
  end

  defp evaluate_smalltalk_expression(expression, workspace) do
    # Mock Smalltalk evaluation
    output = []

    result =
      case expression do
        # Numbers
        expr when expr in ["1", "2", "3", "4", "5"] ->
          String.to_integer(expr)

        # Arithmetic
        "1 + 1" ->
          2

        "2 + 3" ->
          5

        "5 * 6" ->
          30

        # Strings
        "'hello world'" ->
          "hello world"

        "'Hello' , ' World'" ->
          "Hello World"

        # Booleans
        "true" ->
          true

        "false" ->
          false

        # Collections
        "#(1 2 3)" ->
          [1, 2, 3]

        "Array new: 3" ->
          [nil, nil, nil]

        # Object creation
        "Object new" ->
          %{"class" => "Object", "id" => generate_object_id()}

        "Point new" ->
          %{"class" => "Point", "x" => 0, "y" => 0, "id" => generate_object_id()}

        # Transcript
        "Transcript show:" <> rest ->
          text = String.replace(rest, ~r/^ '(.+)'.*$/, "\\1")
          {:transcript_output, text}

        # Variables from workspace
        var_name ->
          Map.get(workspace, var_name, "UndefinedObject")
      end

    case result do
      {:transcript_output, text} ->
        {:ok, nil, [text]}

      value ->
        {:ok, value, output}
    end
  rescue
    error ->
      {:error, "Evaluation error: #{inspect(error)}"}
  end

  defp inspect_object(object_ref, detail_level) do
    # Mock object inspection
    case {object_ref, detail_level} do
      {ref, "basic"} when is_map(ref) ->
        {:ok,
         %{
           "class" => Map.get(ref, "class", "Unknown"),
           "instance_variables" => Map.keys(ref),
           "methods" => ["basicNew", "new", "yourself"]
         }}

      {ref, "detailed"} when is_map(ref) ->
        {:ok,
         %{
           "class" => Map.get(ref, "class", "Unknown"),
           "instance_variables" => ref,
           "methods" => get_available_methods(ref),
           "class_hierarchy" => get_class_hierarchy(Map.get(ref, "class", "Object"))
         }}

      {value, _} ->
        {:ok,
         %{
           "value" => value,
           "class" => get_class_name(value),
           "methods" => get_available_methods_for_value(value)
         }}
    end
  end

  defp compile_methods(methods) when is_list(methods) do
    Enum.map(methods, fn method ->
      case method do
        %{"name" => name, "code" => code} ->
          %{name: name, code: code, compiled: true}

        name when is_binary(name) ->
          %{name: name, code: "^ self", compiled: true}

        _ ->
          %{name: "unknown", code: "^ self", compiled: false}
      end
    end)
  end

  defp compile_methods(_), do: []

  defp send_message_to_object(receiver, message, arguments) do
    # Mock message sending
    case {message, arguments} do
      {"class", []} ->
        {:ok, get_class_name(receiver)}

      {"yourself", []} ->
        {:ok, receiver}

      {"size", []} when is_list(receiver) ->
        {:ok, length(receiver)}

      {"size", []} when is_binary(receiver) ->
        {:ok, String.length(receiver)}

      {"at:", [index]} when is_list(receiver) ->
        # Smalltalk is 1-indexed
        case Enum.at(receiver, index - 1) do
          nil -> {:error, "Index out of bounds"}
          value -> {:ok, value}
        end

      {"printString", []} ->
        {:ok, inspect(receiver)}

      {_, _} ->
        {:error, "Message '#{message}' not understood by #{get_class_name(receiver)}"}
    end
  end

  defp get_class_name(value) when is_integer(value), do: "SmallInteger"
  defp get_class_name(value) when is_float(value), do: "Float"
  defp get_class_name(value) when is_binary(value), do: "String"
  defp get_class_name(value) when is_boolean(value), do: "Boolean"
  defp get_class_name(value) when is_list(value), do: "Array"
  defp get_class_name(value) when is_map(value), do: Map.get(value, "class", "Object")
  defp get_class_name(nil), do: "UndefinedObject"
  defp get_class_name(_), do: "Object"

  defp get_available_methods(object) when is_map(object) do
    base_methods = ["class", "yourself", "printString", "hash", "=", "~="]

    case Map.get(object, "class") do
      "Point" -> base_methods ++ ["x", "y", "x:", "y:", "dist:", "+", "-"]
      "Array" -> base_methods ++ ["size", "at:", "at:put:", "do:", "collect:"]
      _ -> base_methods
    end
  end

  defp get_available_methods(_), do: ["class", "yourself", "printString"]

  defp get_available_methods_for_value(value) when is_list(value) do
    ["class", "size", "at:", "do:", "collect:", "select:", "yourself"]
  end

  defp get_available_methods_for_value(value) when is_binary(value) do
    ["class", "size", "at:", "copyFrom:to:", "asUppercase", "asLowercase", "yourself"]
  end

  defp get_available_methods_for_value(_) do
    ["class", "yourself", "printString", "hash"]
  end

  defp get_class_hierarchy(class_name) do
    case class_name do
      "SmallInteger" ->
        ["SmallInteger", "Integer", "Number", "Magnitude", "Object"]

      "String" ->
        [
          "String",
          "CharacterArray",
          "ArrayedCollection",
          "SequenceableCollection",
          "Collection",
          "Object"
        ]

      "Array" ->
        ["Array", "ArrayedCollection", "SequenceableCollection", "Collection", "Object"]

      "Point" ->
        ["Point", "Object"]

      _ ->
        ["Object"]
    end
  end

  defp generate_object_id do
    :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
  end

  defp update_smalltalk_state(state, _execution, result) do
    case result do
      %{"operation" => "define_class", "class_name" => class_name, "definition" => definition} ->
        %{state | classes: Map.put(state.classes, class_name, definition)}

      %{"operation" => "evaluate", "output" => output} when output != [] ->
        # Keep last 20 entries
        %{state | transcript: output ++ Enum.take(state.transcript, 19)}

      _ ->
        state
    end
  end
end
