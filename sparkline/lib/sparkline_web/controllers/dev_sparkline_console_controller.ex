defmodule SparklineWeb.DevSparklineConsoleController do
  @moduledoc """
  Development console for backend testing.
  ONLY available when Mix.env() == :dev AND DEV_CONSOLE_ENABLED=true.

  Zero-debug, click-only interface:
  Register (auto-confirm) -> Login (session) -> Grant exactly 100 credits -> Analyze (sync, direct call).
  NO LiveView. NO /api/v1 usage. NO dev_api_bypass. NO ApiAuth plugs. NO background tasks.
  """
  use SparklineWeb, :controller

  alias Sparkline.Auth
  alias Sparkline.Auth.User
  alias Sparkline.Workspace
  alias Sparkline.Workspace.Workspace, as: WorkspaceSchema
  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Analysis
  alias Sparkline.Analysis.Analyzer
  alias Sparkline.Analysis.Analysis, as: AnalysisSchema
  alias Sparkline.Repo

  require Logger

  # Enforce dev gates on every action
  plug :enforce_dev_gates

  defp enforce_dev_gates(conn, _opts) do
    if Mix.env() == :dev and System.get_env("DEV_CONSOLE_ENABLED") == "true" do
      conn
    else
      conn
      |> put_flash(
        :error,
        "Dev console is only available in dev mode with DEV_CONSOLE_ENABLED=true"
      )
      |> redirect(to: "/")
      |> halt()
    end
  end

  def index(conn, _params) do
    # Get current session data
    user_id = get_session(conn, :dev_user_id)
    workspace_id = get_session(conn, :dev_workspace_id)

    # Load user and workspace data if logged in
    {current_user, credit_balance, transactions} =
      if user_id && workspace_id do
        user = load_user_with_workspace(user_id, workspace_id)
        balance = get_credit_balance(workspace_id)
        txns = get_recent_transactions(workspace_id, 10)
        {user, balance, txns}
      else
        {nil, 0, []}
      end

    render(conn, :index,
      current_user: current_user,
      credit_balance: credit_balance,
      transactions: transactions,
      analysis_result: nil
    )
  end

  def register(conn, %{"email" => email, "password" => password}) do
    case Auth.register_user(%{
           email: email,
           password: password,
           password_confirmation: password,
           name: email |> String.split("@") |> hd()
         }) do
      {:ok, user} ->
        # DEV: Auto-confirm user for easier testing
        confirmed_user = auto_confirm_user_for_dev(user)

        # Check if user already has a workspace (idempotent)
        case Workspace.list_user_workspaces(confirmed_user) do
          [{workspace, _role} | _] ->
            # User already has workspace, just use it
            conn
            |> put_session(:dev_user_id, confirmed_user.id)
            |> put_session(:dev_workspace_id, workspace.id)
            |> put_flash(:info, "User already exists! Using workspace: #{workspace.id}")
            |> redirect(to: "/dev/sparkline_console")

          [] ->
            # Create default workspace with proper owner_id
            case Workspace.create_workspace(confirmed_user, %{
                   name: "#{confirmed_user.email}'s Workspace",
                   slug: String.downcase(String.replace(confirmed_user.email, "@", "-")),
                   owner_id: confirmed_user.id,
                   subscription_plan: "free"
                 }) do
              {:ok, workspace} ->
                conn
                |> put_session(:dev_user_id, confirmed_user.id)
                |> put_session(:dev_workspace_id, workspace.id)
                |> put_flash(
                  :info,
                  "User registered & auto-confirmed! Workspace: #{workspace.id}"
                )
                |> redirect(to: "/dev/sparkline_console")

              {:error, _changeset} ->
                conn
                |> put_flash(:error, "User created but workspace creation failed")
                |> redirect(to: "/dev/sparkline_console")
            end
        end

      {:error, changeset} ->
        errors = format_changeset_errors(changeset)

        conn
        |> put_flash(:error, "Registration failed: #{errors}")
        |> redirect(to: "/dev/sparkline_console")
    end
  end

  def login(conn, %{"email" => email, "password" => password}) do
    case Auth.authenticate_user(email, password) do
      {:ok, user, _access_token, _refresh_token} ->
        # Get user's first workspace
        case Workspace.list_user_workspaces(user) do
          [{workspace, _role} | _] ->
            conn
            |> put_session(:dev_user_id, user.id)
            |> put_session(:dev_workspace_id, workspace.id)
            |> put_flash(:info, "Logged in! Workspace: #{workspace.id}")
            |> redirect(to: "/dev/sparkline_console")

          [] ->
            conn
            |> put_flash(:error, "No workspace found for user")
            |> redirect(to: "/dev/sparkline_console")
        end

      {:error, :invalid_credentials} ->
        conn
        |> put_flash(:error, "Invalid email or password")
        |> redirect(to: "/dev/sparkline_console")

      {:error, :account_locked} ->
        conn
        |> put_flash(:error, "Account is locked due to too many failed attempts")
        |> redirect(to: "/dev/sparkline_console")

      {:error, reason} ->
        conn
        |> put_flash(:error, "Login failed: #{inspect(reason)}")
        |> redirect(to: "/dev/sparkline_console")
    end
  end

  def logout(conn, _params) do
    conn
    |> clear_session()
    |> put_flash(:info, "Logged out successfully")
    |> redirect(to: "/dev/sparkline_console")
  end

  def grant_100(conn, _params) do
    workspace_id = get_session(conn, :dev_workspace_id)

    if workspace_id do
      # Hardcoded to exactly 100 credits
      amount_int = 100
      description = "Dev console credit grant"

      case CreditLedgerRepository.add_credit(workspace_id, amount_int, description) do
        {:ok, _transaction} ->
          conn
          |> put_flash(:info, "#{amount_int} credits granted successfully!")
          |> redirect(to: "/dev/sparkline_console")

        {:error, reason} ->
          conn
          |> put_flash(:error, "Failed to grant credits: #{inspect(reason)}")
          |> redirect(to: "/dev/sparkline_console")
      end
    else
      conn
      |> put_flash(:error, "Please login first")
      |> redirect(to: "/dev/sparkline_console")
    end
  end

  def analyze(conn, params) do
    user_id = get_session(conn, :dev_user_id)
    workspace_id = get_session(conn, :dev_workspace_id)

    if user_id && workspace_id do
      # Get balance before analysis
      credits_before = get_credit_balance(workspace_id)

      # Map params to correct field names
      content = params["content"] || ""
      # Default platform if not provided
      platform = params["platform"] || "linkedin"

      # Create analysis with correct field mapping
      analysis_params = %{
        # Correct field name
        input_content: content,
        # platform field doesn't exist in Analysis schema, store in metadata if needed
        input_metadata: %{"platform" => platform},
        analysis_type: "lite",
        workspace_id: workspace_id,
        user_id: user_id,
        status: "pending"
      }

      # Create analysis record directly WITHOUT using create_analysis to avoid async processing
      # IMPORTANT: We insert with status "processing" to prevent any watchers from triggering
      analysis_params_with_processing = Map.put(analysis_params, :status, "processing")

      with {:ok, analysis} <- Repo.insert(AnalysisSchema.changeset(%AnalysisSchema{}, analysis_params_with_processing)) do
        try do
          # Execute analysis synchronously and get result
          started_at = DateTime.utc_now()
          {:ok, result} = Analyzer.analyze(analysis)
          completed_at = DateTime.utc_now()

          # Calculate processing time
          processing_time_ms = DateTime.diff(completed_at, started_at, :millisecond)

          # Update the analysis with the result (single update, single source of truth)
          {:ok, _updated_analysis} = Analysis.update_analysis(analysis, %{
            status: "completed",
            result_data: result,
            started_at: started_at,
            completed_at: completed_at,
            processing_time_ms: processing_time_ms
          })

            # Get balance after analysis
            credits_after = get_credit_balance(workspace_id)

            # Calculate credits used safely
            used = credits_used(credits_before, credits_after)

            # Load fresh data
            user = load_user_with_workspace(user_id, workspace_id)
            transactions = get_recent_transactions(workspace_id, 10)

            conn
            |> put_flash(
              :info,
              "Analysis completed! Credits used: #{credits_to_string(used)}"
            )
            |> render(:index,
              current_user: user,
              credit_balance: credits_after,
              transactions: transactions,
              analysis_result: %{
                response: result,
                credits_before: credits_before,
                credits_after: credits_after,
                credits_used: used
              }
            )
          rescue
            e ->
              Logger.error("Analysis processing failed: #{inspect(e)}")

              user = load_user_with_workspace(user_id, workspace_id)
              balance = get_credit_balance(workspace_id)
              transactions = get_recent_transactions(workspace_id, 10)

              conn
              |> put_flash(:error, "Analysis processing failed: #{Exception.message(e)}")
              |> render(:index,
                current_user: user,
                credit_balance: balance,
                transactions: transactions,
                analysis_result: nil
              )
          end
      else
        {:error, changeset} ->
          # Handle validation errors gracefully
          errors = format_changeset_errors(changeset)
          Logger.error("Analysis creation failed: #{errors}")

          user = load_user_with_workspace(user_id, workspace_id)
          balance = get_credit_balance(workspace_id)
          transactions = get_recent_transactions(workspace_id, 10)

          conn
          |> put_flash(:error, "Analysis creation failed: #{errors}")
          |> render(:index,
            current_user: user,
            credit_balance: balance,
            transactions: transactions,
            analysis_result: nil
          )
      end
    else
      conn
      |> put_flash(:error, "Please login first")
      |> redirect(to: "/dev/sparkline_console")
    end
  end

  # Private helpers

  defp load_user_with_workspace(user_id, workspace_id) do
    user = Repo.get(User, user_id)
    workspace = Repo.get(WorkspaceSchema, workspace_id)

    if user && workspace do
      Map.put(user, :workspace, workspace)
    else
      nil
    end
  end

  defp get_credit_balance(workspace_id) do
    case CreditLedgerRepository.get_balance(workspace_id) do
      {:ok, balance} -> balance
      _ -> 0
    end
  end

  defp get_recent_transactions(workspace_id, limit) do
    case CreditLedgerRepository.get_transactions(workspace_id, limit: limit) do
      {:ok, txns} -> txns
      _ -> []
    end
  end

  defp auto_confirm_user_for_dev(user) do
    user
    |> User.confirm_changeset()
    |> Repo.update!()
  end

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.map(fn {field, errors} ->
      # Convert field atom to string safely
      field_name = to_string(field)
      # Ensure errors is a list and join them
      error_messages = List.wrap(errors) |> Enum.join(", ")
      "#{field_name}: #{error_messages}"
    end)
    |> Enum.join("; ")
  end

  defp credits_used(credits_before, credits_after) do
    before_val = credits_before || Decimal.new(0)
    after_val = credits_after || Decimal.new(0)

    cond do
      match?(%Decimal{}, before_val) or match?(%Decimal{}, after_val) ->
        # normalize both to Decimal
        b = if match?(%Decimal{}, before_val), do: before_val, else: Decimal.new(before_val)
        a = if match?(%Decimal{}, after_val), do: after_val, else: Decimal.new(after_val)
        Decimal.sub(b, a)

      is_integer(before_val) and is_integer(after_val) ->
        before_val - after_val

      true ->
        # last resort: attempt numeric conversion, else 0
        0
    end
  end

  defp credits_to_string(%Decimal{} = d), do: Decimal.to_string(d, :normal)
  defp credits_to_string(i) when is_integer(i), do: Integer.to_string(i)
  defp credits_to_string(other), do: to_string(other)
end
