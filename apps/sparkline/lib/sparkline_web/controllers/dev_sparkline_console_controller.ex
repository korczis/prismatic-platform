defmodule SparklineWeb.DevSparklineConsoleController do
  @moduledoc """
  Development console for backend testing.
  ONLY available when Mix.env() == :dev AND DEV_CONSOLE_ENABLED=true.

  Zero-debug, click-only interface:
  Register (auto-confirm) -> Login (session) -> Grant exactly 100 credits -> Analyze (sync, direct call).
  NO LiveView. NO /api/v1 usage. NO dev_api_bypass. NO ApiAuth plugs. NO background tasks.
  """
  use SparklineWeb, :controller

  alias Sparkline.Analysis
  alias Sparkline.Analysis.Analysis, as: AnalysisSchema
  alias Sparkline.Analysis.Analyzer
  alias Sparkline.Auth
  alias Sparkline.Auth.User
  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.PlatformIntelligence.Builder, as: PlatformIntelligenceBuilder
  alias Sparkline.Repo
  alias Sparkline.Vision.Limits
  alias Sparkline.Vision.PerceptionResult
  alias Sparkline.Workspace
  alias Sparkline.Workspace.Workspace, as: WorkspaceSchema

  require Logger

  # Memory Safety: Whitelist-validated platform atom conversion
  # Prevents unbounded atom creation from user input (String.to_atom vulnerability)
  @known_platforms %{
    "linkedin" => :linkedin,
    "twitter" => :twitter,
    "x" => :x,
    "facebook" => :facebook,
    "instagram" => :instagram,
    "tiktok" => :tiktok,
    "youtube" => :youtube,
    "reddit" => :reddit,
    "threads" => :threads,
    "bluesky" => :bluesky,
    "mastodon" => :mastodon,
    "generic" => :generic
  }

  # Enforce dev gates on every action
  plug :enforce_dev_gates

  defp enforce_dev_gates(conn, _opts) do
    # Allow both dev and test environments for the dev console
    if (Mix.env() == :dev or Mix.env() == :test) and
         System.get_env("DEV_CONSOLE_ENABLED") == "true" do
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
      platform_str = params["platform"] || "linkedin"
      # Memory Safety: Whitelist-validated atom conversion (prevents atom table exhaustion)
      platform = Map.get(@known_platforms, platform_str, :generic)

      # Handle image upload if present - using unified Limits module
      {image_data, image_warning} =
        case params["image"] do
          %Plug.Upload{path: path, content_type: content_type} ->
            # Use Limits module for format validation
            if Limits.format_supported?(content_type) do
              case File.read(path) do
                {:ok, binary_data} ->
                  # Use Limits module for comprehensive validation
                  case Limits.validate_image(binary_data) do
                    {:ok, :valid} ->
                      {binary_data, nil}

                    {:ok, :needs_downscale, _dimensions} ->
                      # We'll let the Vision.Analyzer handle downscaling
                      {binary_data, nil}

                    {:error, reason} ->
                      Logger.warning("Image validation failed: #{inspect(reason)}")
                      error_message = Limits.format_error(reason)
                      {nil, "#{error_message} Proceeding with text-only analysis."}
                  end

                {:error, _} ->
                  Logger.error("Failed to read uploaded image file")
                  {nil, "Failed to read image file. Proceeding with text-only analysis."}
              end
            else
              Logger.warning("Invalid image type: #{content_type}")

              {nil,
               "Invalid image format: #{content_type}. Supported formats: #{Enum.join(Limits.supported_formats(), ", ")}. Proceeding with text-only analysis."}
            end

          _ ->
            {nil, nil}
        end

      # Create analysis with correct field mapping
      analysis_params = %{
        # Correct field name
        input_content: content,
        # platform field doesn't exist in Analysis schema, store in metadata if needed
        input_metadata: %{"platform" => platform, "has_image" => !is_nil(image_data)},
        analysis_type: "core",
        workspace_id: workspace_id,
        user_id: user_id,
        status: "pending"
      }

      # Create analysis record directly WITHOUT using create_analysis to avoid async processing
      # IMPORTANT: We insert with status "processing" to prevent any watchers from triggering
      analysis_params_with_processing = Map.put(analysis_params, :status, "processing")

      with {:ok, analysis} <-
             Repo.insert(
               AnalysisSchema.changeset(%AnalysisSchema{}, analysis_params_with_processing)
             ) do
        try do
          # Execute analysis synchronously and get result
          started_at = DateTime.utc_now()

          # Call analyzer with image data if present
          {:ok, result} =
            if image_data do
              # Use Vision.Analyzer for image analysis
              case Sparkline.Vision.Analyzer.analyze(image_data,
                     base_epistemic_confidence: 0.75,
                     platform: platform,
                     epistemic_context: %{
                       caption: content,
                       sources: ["user_upload"]
                     }
                   ) do
                {:ok, vision_result} ->
                  # Merge vision results with text analysis
                  text_result = Analyzer.analyze(analysis)
                  merge_vision_and_text_results(vision_result, text_result)

                {:error, {:vision_rejected, rejection_data}} ->
                  # Vision was rejected due to safety limits
                  Logger.warning("Vision rejected: #{inspect(rejection_data[:rejection_reason])}")
                  # Return text-only analysis with vision rejection info
                  text_result = Analyzer.analyze(analysis)
                  merge_rejection_with_text_results(rejection_data, text_result)

                {:error, reason} ->
                  Logger.error("Vision analysis failed: #{inspect(reason)}")
                  # Fallback to text-only analysis - ensure platform intelligence is built
                  analysis
                  |> Analyzer.analyze()
                  |> ensure_platform_intelligence()
              end
            else
              # Text-only analysis - ensure platform intelligence is built
              analysis
              |> Analyzer.analyze()
              |> ensure_platform_intelligence()
            end

          completed_at = DateTime.utc_now()

          # Calculate processing time
          processing_time_ms = DateTime.diff(completed_at, started_at, :millisecond)

          # Update the analysis with the result (single update, single source of truth)
          {:ok, _updated_analysis} =
            Analysis.update_analysis(analysis, %{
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

          # Build the flash message including any image warning
          flash_message =
            if image_warning do
              "#{image_warning} Analysis completed! Credits used: #{credits_to_string(used)}"
            else
              "Analysis completed! Credits used: #{credits_to_string(used)}"
            end

          flash_type = if image_warning, do: :warning, else: :info

          # Normalize the analysis result to ensure safe rendering
          normalized_result =
            normalize_analysis_result(%{
              response: result,
              credits_before: credits_before,
              credits_after: credits_after,
              credits_used: used
            })

          conn
          |> put_flash(flash_type, flash_message)
          |> render(:index,
            current_user: user,
            credit_balance: credits_after,
            transactions: transactions,
            analysis_result: normalized_result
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

  # Helper functions for safe rendering

  # Normalizes notices/warnings to strings for safe template rendering.
  #
  # Handles various input types:
  # - String -> String (pass through)
  # - Map with :message or "message" -> Extract message string
  # - Map without message -> JSON encode the map
  # - List -> Map each element with normalize_notice/1
  # - Struct -> Convert to map then normalize
  # - Other -> Convert to string
  defp normalize_notices(nil), do: nil
  defp normalize_notices([]), do: []

  defp normalize_notices(notices) when is_list(notices) do
    Enum.map(notices, &normalize_notice/1)
  end

  defp normalize_notices(single_notice), do: [normalize_notice(single_notice)]

  # Normalizes a single notice to a string.
  defp normalize_notice(notice) when is_binary(notice), do: notice

  defp normalize_notice(%{message: message}) when is_binary(message), do: message
  defp normalize_notice(%{"message" => message}) when is_binary(message), do: message

  # Handle maps with rich structure - extract key info
  defp normalize_notice(%{message: message, type: type, severity: severity})
       when is_binary(message) do
    "#{severity}: #{message} (#{type})"
  end

  defp normalize_notice(%{"message" => message, "type" => type, "severity" => severity})
       when is_binary(message) do
    "#{severity}: #{message} (#{type})"
  end

  # Fallback for maps without message - encode as JSON
  defp normalize_notice(notice) when is_map(notice) do
    case Jason.encode(notice) do
      {:ok, json} -> json
      {:error, _} -> "Warning: #{inspect(notice)}"
    end
  end

  # Handle structs
  defp normalize_notice(notice) when is_struct(notice) do
    notice |> Map.from_struct() |> normalize_notice()
  end

  # Fallback for other types
  defp normalize_notice(notice) do
    "#{inspect(notice)}"
  end

  # Normalizes recommendations structure for safe template rendering.
  # Ensures arrays within recommendations contain strings.
  defp normalize_recommendations(nil), do: nil

  defp normalize_recommendations(recommendations) when is_map(recommendations) do
    recommendations
    |> Enum.map(fn
      {"for_users", items} when is_list(items) ->
        {"for_users", Enum.map(items, &to_string/1)}

      {"for_providers", items} when is_list(items) ->
        {"for_providers", Enum.map(items, &to_string/1)}

      {key, value} ->
        {key, value}
    end)
    |> Map.new()
  end

  defp normalize_recommendations(recommendations), do: recommendations

  # Normalizes analysis result to ensure all warnings/notices are strings.
  defp normalize_analysis_result(%{response: response} = result) do
    normalized_response = normalize_response_warnings(response)
    %{result | response: normalized_response}
  end

  defp normalize_response_warnings(response) when is_map(response) do
    response
    |> normalize_path(["vision_analysis", "warnings"])
    |> normalize_path(["confidence", "adjustments"])
    |> normalize_path(["notices"])
    |> normalize_path(["warnings"])
  end

  defp normalize_response_warnings(response), do: response

  # Helper to safely update nested path if it exists
  defp normalize_path(map, path) when is_map(map) do
    case get_in(map, path) do
      nil ->
        map

      warnings when is_list(warnings) ->
        put_in(map, path, normalize_notices(warnings))

      single_warning ->
        put_in(map, path, normalize_notices([single_warning]))
    end
  end

  defp normalize_path(map, _path), do: map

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

  defp safe_get_vision_cost(vision_result) do
    case Map.get(vision_result, :cost) do
      nil ->
        0.0

      cost when is_map(cost) ->
        case Map.get(cost, :total) do
          nil -> 0.0
          %Decimal{} = total -> Decimal.to_float(total)
          total when is_float(total) -> total
          total when is_integer(total) -> total / 1.0
          _ -> 0.0
        end

      _ ->
        0.0
    end
  end

  defp merge_vision_and_text_results(vision_result, {:ok, text_result}) do
    # Safely extract perception data with defensive checks
    perception_data =
      case Map.get(vision_result, :perception) do
        nil -> nil
        perception -> PerceptionResult.to_map(perception)
      end

    # Extract platform from metadata for platform intelligence builder
    platform = get_in(text_result, ["metadata", "platform"]) || "x"
    request_params = %{platform: platform}

    # Build platform intelligence from :platform_gates (atom key in text_result)
    # FIXED: was accessing string key "platform_intelligence", now uses atom key via builder
    platform_intelligence = PlatformIntelligenceBuilder.build(text_result, request_params)

    # Merge vision analysis with text analysis results
    merged = %{
      # Include text analysis as base
      "analysis" => text_result["analysis"] || %{},
      # Add vision-specific results
      "vision_analysis" => %{
        "perception" => perception_data,
        "ocr_results" => Map.get(vision_result, :ocr_results),
        "hallucination_guard" => Map.get(vision_result, :hallucination_guard),
        "truth_laundering" => Map.get(vision_result, :truth_laundering),
        "confidence" => Map.get(vision_result, :confidence),
        "warnings" => normalize_notices(Map.get(vision_result, :warnings)),
        "recommendations" => normalize_recommendations(Map.get(vision_result, :recommendations))
      },
      # Platform intelligence from shared builder
      "platform_intelligence" => platform_intelligence,
      # Add combined metadata
      "metadata" =>
        Map.merge(
          text_result["metadata"] || %{},
          %{
            "has_vision" => true,
            "vision_cost" => safe_get_vision_cost(vision_result),
            "vision_request_id" => Map.get(vision_result, :request_id)
          }
        )
    }

    {:ok, merged}
  end

  defp merge_vision_and_text_results(_vision_result, error), do: error

  defp merge_rejection_with_text_results(rejection_data, {:ok, text_result}) do
    # Extract platform from metadata for platform intelligence builder
    platform = get_in(text_result, ["metadata", "platform"]) || "x"
    request_params = %{platform: platform}

    # Build platform intelligence from :platform_gates (atom key in text_result)
    # FIXED: was accessing string key "platform_intelligence", now uses atom key via builder
    platform_intelligence = PlatformIntelligenceBuilder.build(text_result, request_params)

    # Include rejection information in the result
    merged = %{
      # Include text analysis as base
      "analysis" => text_result["analysis"] || %{},
      # Add vision rejection info
      "vision_analysis" => %{
        "status" => "rejected",
        "rejection_reason" => Map.get(rejection_data, :rejection_reason),
        "error_message" => Map.get(rejection_data, :error_message),
        "recommendations" => normalize_recommendations(Map.get(rejection_data, :recommendations))
      },
      # Platform intelligence from shared builder
      "platform_intelligence" => platform_intelligence,
      # Add metadata
      "metadata" =>
        Map.merge(
          text_result["metadata"] || %{},
          %{
            "has_vision" => false,
            "vision_rejected" => true,
            "vision_rejection_reason" => inspect(Map.get(rejection_data, :rejection_reason))
          }
        )
    }

    {:ok, merged}
  end

  defp merge_rejection_with_text_results(_rejection_data, error), do: error

  # Helper to ensure text-only analysis results also get platform intelligence built
  # This handles the case where no vision analysis occurs
  defp ensure_platform_intelligence({:ok, text_result}) do
    # Extract platform from metadata
    platform = get_in(text_result, ["metadata", "platform"]) || "x"
    request_params = %{platform: platform}

    # Build platform intelligence from :platform_gates if not already present
    platform_intelligence =
      if text_result["platform_intelligence"] do
        # Already has platform intelligence (from merge functions)
        text_result["platform_intelligence"]
      else
        # Build from :platform_gates atom key
        # Note: Builder now handles both REAL and LEGACY gates shapes
        PlatformIntelligenceBuilder.build(text_result, request_params)
      end

    # Return updated result with platform intelligence
    {:ok, Map.put(text_result, "platform_intelligence", platform_intelligence)}
  end

  defp ensure_platform_intelligence(error), do: error
end
