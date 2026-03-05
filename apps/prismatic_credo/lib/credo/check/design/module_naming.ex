defmodule Credo.Check.Design.ModuleNaming do
  @moduledoc """
  Detects module names with anti-pattern suffixes like Manager, Handler, Utils, Helper.

  ## Rationale

  Based on NMND (No Mercy, No Doubts) doctrine enforcement and Elixir best practices,
  module names ending with Manager, Handler, Utils, or Helper are anti-patterns that
  indicate unclear responsibilities and violate single responsibility principle.
  These names are too generic and don't express the actual behavior or purpose.

  ## Historical Context

  - NMND optimized scanner: Multiple lines warn on generic naming patterns
  - Architectural issues: Unclear responsibilities lead to god modules
  - Maintenance problems: Generic names make code harder to understand
  - OTP violations: Manager/Handler naming conflicts with OTP patterns

  ## Safe Alternatives

  - Use domain-specific names that express actual behavior
  - Follow Elixir/OTP naming conventions (GenServer, Supervisor, etc.)
  - Use verb-based names for processes (Scheduler, Coordinator, Monitor)
  - Use noun-based names for data structures (Account, Order, Invoice)
  - Use context-based names for bounded contexts (Billing, Authentication)

  ## Example

      # Bad - Generic anti-patterns
      defmodule MyApp.UserManager do  # ❌ Too generic
        def create_user(_), do: :ok
        def update_user(_), do: :ok
        def delete_user(_), do: :ok
        def send_email(_), do: :ok  # Mixed responsibilities
      end

      defmodule MyApp.DatabaseHandler do  # ❌ Implementation detail in name
        def insert(_), do: :ok
        def update(_), do: :ok
      end

      defmodule MyApp.Utils do  # ❌ Catch-all module
        def format_date(_), do: :ok
        def parse_json(_), do: :ok
        def encrypt(_), do: :ok
      end

      defmodule MyApp.EmailHelper do  # ❌ Generic helper
        def send_welcome_email(_), do: :ok
      end

      # Good - Domain-specific, behavior-expressing names
      defmodule MyApp.Accounts do  # ✅ Domain context
        def register_user(_), do: :ok
        def update_profile(_), do: :ok
        def deactivate_user(_), do: :ok
      end

      defmodule MyApp.UserNotifier do  # ✅ Specific responsibility
        def send_welcome_email(_), do: :ok
        def send_password_reset(_), do: :ok
      end

      defmodule MyApp.Repo do  # ✅ Ecto convention
        use Ecto.Repo, otp_app: :my_app
      end

      defmodule MyApp.TaskScheduler do  # ✅ Specific behavior
        use GenServer
        # Task scheduling logic
      end

      defmodule MyApp.DateFormat do  # ✅ Specific purpose
        def format_iso8601(_), do: :ok
        def parse_user_input(_), do: :ok
      end

      defmodule MyApp.JSONCodec do  # ✅ Specific data transformation
        def encode(_), do: :ok
        def decode(_), do: :ok
      end

      defmodule MyApp.Crypto do  # ✅ Domain-specific operations
        def encrypt(_), do: :ok
        def decrypt(_), do: :ok
        def hash(_), do: :ok
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    forbidden_suffixes: ["Manager", "Handler", "Utils", "Helper"],
    exclude_test_files: false
  ]

  use Credo.Check,
    category: :design,
    base_priority: :high,
    exit_status: 2

  alias Credo.Check.Params
  alias Credo.IssueMeta

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    forbidden_suffixes = Params.get(params, :forbidden_suffixes, @default_params)
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)

    if should_check?(source_file.filename, exclude_test_files) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, forbidden_suffixes))
    else
      []
    end
  end

  defp should_check?(filename, exclude_test_files) do
    # Optionally skip test files (though anti-patterns are bad there too)
    is_test_file =
      String.ends_with?(filename, "_test.exs") or
        String.contains?(filename, "/test/")

    case exclude_test_files do
      true -> not is_test_file
      false -> true
    end
  end

  # Match defmodule with module name
  defp traverse(
         {:defmodule, meta, [{:__aliases__, _, module_parts} | _]} = ast,
         issues,
         issue_meta,
         forbidden_suffixes
       ) do
    case check_module_name(module_parts, forbidden_suffixes) do
      {:violation, suffix} ->
        line_no = extract_line_number(meta)
        module_name = Module.concat(module_parts)
        issue = issue_for(issue_meta, line_no, module_name, suffix)
        {ast, [issue | issues]}

      :ok ->
        {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _forbidden_suffixes) do
    {ast, issues}
  end

  defp check_module_name(module_parts, forbidden_suffixes) do
    case List.last(module_parts) do
      nil ->
        :ok

      last_part when is_atom(last_part) ->
        module_name = Atom.to_string(last_part)

        case Enum.find(forbidden_suffixes, &String.ends_with?(module_name, &1)) do
          nil -> :ok
          suffix -> {:violation, suffix}
        end

      _ ->
        :ok
    end
  end

  defp extract_line_number(meta) do
    case meta do
      %{line: line} -> line
      meta when is_list(meta) -> Keyword.get(meta, :line)
      _ -> 1
    end
  end

  defp issue_for(issue_meta, line_no, module_name, suffix) do
    format_issue(
      issue_meta,
      message:
        "Module name `#{module_name}` ends with `#{suffix}` which is an anti-pattern. Use domain-specific names that express actual behavior.",
      trigger: "#{suffix}",
      line_no: line_no,
      severity: :high
    )
  end
end
