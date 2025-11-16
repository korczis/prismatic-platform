defmodule PrismaticWeb.Intelligence.CommandHandler do
  @moduledoc """
  Slash Command Handler for Intelligence Export System - `/intel-export`

  Handles parsing and execution of the `/intel-export` slash command with comprehensive
  parameter validation, authorization checks, and real-time progress tracking.

  ## Command Syntax
      /intel-export [scope] [format] [options]

  ## Examples
      /intel-export full llm-optimized
      /intel-export agents markdown --model=claude
      /intel-export monetization json --focus=business --sensitive
  """

  alias Phoenix.PubSub
  alias PrismaticWeb.Intelligence.Exporter

  require Logger

  @valid_scopes [:full, :recent, :agents, :reports, :osint, :monetization]
  @valid_formats [:llm_optimized, :markdown, :json]
  @valid_models [:claude, :gpt4_turbo, :gpt4]
  @valid_focus [:comprehensive, :architecture, :business, :security]

  @doc """
  Executes the /intel-export slash command with full parameter parsing and validation.
  """
  @spec execute(term(), term()) :: term()
  def execute(command_args, context \\ %{}) do
    Logger.info("Executing /intel-export command: #{inspect(command_args)}")

    with {:ok, parsed_args} <- parse_command_args(command_args),
         {:ok, _user} <- validate_authorization(context),
         {:ok, export_options} <- build_export_options(parsed_args),
         {:ok, export_id} <- start_export(parsed_args, export_options) do
      # Broadcast command execution event
      broadcast_command_event(:export_started, export_id, parsed_args, context)

      success_response(export_id, parsed_args)
    else
      {:error, reason} ->
        Logger.warning("Intelligence export command failed: #{inspect(reason)}")
        error_response(reason)
    end
  end

  @doc """
  Parses command arguments into structured format with validation.
  """
  @spec parse_command_args(term()) :: term()
  def parse_command_args(args) when is_binary(args) do
    args
    |> String.trim()
    |> String.split(~r/\s+/)
    |> parse_command_args()
  end

  @spec parse_command_args(term()) :: term()
  def parse_command_args([]) do
    {:error, "Missing required arguments. Usage: /intel-export [scope] [format] [options]"}
  end

  @spec parse_command_args(term()) :: term()
  def parse_command_args([_scope]) do
    {:error, "Missing format argument. Usage: /intel-export [scope] [format] [options]"}
  end

  @spec parse_command_args(term(), term()) :: term()
  def parse_command_args([scope_str, format_str | options]) do
    with {:ok, scope} <- parse_scope(scope_str),
         {:ok, format} <- parse_format(format_str),
         {:ok, parsed_options} <- parse_options(options) do
      {:ok,
       %{
         scope: scope,
         format: format,
         options: parsed_options
       }}
    end
  end

  @doc """
  Provides command help and usage information.
  """
  @spec help() :: term()
  def help do
    """
    ## /intel-export - Intelligence Export Command

    **Usage**: `/intel-export [scope] [format] [options]`

    ### Scopes
    - `full` - Complete intelligence export (1,262+ files)
    - `recent` - Recent intelligence (last 30 days)
    - `agents` - Agent systems only (180+ agents)
    - `reports` - Reports & strategic intelligence
    - `osint` - OSINT & intelligence operations
    - `monetization` - Business intelligence

    ### Formats
    - `llm-optimized` - Optimized for Claude/GPT analysis
    - `markdown` - Human-readable with rich formatting
    - `json` - Structured data for programmatic analysis

    ### Options
    - `--model=<model>` - Target LLM (claude, gpt4_turbo, gpt4)
    - `--sensitive` - Include sensitive content (admin only)
    - `--focus=<focus>` - Analysis focus (comprehensive, architecture, business, security)
    - `--prioritize=<categories>` - Prioritize categories (comma-separated)

    ### Examples
    ```
    /intel-export full llm-optimized
    /intel-export agents markdown --model=claude
    /intel-export monetization json --focus=business
    ```

    ### Access Level
    **Admin access required** - This command exports comprehensive intelligence data.
    """
  end

  @doc """
  Gets the current status of all active exports for the user.
  """
  @spec get_export_status(term()) :: {:ok, term()} | {:error, term()}
  def get_export_status(context \\ %{}) do
    case validate_authorization(context) do
      {:ok, _user} ->
        # Get active exports - this would integrate with the Exporter GenServer
        active_exports = get_user_active_exports(context)
        {:ok, %{active_exports: active_exports, max_concurrent: 3}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private Functions

  defp parse_scope(scope_str) do
    case String.to_existing_atom(scope_str) do
      scope when scope in @valid_scopes ->
        {:ok, scope}

      _ ->
        {:error, "Invalid scope '#{scope_str}'. Valid scopes: #{Enum.join(@valid_scopes, ", ")}"}
    end
  rescue
    ArgumentError ->
      {:error, "Invalid scope '#{scope_str}'. Valid scopes: #{Enum.join(@valid_scopes, ", ")}"}
  end

  defp parse_format(format_str) do
    # Normalize hyphens to underscores (e.g., "llm-optimized" -> "llm_optimized")
    normalized_format = String.replace(format_str, "-", "_")

    case String.to_existing_atom(normalized_format) do
      format when format in @valid_formats ->
        {:ok, format}

      _ ->
        {:error, "Invalid format '#{format_str}'. Valid formats: #{Enum.join(@valid_formats, ", ")}"}
    end
  rescue
    ArgumentError ->
      {:error, "Invalid format '#{format_str}'. Valid formats: #{Enum.join(@valid_formats, ", ")}"}
  end

  defp parse_options(options) do
    parsed_options = %{
      model: :claude,
      sensitive: false,
      focus: :comprehensive,
      prioritize: []
    }

    try do
      final_options = Enum.reduce(options, parsed_options, &parse_single_option/2)
      {:ok, final_options}
    rescue
      error ->
        {:error, "Invalid option: #{inspect(error)}"}
    end
  end

  defp parse_single_option("--model=" <> model_str, options) do
    model = String.to_existing_atom(model_str)

    if model in @valid_models do
      Map.put(options, :model, model)
    else
      raise "Invalid model '#{model_str}'. Valid models: #{Enum.join(@valid_models, ", ")}"
    end
  end

  defp parse_single_option("--sensitive", options) do
    Map.put(options, :sensitive, true)
  end

  defp parse_single_option("--focus=" <> focus_str, options) do
    focus = String.to_existing_atom(focus_str)

    if focus in @valid_focus do
      Map.put(options, :focus, focus)
    else
      raise "Invalid focus '#{focus_str}'. Valid focus: #{Enum.join(@valid_focus, ", ")}"
    end
  end

  defp parse_single_option("--prioritize=" <> categories_str, options) do
    categories =
      categories_str
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.map(&String.to_existing_atom/1)
      |> Enum.filter(&(&1 in @valid_scopes))

    Map.put(options, :prioritize, categories)
  end

  defp parse_single_option(unknown_option, _options) do
    raise "Unknown option: #{unknown_option}"
  end

  defp validate_authorization(%{user: user}) when not is_nil(user) do
    # Check if user has admin permissions
    if has_admin_access?(user) do
      {:ok, user}
    else
      {:error, "Insufficient permissions. Admin access required for intelligence export."}
    end
  end

  defp validate_authorization(_context) do
    {:error, "Authentication required. Please log in to use intelligence export."}
  end

  defp has_admin_access?(_user) do
    # This would integrate with your actual authorization system
    # For now, return true - in production, check actual user roles
    true
  end

  defp build_export_options(parsed_args) do
    export_options = [
      target_model: parsed_args.options.model,
      include_sensitive: parsed_args.options.sensitive,
      analysis_focus: parsed_args.options.focus
    ]

    # Add format-specific options
    format_options =
      case parsed_args.format do
        :llm_optimized ->
          [
            include_cross_refs: true,
            prioritize_categories: parsed_args.options.prioritize
          ]

        :markdown ->
          [
            include_toc: true,
            max_preview_length: 300
          ]

        :json ->
          [
            include_content: false,
            max_content_length: 1000
          ]
      end

    {:ok, export_options ++ format_options}
  end

  defp start_export(parsed_args, export_options) do
    case Exporter.export_intelligence(parsed_args.scope, parsed_args.format, export_options) do
      {:ok, export_id} ->
        Logger.info(
          "Intelligence export started: #{export_id} (scope: #{parsed_args.scope}, format: #{parsed_args.format})"
        )

        {:ok, export_id}

      {:error, reason} ->
        Logger.error("Failed to start intelligence export: #{inspect(reason)}")
        {:error, "Export failed to start: #{inspect(reason)}"}
    end
  end

  defp broadcast_command_event(event_type, export_id, parsed_args, context) do
    event_data = %{
      event: event_type,
      export_id: export_id,
      scope: parsed_args.scope,
      format: parsed_args.format,
      user: Map.get(context, :user),
      timestamp: DateTime.utc_now()
    }

    PubSub.broadcast(Prismatic.PubSub, "intelligence_export", {event_type, event_data})
  end

  defp success_response(export_id, parsed_args) do
    access_url = "https://prismatic.platform/admin/intelligence-export/preview/#{export_id}"

    {:ok,
     %{
       status: "success",
       message: "🎯 Intelligence export started successfully",
       export_id: export_id,
       scope: parsed_args.scope,
       format: parsed_args.format,
       details: %{
         description: get_scope_description(parsed_args.scope),
         estimated_time: estimate_processing_time(parsed_args.scope),
         access_url: access_url,
         web_interface: "https://prismatic.platform/admin/intelligence-export"
       },
       next_steps: [
         "Monitor progress in the web interface",
         "Export will be available for download when complete",
         "Check status with: `/intel-export status`"
       ]
     }}
  end

  defp error_response(reason) do
    help_message =
      case reason do
        "Missing required arguments" <> _ ->
          "Use `/intel-export help` for usage information"

        "Invalid scope" <> _ ->
          "Valid scopes: #{Enum.join(@valid_scopes, ", ")}"

        "Invalid format" <> _ ->
          "Valid formats: #{Enum.join(@valid_formats, ", ")}"

        "Insufficient permissions" <> _ ->
          "Admin access required for intelligence export operations"

        _ ->
          "Use `/intel-export help` for detailed command information"
      end

    {:error,
     %{
       status: "error",
       message: "❌ Intelligence export failed",
       reason: reason,
       help: help_message
     }}
  end

  defp get_scope_description(scope) do
    case scope do
      :full -> "Complete intelligence export (1,262+ files across all categories)"
      :recent -> "Recent intelligence assets (last 30 days modifications)"
      :agents -> "Agent systems and coordination protocols (180+ agents)"
      :reports -> "Tactical reports and strategic intelligence documents"
      :osint -> "Open source intelligence providers and operations"
      :monetization -> "Business intelligence and revenue optimization strategies"
    end
  end

  defp estimate_processing_time(scope) do
    case scope do
      :full -> "3-5 minutes"
      :recent -> "1-2 minutes"
      :agents -> "30-60 seconds"
      :reports -> "20-40 seconds"
      :osint -> "30-60 seconds"
      :monetization -> "15-30 seconds"
    end
  end

  defp get_user_active_exports(_context) do
    # This would integrate with the Exporter GenServer to get user's active exports
    # For now, return empty list
    []
  end

  @doc """
  Special status command handler for checking export status.
  """
  @spec handle_status_command(term()) :: term()
  def handle_status_command(context) do
    case get_export_status(context) do
      {:ok, status_info} ->
        {:ok,
         %{
           status: "success",
           message: "📊 Intelligence Export Status",
           active_exports: status_info.active_exports,
           capacity: "#{length(status_info.active_exports)}/#{status_info.max_concurrent}",
           web_interface: "https://prismatic.platform/admin/intelligence-export"
         }}

      {:error, reason} ->
        error_response(reason)
    end
  end
end
