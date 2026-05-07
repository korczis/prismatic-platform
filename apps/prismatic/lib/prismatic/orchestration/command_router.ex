defmodule Prismatic.Orchestration.CommandRouter do
  @moduledoc """
  OSINT command routing for orchestration API.

  Routes commands to appropriate agent societies and investigation workflows.
  """

  alias Prismatic.Orchestration.Commands.OSINTCzechICO
  alias Prismatic.Orchestration.SessionManager

  require Logger

  @doc """
  Route command to appropriate handler.
  """
  @spec route_command(term(), term()) :: term()
  def route_command(command_name, params) do
    case get_command_handler(command_name) do
      nil ->
        {:error, :unknown_command}

      handler ->
        execute_handler(handler, params)
    end
  end

  @doc """
  List available commands for identifier type.
  """
  @spec list_commands(term()) :: list()
  def list_commands(identifier_type) do
    commands = get_commands_for_type(identifier_type)
    {:ok, commands}
  end

  ## Private Functions

  defp get_command_handler("czech_ico_network"), do: :czech_ico_network
  defp get_command_handler("email_osint"), do: :email_osint
  defp get_command_handler("google_hacking"), do: :google_hacking
  defp get_command_handler(_), do: nil

  defp execute_handler(:czech_ico_network, params) do
    # Delegate to specialized command module for full E2E orchestration
    OSINTCzechICO.execute(params)
  end

  defp execute_handler(:email_osint, params) do
    with {:ok, session} <- create_session_for_command(params, :email),
         {:ok, job} <- SessionManager.start_job(session.session_id) do
      {:ok, %{job_id: job.job_id, session_id: session.session_id, status: "pending"}}
    end
  end

  defp execute_handler(:google_hacking, params) do
    with {:ok, session} <- create_session_for_command(params, :domain),
         {:ok, job} <- SessionManager.start_job(session.session_id) do
      {:ok, %{job_id: job.job_id, session_id: session.session_id, status: "pending"}}
    end
  end

  defp create_session_for_command(params, identifier_type) do
    session_params = %{
      identifier: Map.get(params, :identifier) || params["identifier"],
      identifier_type: identifier_type,
      priority: Map.get(params, :priority) || params["priority"] || :normal,
      metadata: %{
        command: Map.get(params, :command) || params["command"],
        api_version: "v1"
      }
    }

    SessionManager.create_session(session_params)
  end

  defp get_commands_for_type(:ico) do
    [
      %{
        name: "czech_ico_network",
        description: "Czech business network investigation via IČO",
        parameters: [:ico, :depth]
      }
    ]
  end

  defp get_commands_for_type(:email) do
    [
      %{
        name: "email_osint",
        description: "Comprehensive email OSINT investigation",
        parameters: [:email]
      }
    ]
  end

  defp get_commands_for_type(:domain) do
    [
      %{
        name: "google_hacking",
        description: "Google dorking and domain investigation",
        parameters: [:domain, :dorks]
      }
    ]
  end

  defp get_commands_for_type(_), do: []
end
