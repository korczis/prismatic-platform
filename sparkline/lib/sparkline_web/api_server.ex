defmodule SparklineWeb.ApiServer do
  @moduledoc """
  Dynamic OpenAPI server generation for proper domain handling.

  This module generates the correct server URL based on the request context,
  ensuring that api.viral.expert shows correctly in Swagger UI on staging.
  """

  alias OpenApiSpex.Server

  @doc """
  Generates appropriate OpenAPI servers based on the current environment and request.

  Returns a list of servers with the correct URLs for:
  - Custom domain (api.viral.expert) on staging
  - Standard fly.dev domains
  - Development localhost
  """
  def generate_servers(conn \\ nil) do
    cond do
      # Check if we're on the custom domain
      conn && is_custom_domain?(conn) ->
        [custom_domain_server(conn)]

      # Check if we're in staging environment
      is_staging_environment?() ->
        staging_servers()

      # Check if we're in development
      Application.get_env(:sparkline, :environment) == :dev ->
        dev_servers()

      # Default to production
      true ->
        production_servers()
    end
  end

  defp is_custom_domain?(conn) do
    host = get_host(conn)
    host == "api.viral.expert"
  end

  defp get_host(conn) do
    case Plug.Conn.get_req_header(conn, "host") do
      [host | _] ->
        # Remove port if present
        host |> String.split(":") |> List.first()

      _ ->
        nil
    end
  end

  defp custom_domain_server(_conn) do
    %Server{
      url: "https://api.viral.expert",
      description: "Custom API domain (staging)",
      variables: %{}
    }
  end

  defp staging_servers do
    [
      %Server{
        url: "https://api.viral.expert",
        description: "Custom API domain (staging)",
        variables: %{}
      },
      %Server{
        url: "https://sparkline-staging.fly.dev",
        description: "Staging environment",
        variables: %{}
      }
    ]
  end

  defp dev_servers do
    [
      %Server{
        url: "http://localhost:4000",
        description: "Local development",
        variables: %{}
      }
    ]
  end

  defp production_servers do
    [
      %Server{
        url: "https://sparkline.fly.dev",
        description: "Production API",
        variables: %{}
      }
    ]
  end

  defp is_staging_environment? do
    System.get_env("ENVIRONMENT") == "staging" ||
      System.get_env("FLY_APP_NAME") == "sparkline-staging" ||
      System.get_env("PHX_HOST") == "sparkline-staging.fly.dev"
  end
end
