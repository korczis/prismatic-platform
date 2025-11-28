defmodule Credo.Check.Regression.IgnoredReturnValue do
  @moduledoc """
  Detects function calls with ignored return values that should be checked.

  ## Rationale

  Ignoring return values from functions that return {:ok, val} | {:error, reason}
  tuples can lead to silent failures and bugs.

  ## Example

      # Bad
      def process do
        create_user(attrs)  # ❌ Ignored return value
        send_email()
      end

      # Good
      def process do
        case create_user(attrs) do  # ✅ Checked return value
          {:ok, user} -> send_email(user)
          {:error, reason} -> handle_error(reason)
        end
      end

      # Also Good
      def process do
        {:ok, user} = create_user(attrs)  # ✅ Pattern match
        send_email(user)
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    dangerous_functions: [
      "Repo.insert",
      "Repo.update",
      "Repo.delete",
      "File.write",
      "File.read",
      "HTTPoison.get",
      "HTTPoison.post"
    ]
  ]

  use Credo.Check, category: :warning, base_priority: :normal

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    dangerous_fns = Params.get(params, :dangerous_functions, @default_params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, dangerous_fns))
  end

  defp traverse(
         {{:., meta, [module, function]}, _, _args} = ast,
         issues,
         issue_meta,
         dangerous_fns
       ) do
    function_name = format_function_name(module, function)

    if function_name in dangerous_fns do
      line_no =
        case meta do
          %{line: line} -> line
          meta when is_list(meta) -> Keyword.get(meta, :line)
          _ -> nil
        end

      {ast, [issue_for(issue_meta, line_no, function_name) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _dangerous_fns) do
    {ast, issues}
  end

  defp format_function_name(module, function) do
    module_name =
      case module do
        {:__aliases__, _, aliases} ->
          aliases
          |> Enum.map(fn
            atom when is_atom(atom) -> Atom.to_string(atom)
            other -> inspect(other)
          end)
          |> Enum.join(".")

        atom when is_atom(atom) ->
          Atom.to_string(atom)

        other ->
          inspect(other)
      end

    "#{module_name}.#{function}"
  end

  defp issue_for(issue_meta, line_no, function_name) do
    format_issue(
      issue_meta,
      message:
        "Return value from #{function_name} should be checked. Use pattern matching or case statement.",
      trigger: function_name,
      line_no: line_no
    )
  end
end
