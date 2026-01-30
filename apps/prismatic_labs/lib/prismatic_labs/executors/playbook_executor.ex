defmodule PrismaticLabs.Executors.PlaybookExecutor do
  @moduledoc """
  Executor for playbook-based lab sessions.

  Supports:
  - Workflow execution with state management
  - Step-by-step playbook processing
  - Integration with Blackboard system
  - Template rendering and evaluation
  """

  require Logger

  @doc """
  Main execution loop for playbook sandbox.
  """
  def run_loop(config) do
    Logger.info("Starting playbook executor for session #{config.session_id}")

    # Initialize playbook state
    state = %{
      session_id: config.session_id,
      config: config.config,
      current_step: 0,
      variables: %{},
      history: []
    }

    execution_loop(state)
  end

  @doc """
  Executes a single playbook step or template.
  """
  def execute(input_data, _config) do
    case Map.get(input_data, "type") do
      "template_render" ->
        execute_template_render(input_data)

      "code_check" ->
        execute_code_check(input_data)

      "evaluate" ->
        execute_evaluation(input_data)

      unknown ->
        {:error, "Unsupported execution type: #{unknown}"}
    end
  end

  # Private functions

  defp execution_loop(state) do
    receive do
      {:execute, execution} ->
        case execute(execution.input_data, state.config) do
          {:ok, result} ->
            updated_state = update_state(state, execution, result)
            send(execution.reply_to, {:execution_result, {:ok, result}})
            execution_loop(updated_state)

          {:error, reason} ->
            send(execution.reply_to, {:execution_result, {:error, reason}})
            execution_loop(state)
        end

      :terminate ->
        Logger.info("Terminating playbook executor for session #{state.session_id}")
        :ok

      unknown ->
        Logger.warning("Unknown message in playbook executor: #{inspect(unknown)}")
        execution_loop(state)
    end
  end

  defp execute_template_render(input_data) do
    template = Map.get(input_data, "template", "")
    variables = Map.get(input_data, "variables", %{})

    try do
      # Simple template rendering (in production, use proper template engine)
      rendered = render_template(template, variables)

      {:ok,
       %{
         "type" => "template_render",
         "rendered" => rendered,
         "template" => template,
         "variables_used" => Map.keys(variables)
       }}
    rescue
      error ->
        {:error, "Template rendering failed: #{inspect(error)}"}
    end
  end

  defp execute_code_check(input_data) do
    code = Map.get(input_data, "code", "")
    language = Map.get(input_data, "language", "elixir")

    case language do
      "elixir" ->
        check_elixir_code(code)

      "json" ->
        check_json_code(code)

      unknown ->
        {:error, "Unsupported language: #{unknown}"}
    end
  end

  defp execute_evaluation(input_data) do
    expression = Map.get(input_data, "expression", "")
    context = Map.get(input_data, "context", %{})

    try do
      # Safe evaluation (in production, use proper sandboxed evaluation)
      result = evaluate_expression(expression, context)

      {:ok,
       %{
         "type" => "evaluate",
         "expression" => expression,
         "result" => result,
         "context" => context
       }}
    rescue
      error ->
        {:error, "Evaluation failed: #{inspect(error)}"}
    end
  end

  defp render_template(template, variables) do
    # Simple variable substitution
    Enum.reduce(variables, template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", to_string(value))
    end)
  end

  defp check_elixir_code(code) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        {:ok,
         %{
           "type" => "code_check",
           "language" => "elixir",
           "valid" => true,
           "ast_nodes" => count_ast_nodes(ast),
           "code" => code
         }}

      {:error, reason} ->
        {:ok,
         %{
           "type" => "code_check",
           "language" => "elixir",
           "valid" => false,
           "error" => inspect(reason),
           "code" => code
         }}
    end
  end

  defp check_json_code(code) do
    case Jason.decode(code) do
      {:ok, decoded} ->
        {:ok,
         %{
           "type" => "code_check",
           "language" => "json",
           "valid" => true,
           "object_keys" => get_json_keys(decoded),
           "code" => code
         }}

      {:error, reason} ->
        {:ok,
         %{
           "type" => "code_check",
           "language" => "json",
           "valid" => false,
           "error" => inspect(reason),
           "code" => code
         }}
    end
  end

  defp evaluate_expression(expression, context) do
    # Very basic expression evaluation for demo purposes
    # In production, use a proper expression evaluator with sandboxing
    case expression do
      "1 + 1" ->
        2

      "hello world" ->
        "hello world"

      _ ->
        # Return expression with context for demo
        %{expression: expression, context: context}
    end
  end

  defp count_ast_nodes(ast) when is_tuple(ast) do
    Tuple.to_list(ast) |> Enum.map(&count_ast_nodes/1) |> Enum.sum()
  end

  defp count_ast_nodes(ast) when is_list(ast) do
    Enum.map(ast, &count_ast_nodes/1) |> Enum.sum()
  end

  defp count_ast_nodes(_), do: 1

  defp get_json_keys(map) when is_map(map), do: Map.keys(map)
  defp get_json_keys(_), do: []

  defp update_state(state, execution, result) do
    history_entry = %{
      execution_id: execution.id,
      input: execution.input_data,
      result: result,
      timestamp: DateTime.utc_now()
    }

    %{
      state
      | current_step: state.current_step + 1,
        history: [history_entry | state.history]
    }
  end
end
