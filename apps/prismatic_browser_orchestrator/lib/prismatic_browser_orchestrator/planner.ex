# TACH:EXEMPT - 13 tests in planner_test.exs covering context building and output validation
defmodule PrismaticBrowserOrchestrator.Planner do
  @moduledoc """
  Behaviour and contract validation for browser action planners.

  The planner receives structured context about the current task state
  and proposes the next typed action. Planner output is ALWAYS validated
  against a strict schema before execution - no raw planner text is
  ever executed directly.

  ## Planner Input

  The planner receives a map with:
  - `goal` - what the task aims to accomplish
  - `current_url` - current page URL
  - `page_title` - current page title
  - `visible_text_summary` - truncated visible text (max 2000 chars)
  - `available_actions` - list of valid action types
  - `recent_steps` - last 5 steps with outcomes
  - `policy_constraints` - active domain restrictions
  - `known_failures` - recent error messages

  ## Planner Output

  Must return a valid `BrowserAction` struct or `{:error, reason}`.
  Invalid/malformed output results in a `:blocked` action.
  """

  alias PrismaticBrowser.Types.{Action, Target}
  alias PrismaticBrowserOrchestrator.Types.TaskState

  @doc """
  Propose the next browser action given the current task context.
  """
  @callback plan(context :: map()) :: {:ok, Action.t()} | {:error, term()}

  @doc """
  Build the planner input context from the current task state.
  """
  @spec build_context(TaskState.t()) :: map()
  def build_context(%TaskState{} = state) do
    recent_steps =
      state.steps
      |> Enum.take(-5)
      |> Enum.map(fn step ->
        %{
          index: step.index,
          action_type: step.action.type,
          status: step.status,
          error: step.error,
          url_after: if(step.snapshot_after, do: step.snapshot_after.url)
        }
      end)

    %{
      goal: state.goal,
      current_url: state.current_url || state.start_url,
      page_title: state.current_title || "",
      visible_text_summary: truncate_text(state),
      available_actions: Action.valid_types(),
      recent_steps: recent_steps,
      policy_constraints: %{
        allowed_domains: state.allowed_domains,
        denied_domains: state.denied_domains
      },
      known_failures: Enum.take(state.errors, -3),
      step_count: state.step_index,
      max_steps: state.max_steps
    }
  end

  @doc """
  Validate and parse raw planner output (e.g. from JSON) into a typed `Action`.

  Returns `{:ok, action}` if valid, or `{:ok, blocked_action}` on parse failure.
  Never raises. Never returns raw text for execution.
  """
  @spec validate_output(map()) :: {:ok, Action.t()}
  def validate_output(raw) when is_map(raw) do
    with {:ok, type} <- parse_action_type(raw),
         {:ok, target} <- parse_target(raw),
         {:ok, value} <- parse_value(raw, type),
         reason <- Map.get(raw, "reason", "planner action"),
         risk <- parse_risk(raw),
         confidence <- parse_confidence(raw) do
      Action.new(%{
        type: type,
        target: target,
        value: value,
        reason: reason,
        risk: risk,
        confidence: confidence
      })
    else
      {:error, reason} ->
        {:ok,
         %Action{
           type: :blocked,
           reason: "planner output validation failed: #{reason}",
           risk: :high,
           confidence: 0.0
         }}
    end
  end

  def validate_output(_) do
    {:ok,
     %Action{
       type: :blocked,
       reason: "planner output was not a valid map",
       risk: :high,
       confidence: 0.0
     }}
  end

  # Parsing helpers

  defp parse_action_type(%{"action" => type}) when is_binary(type) do
    try do
      atom = String.to_existing_atom(type)

      if atom in Action.valid_types() do
        {:ok, atom}
      else
        {:error, "unknown action type: #{type}"}
      end
    rescue
      ArgumentError -> {:error, "unknown action type atom: #{type}"}
    end
  end

  defp parse_action_type(_), do: {:error, "missing or invalid 'action' field"}

  defp parse_target(%{"target" => target}) when is_map(target) do
    strategy =
      case Map.get(target, "strategy", Map.get(target, :strategy)) do
        s when is_binary(s) ->
          try do
            {:ok, String.to_existing_atom(s)}
          rescue
            ArgumentError -> {:error, "unknown target strategy: #{s}"}
          end

        s when is_atom(s) ->
          {:ok, s}

        nil ->
          {:ok, :css}
      end

    case strategy do
      {:ok, strat} ->
        value = Map.get(target, "value", Map.get(target, :value, ""))

        if is_binary(value) and value != "" do
          Target.new(%{strategy: strat, value: value, role_name: Map.get(target, "role_name")})
        else
          {:error, "target value must be a non-empty string"}
        end

      error ->
        error
    end
  end

  defp parse_target(_), do: {:ok, nil}

  defp parse_value(%{"value" => value}, _type) when is_binary(value), do: {:ok, value}
  defp parse_value(_, :goto), do: {:error, "goto action requires a 'value' (URL)"}
  defp parse_value(_, :type), do: {:error, "type action requires a 'value' (text)"}
  defp parse_value(_, _), do: {:ok, nil}

  defp parse_risk(%{"risk" => "high"}), do: :high
  defp parse_risk(%{"risk" => "medium"}), do: :medium
  defp parse_risk(_), do: :low

  defp parse_confidence(%{"confidence" => c}) when is_float(c) and c >= 0.0 and c <= 1.0, do: c
  defp parse_confidence(%{"confidence" => c}) when is_integer(c), do: c / 1.0
  defp parse_confidence(_), do: 0.5

  defp truncate_text(%TaskState{current_snapshot: %{visible_text_summary: text}}) when is_binary(text) do
    String.slice(text, 0, 2000)
  end

  defp truncate_text(_), do: ""
end
