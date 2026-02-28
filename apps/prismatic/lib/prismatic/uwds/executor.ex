defmodule Prismatic.UWDS.Executor do
  @moduledoc """
  Universal Workflow Definition System (UWDS) Executor.

  Executes UWDS workflows by interpreting actions and phases,
  adapting to the current provider's capabilities.

  ## Usage

      # Execute startup workflow
      {:ok, result} = Prismatic.UWDS.Executor.execute("startup-workflow", %{provider: :claude})

      # Execute specific phase
      {:ok, result} = Prismatic.UWDS.Executor.execute_phase(workflow, "phase-1", context)

  """

  require Logger

  alias Prismatic.UWDS.Loader

  @type context :: %{
          provider: atom(),
          variables: map(),
          outputs: map(),
          phase_results: map()
        }

  @type action_result :: {:ok, term()} | {:error, term()} | :skip

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Executes a complete UWDS workflow.

  ## Options

    - `:provider` - The LLM provider (`:claude`, `:gemini`, `:zed`)
    - `:variables` - Initial variables for the workflow
    - `:dry_run` - If true, only validate without executing

  ## Examples

      iex> Prismatic.UWDS.Executor.execute("startup-workflow", %{provider: :claude})
      {:ok, %{outputs: %{...}, phase_results: %{...}}}

  """
  @spec execute(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute(workflow_id, opts \\ %{}) do
    provider = Map.get(opts, :provider, :claude)
    dry_run = Map.get(opts, :dry_run, false)

    with {:ok, workflow} <- Loader.load_workflow(workflow_id),
         {:ok, adapter} <- Loader.load_provider_adapter(provider),
         {:ok, chunks} <- Loader.load_mandatory_chunks(workflow) do
      context = %{
        provider: provider,
        adapter: adapter,
        workflow: workflow,
        knowledge_chunks: chunks,
        variables: Map.get(opts, :variables, %{}),
        outputs: %{},
        phase_results: %{},
        dry_run: dry_run,
        start_time: System.monotonic_time(:millisecond)
      }

      execute_workflow(workflow, context)
    end
  end

  @doc """
  Executes a single workflow phase.
  """
  @spec execute_phase(map(), String.t(), context()) :: {:ok, context()} | {:error, term()}
  def execute_phase(workflow, phase_id, context) do
    phase = find_phase(workflow, phase_id)

    if phase do
      Logger.info("Executing phase: #{Map.get(phase, :name)}")
      execute_phase_actions(phase, context)
    else
      {:error, {:phase_not_found, phase_id}}
    end
  end

  @doc """
  Validates a workflow can be executed with given provider.
  """
  @spec validate_execution(String.t(), atom()) :: :ok | {:error, [String.t()]}
  def validate_execution(workflow_id, provider) do
    with {:ok, workflow} <- Loader.load_workflow(workflow_id),
         {:ok, adapter} <- Loader.load_provider_adapter(provider) do
      validate_workflow_for_provider(workflow, adapter)
    end
  end

  # ============================================================================
  # Workflow Execution
  # ============================================================================

  defp execute_workflow(workflow, context) do
    phases = Map.get(workflow, :phases) || []

    result =
      Enum.reduce_while(phases, {:ok, context}, fn phase, {:ok, ctx} ->
        case execute_phase_with_timeout(phase, ctx) do
          {:ok, new_ctx} ->
            {:cont, {:ok, new_ctx}}

          {:error, reason} ->
            handle_phase_failure(phase, reason, ctx)
        end
      end)

    case result do
      {:ok, final_context} ->
        duration = System.monotonic_time(:millisecond) - Map.get(context, :start_time)
        Logger.info("Workflow completed in #{duration}ms")

        {:ok,
         %{
           outputs: Map.get(final_context, :outputs),
           phase_results: Map.get(final_context, :phase_results),
           duration_ms: duration
         }}

      {:error, _} = error ->
        error
    end
  end

  defp execute_phase_with_timeout(phase, context) do
    timeout = Map.get(phase, :timeout_ms) || 30_000

    if timeout == 0 do
      # No timeout, execute directly
      execute_phase_actions(phase, context)
    else
      task =
        Task.async(fn ->
          execute_phase_actions(phase, context)
        end)

      case Task.yield(task, timeout) || Task.shutdown(task) do
        {:ok, result} -> result
        nil -> {:error, {:phase_timeout, Map.get(phase, :id)}}
      end
    end
  end

  defp execute_phase_actions(phase, context) do
    actions = Map.get(phase, :actions) || []

    result =
      Enum.reduce_while(actions, {:ok, context}, fn action, {:ok, ctx} ->
        case should_execute_action?(action, ctx) do
          true ->
            case execute_action(action, ctx) do
              {:ok, new_ctx} -> {:cont, {:ok, new_ctx}}
              {:error, reason} -> {:halt, {:error, reason}}
              :skip -> {:cont, {:ok, ctx}}
            end

          false ->
            {:cont, {:ok, ctx}}
        end
      end)

    case result do
      {:ok, final_ctx} ->
        phase_result = %{
          id: Map.get(phase, :id),
          name: Map.get(phase, :name),
          status: :completed
        }

        {:ok,
         put_in(
           final_ctx,
           [:phase_results, Map.get(phase, :id)],
           phase_result
         )}

      error ->
        error
    end
  end

  defp handle_phase_failure(phase, reason, context) do
    on_failure = Map.get(phase, :on_failure) || :abort

    case on_failure do
      :abort ->
        {:halt, {:error, {:phase_failed, Map.get(phase, :id), reason}}}

      :continue ->
        Logger.warning("Phase #{Map.get(phase, :id)} failed but continuing: #{inspect(reason)}")
        {:cont, {:ok, context}}

      :retry ->
        Logger.info("Retrying phase #{Map.get(phase, :id)}")
        # Simple retry once
        case execute_phase_actions(phase, context) do
          {:ok, ctx} ->
            {:cont, {:ok, ctx}}

          {:error, _} ->
            {:halt, {:error, {:phase_failed_after_retry, Map.get(phase, :id), reason}}}
        end

      :fallback ->
        fallback_id = Map.get(phase, :fallback)

        if fallback_id do
          Logger.info("Falling back to #{fallback_id}")
          # Would need to find and execute fallback phase
          {:cont, {:ok, context}}
        else
          {:halt, {:error, {:phase_failed, Map.get(phase, :id), reason}}}
        end

      _ ->
        {:halt, {:error, {:phase_failed, Map.get(phase, :id), reason}}}
    end
  end

  # ============================================================================
  # Action Execution
  # ============================================================================

  defp should_execute_action?(action, context) do
    condition = Map.get(action, :condition)

    if condition do
      evaluate_condition(condition, context)
    else
      true
    end
  end

  defp execute_action(action, context) do
    if Map.get(context, :dry_run) do
      Logger.debug("DRY RUN: Would execute #{Map.get(action, :type)}")
      {:ok, context}
    else
      do_execute_action(action, context)
    end
  end

  defp do_execute_action(%{type: "read-file"} = action, context) do
    params = Map.get(action, :params) || %{}
    path = interpolate_string(Map.get(params, :path), context)

    case File.read(path) do
      {:ok, content} ->
        output_var = Map.get(action, :output_var)

        if output_var do
          {:ok, put_in(context, [:variables, output_var], content)}
        else
          {:ok, context}
        end

      {:error, reason} ->
        {:error, {:file_read_error, path, reason}}
    end
  end

  defp do_execute_action(%{type: "read-files"} = action, context) do
    params = Map.get(action, :params) || %{}
    files = Map.get(params, :files) || []

    results =
      Enum.reduce(files, {:ok, %{}}, fn file_spec, {:ok, acc} ->
        path = interpolate_string(Map.get(file_spec, :path), context)

        case File.read(path) do
          {:ok, content} ->
            extracted =
              if Map.get(file_spec, :extract) do
                extract_fields(content, Map.get(file_spec, :extract))
              else
                content
              end

            {:ok, Map.put(acc, path, extracted)}

          {:error, reason} ->
            if Map.get(file_spec, :required) do
              {:error, {:file_read_error, path, reason}}
            else
              {:ok, acc}
            end
        end
      end)

    case results do
      {:ok, file_data} ->
        output_var = Map.get(action, :output_var)

        if output_var do
          {:ok, put_in(context, [:variables, output_var], file_data)}
        else
          {:ok, context}
        end

      error ->
        error
    end
  end

  defp do_execute_action(%{type: "glob-files"} = action, context) do
    params = Map.get(action, :params) || %{}
    pattern = interpolate_string(Map.get(params, :pattern), context)

    # Extract base path and extension from pattern
    base_path = extract_glob_base_path(pattern)
    extension = extract_glob_extension(pattern)

    # Use git ls-tree for file discovery
    {output, 0} = System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path])

    files =
      output
      |> String.split("\n", trim: true)
      |> Enum.filter(&matches_glob_extension?(&1, extension))
      |> maybe_sort_by(Map.get(params, :sort_by))
      |> maybe_limit(Map.get(params, :limit))

    output_var = Map.get(action, :output_var)

    if output_var do
      value = if Map.get(params, :limit) == 1, do: List.first(files), else: files
      {:ok, put_in(context, [:variables, output_var], value)}
    else
      {:ok, context}
    end
  end

  defp do_execute_action(%{type: "execute-command"} = action, context) do
    params = Map.get(action, :params) || %{}
    command = interpolate_string(Map.get(params, :command), context)
    _timeout = Map.get(params, :timeout_ms) || 30_000

    case System.cmd("sh", ["-c", command], stderr_to_stdout: true) do
      {output, 0} ->
        output_var = Map.get(action, :output_var)

        if output_var do
          {:ok, put_in(context, [:variables, output_var], String.trim(output))}
        else
          {:ok, context}
        end

      {output, exit_code} ->
        {:error, {:command_failed, command, exit_code, output}}
    end
  rescue
    e -> {:error, {:command_error, e}}
  end

  defp do_execute_action(%{type: "validate"} = action, context) do
    params = Map.get(action, :params) || %{}
    check = Map.get(params, :check)

    if evaluate_condition(check, context) do
      {:ok, context}
    else
      {:error, {:validation_failed, check}}
    end
  end

  defp do_execute_action(%{type: "generate-output"} = action, context) do
    params = Map.get(action, :params) || %{}
    template = Map.get(params, :template)
    output = interpolate_template(template, context)

    output_var = Map.get(action, :output_var)

    if output_var do
      {:ok,
       context
       |> put_in([:variables, output_var], output)
       |> put_in([:outputs, output_var], output)}
    else
      {:ok, context}
    end
  end

  defp do_execute_action(%{type: "display-message"} = action, context) do
    params = Map.get(action, :params) || %{}
    message = interpolate_string(Map.get(params, :message) || "", context)
    level = Map.get(params, :level) || :info

    Logger.log(level, message)
    {:ok, context}
  end

  defp do_execute_action(%{type: "conditional"} = action, context) do
    condition = Map.get(action, :condition)
    params = Map.get(action, :params) || %{}

    if evaluate_condition(condition, context) do
      then_action = Map.get(params, :then)

      if then_action do
        do_execute_action(atomize_action(then_action), context)
      else
        {:ok, context}
      end
    else
      else_action = Map.get(params, :else)

      if else_action do
        do_execute_action(atomize_action(else_action), context)
      else
        {:ok, context}
      end
    end
  end

  defp do_execute_action(%{type: "loop"} = action, context) do
    params = Map.get(action, :params) || %{}
    items_expr = Map.get(params, :items)
    items = resolve_expression(items_expr, context) || []
    loop_action = Map.get(params, :action)

    Enum.reduce(items, {:ok, context}, fn item, {:ok, ctx} ->
      item_context = put_in(ctx, [:variables, :item], item)
      do_execute_action(atomize_action(loop_action), item_context)
    end)
  end

  defp do_execute_action(%{type: "await-input"}, context) do
    # In execution context, we can't actually wait for input
    # This is a signal to the caller that user input is needed
    Logger.info("Awaiting user input...")
    {:ok, context}
  end

  defp do_execute_action(%{type: type}, _context) do
    Logger.warning("Unknown action type: #{type}")
    :skip
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp find_phase(workflow, phase_id) do
    phases = Map.get(workflow, :phases) || []
    Enum.find(phases, fn p -> Map.get(p, :id) == phase_id end)
  end

  defp evaluate_condition(nil, _context), do: true
  defp evaluate_condition("", _context), do: true

  defp evaluate_condition(condition, context) when is_binary(condition) do
    # Simple condition evaluation
    cond do
      String.contains?(condition, "!=") ->
        [left, right] = String.split(condition, "!=", parts: 2)
        resolve_value(String.trim(left), context) != resolve_value(String.trim(right), context)

      String.contains?(condition, "==") ->
        [left, right] = String.split(condition, "==", parts: 2)
        resolve_value(String.trim(left), context) == resolve_value(String.trim(right), context)

      String.starts_with?(condition, "!") ->
        inner = String.trim_leading(condition, "!")
        not evaluate_condition(inner, context)

      String.contains?(condition, " >= ") ->
        [left, right] = String.split(condition, " >= ", parts: 2)
        resolve_value(String.trim(left), context) >= resolve_value(String.trim(right), context)

      true ->
        # Check if variable is truthy
        value = resolve_value(condition, context)
        value != nil and value != false and value != ""
    end
  end

  defp resolve_value("null", _context), do: nil
  defp resolve_value("true", _context), do: true
  defp resolve_value("false", _context), do: false

  defp resolve_value(expr, context) when is_binary(expr) do
    cond do
      String.starts_with?(expr, "${") and String.ends_with?(expr, "}") ->
        var_path = String.slice(expr, 2..-2//1)
        resolve_variable_path(var_path, context)

      String.match?(expr, ~r/^\d+$/) ->
        String.to_integer(expr)

      true ->
        expr
    end
  end

  defp resolve_expression(expr, context) when is_binary(expr) do
    if String.starts_with?(expr, "${") and String.ends_with?(expr, "}") do
      var_path = String.slice(expr, 2..-2//1)
      resolve_variable_path(var_path, context)
    else
      expr
    end
  end

  defp resolve_variable_path(path, context) do
    parts = String.split(path, ".")

    Enum.reduce(parts, Map.get(context, :variables), fn part, acc ->
      cond do
        is_map(acc) and Map.has_key?(acc, part) ->
          Map.get(acc, part)

        true ->
          nil
      end
    end)
  end

  defp interpolate_string(nil, _context), do: nil

  defp interpolate_string(string, context) when is_binary(string) do
    Regex.replace(~r/\$\{([^}]+)\}/, string, fn _, var_path ->
      value = resolve_variable_path(var_path, context)
      to_string(value || "")
    end)
  end

  defp interpolate_template(template, context) do
    # Simple template interpolation
    # Handles ${var} syntax and {{#each}} blocks (basic)
    template
    |> interpolate_string(context)
    |> String.replace(~r/\{\{#if [^}]+\}\}.*?\{\{\/if\}\}/s, "")
    |> String.replace(~r/\{\{#each [^}]+\}\}.*?\{\{\/each\}\}/s, "")
  end

  defp extract_fields(content, fields) do
    Enum.reduce(fields, %{}, fn field, acc ->
      # Simple extraction - look for patterns like "field: value"
      pattern = ~r/#{Regex.escape(field)}:\s*(.+)/i

      case Regex.run(pattern, content) do
        [_, value] -> Map.put(acc, field, String.trim(value))
        nil -> acc
      end
    end)
  end

  defp maybe_sort_by(files, nil), do: files

  defp maybe_sort_by(files, "modification_time"),
    do: Enum.sort_by(files, &File.stat!(&1).mtime, :desc)

  defp maybe_sort_by(files, _), do: files

  defp maybe_limit(files, nil), do: files
  defp maybe_limit(files, limit), do: Enum.take(files, limit)

  defp atomize_action(action) when is_map(action) do
    # Keep string keys instead of creating atoms to prevent memory leaks
    action
  end

  # Helper functions for glob pattern processing
  defp extract_glob_base_path(pattern) do
    # Extract base directory before wildcards
    pattern
    |> String.split("*", parts: 2)
    |> List.first()
    |> Path.dirname()
  end

  defp extract_glob_extension(pattern) do
    # Extract file extension if present
    case Path.extname(pattern) do
      "" -> nil
      ext -> ext
    end
  end

  defp matches_glob_extension?(_file, nil), do: true
  defp matches_glob_extension?(file, extension), do: String.ends_with?(file, extension)

  defp validate_workflow_for_provider(workflow, adapter) do
    phases = Map.get(workflow, :phases) || []
    tool_mapping = Map.get(adapter, :tool_mapping) || %{}
    errors = []

    action_errors =
      phases
      |> Enum.flat_map(fn phase -> Map.get(phase, :actions) || [] end)
      |> Enum.filter(fn action ->
        action_type = Map.get(action, :type) || action["type"]
        mapping = Map.get(tool_mapping, action_type)
        mapping == nil or Map.get(mapping, :tool) == "not_supported"
      end)
      |> Enum.map(fn action -> "Unsupported action: #{Map.get(action, :type)}" end)

    all_errors = errors ++ action_errors

    if all_errors == [], do: :ok, else: {:error, all_errors}
  end
end
