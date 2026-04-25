defmodule Mix.Tasks.Health.Check.ExternalChecker do
  @moduledoc """
  External dependency health checker for the doctor task.

  Validates external systems and APIs:
  - MCP server connectivity
  - OSINT API endpoints
  - External service health
  - Network connectivity
  """

  def check_all(opts) do
    [
      check_mcp_servers(opts),
      check_osint_apis(opts),
      check_network_connectivity(opts)
    ]
    |> List.flatten()
  end

  def check_mcp_servers(_opts) do
    try do
      mcp_checks = [
        check_prismatic_mcp(),
        check_mcp_token(),
        check_mcp_tools()
      ]

      mcp_checks
    rescue
      error ->
        [
          %{
            name: "MCP Servers",
            status: :critical,
            message: "MCP server check failed",
            details: inspect(error)
          }
        ]
    end
  end

  defp check_prismatic_mcp do
    try do
      # Check if MCP server is running on expected port
      mcp_port = 3000

      case :gen_tcp.connect('localhost', mcp_port, [], 2000) do
        {:ok, socket} ->
          :gen_tcp.close(socket)

          %{
            name: "Prismatic MCP Server",
            status: :ok,
            message: "MCP server responding on port #{mcp_port}"
          }

        {:error, :econnrefused} ->
          %{
            name: "Prismatic MCP Server",
            status: :warning,
            message: "MCP server not running"
          }

        {:error, reason} ->
          %{
            name: "Prismatic MCP Server",
            status: :error,
            message: "MCP server connection failed",
            details: inspect(reason)
          }
      end
    rescue
      error ->
        %{
          name: "Prismatic MCP Server",
          status: :error,
          message: "MCP server check failed",
          details: inspect(error)
        }
    end
  end

  defp check_mcp_token do
    case System.get_env("MCP_TOKEN") do
      nil ->
        %{
          name: "MCP Authentication",
          status: :warning,
          message: "MCP_TOKEN environment variable not set"
        }

      token when byte_size(token) < 10 ->
        %{
          name: "MCP Authentication",
          status: :warning,
          message: "MCP_TOKEN appears to be too short"
        }

      _token ->
        %{
          name: "MCP Authentication",
          status: :ok,
          message: "MCP authentication token configured"
        }
    end
  end

  defp check_mcp_tools do
    # Try to make a JSON-RPC call to list tools
    try do
      url = "http://localhost:3000/api/mcp"
      headers = [{"Content-Type", "application/json"}]

      body =
        Jason.encode!(%{
          jsonrpc: "2.0",
          id: 1,
          method: "tools/list",
          params: %{}
        })

      case HTTPoison.post(url, body, headers, timeout: 5000) do
        {:ok, %{status_code: 200, body: response_body}} ->
          case Jason.decode(response_body) do
            {:ok, %{"result" => %{"tools" => tools}}} when is_list(tools) ->
              %{
                name: "MCP Tools",
                status: :ok,
                message: "#{length(tools)} MCP tools available"
              }

            _ ->
              %{
                name: "MCP Tools",
                status: :warning,
                message: "MCP tools response format unexpected"
              }
          end

        {:ok, %{status_code: status_code}} ->
          %{
            name: "MCP Tools",
            status: :error,
            message: "MCP tools request failed with status #{status_code}"
          }

        {:error, %{reason: :econnrefused}} ->
          %{
            name: "MCP Tools",
            status: :warning,
            message: "MCP server not reachable for tools list"
          }

        {:error, reason} ->
          %{
            name: "MCP Tools",
            status: :error,
            message: "MCP tools request failed",
            details: inspect(reason)
          }
      end
    rescue
      error ->
        %{
          name: "MCP Tools",
          status: :error,
          message: "MCP tools check failed",
          details: inspect(error)
        }
    end
  end

  def check_osint_apis(_opts) do
    try do
      # Check a few critical OSINT APIs
      api_checks = [
        check_api_endpoint("VirusTotal", "https://www.virustotal.com/api/v3/ip_addresses/8.8.8.8", System.get_env("VIRUSTOTAL_API_KEY")),
        check_api_endpoint("Shodan", "https://api.shodan.io/shodan/host/8.8.8.8", System.get_env("SHODAN_API_KEY")),
        check_generic_endpoint("Czech ARES", "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat")
      ]

      api_checks
    rescue
      error ->
        [
          %{
            name: "OSINT APIs",
            status: :critical,
            message: "OSINT API check failed",
            details: inspect(error)
          }
        ]
    end
  end

  defp check_api_endpoint(name, url, api_key) do
    if api_key do
      check_authenticated_endpoint(name, url, api_key)
    else
      %{
        name: "#{name} API",
        status: :warning,
        message: "API key not configured"
      }
    end
  end

  defp check_authenticated_endpoint(name, url, api_key) do
    headers = [
      {"x-apikey", api_key},
      {"User-Agent", "Prismatic-Health-Check/1.0"}
    ]

    case HTTPoison.head(url, headers, timeout: 10_000, recv_timeout: 10_000) do
      {:ok, %{status_code: status_code}} when status_code in [200, 204] ->
        %{
          name: "#{name} API",
          status: :ok,
          message: "API responding normally"
        }

      {:ok, %{status_code: 401}} ->
        %{
          name: "#{name} API",
          status: :error,
          message: "API authentication failed"
        }

      {:ok, %{status_code: 429}} ->
        %{
          name: "#{name} API",
          status: :warning,
          message: "API rate limited"
        }

      {:ok, %{status_code: status_code}} ->
        %{
          name: "#{name} API",
          status: :warning,
          message: "API returned status #{status_code}"
        }

      {:error, %{reason: :timeout}} ->
        %{
          name: "#{name} API",
          status: :warning,
          message: "API request timeout"
        }

      {:error, %{reason: :nxdomain}} ->
        %{
          name: "#{name} API",
          status: :error,
          message: "DNS resolution failed"
        }

      {:error, reason} ->
        %{
          name: "#{name} API",
          status: :error,
          message: "API check failed",
          details: inspect(reason)
        }
    end
  end

  defp check_generic_endpoint(name, url) do
    case HTTPoison.head(url, [], timeout: 10_000) do
      {:ok, %{status_code: status_code}} when status_code in 200..299 ->
        %{
          name: name,
          status: :ok,
          message: "Endpoint responding normally"
        }

      {:ok, %{status_code: status_code}} when status_code in 400..499 ->
        %{
          name: name,
          status: :warning,
          message: "Endpoint returned client error #{status_code}"
        }

      {:ok, %{status_code: status_code}} ->
        %{
          name: name,
          status: :error,
          message: "Endpoint returned status #{status_code}"
        }

      {:error, %{reason: :timeout}} ->
        %{
          name: name,
          status: :warning,
          message: "Endpoint timeout"
        }

      {:error, reason} ->
        %{
          name: name,
          status: :error,
          message: "Endpoint check failed",
          details: inspect(reason)
        }
    end
  end

  def check_network_connectivity(_opts) do
    try do
      connectivity_checks = [
        check_dns_resolution(),
        check_internet_connectivity(),
        check_external_https()
      ]

      connectivity_checks
    rescue
      error ->
        [
          %{
            name: "Network Connectivity",
            status: :critical,
            message: "Network connectivity check failed",
            details: inspect(error)
          }
        ]
    end
  end

  defp check_dns_resolution do
    try do
      case :inet.gethostbyname('google.com') do
        {:ok, _hostent} ->
          %{
            name: "DNS Resolution",
            status: :ok,
            message: "DNS resolution working"
          }

        {:error, reason} ->
          %{
            name: "DNS Resolution",
            status: :error,
            message: "DNS resolution failed",
            details: inspect(reason)
          }
      end
    rescue
      error ->
        %{
          name: "DNS Resolution",
          status: :critical,
          message: "DNS check failed",
          details: inspect(error)
        }
    end
  end

  defp check_internet_connectivity do
    # Simple connectivity check to a reliable endpoint
    case HTTPoison.head("https://httpbin.org/status/200", [], timeout: 10_000) do
      {:ok, %{status_code: 200}} ->
        %{
          name: "Internet Connectivity",
          status: :ok,
          message: "Internet connectivity confirmed"
        }

      {:error, %{reason: :nxdomain}} ->
        %{
          name: "Internet Connectivity",
          status: :error,
          message: "No internet connectivity (DNS resolution failed)"
        }

      {:error, %{reason: :timeout}} ->
        %{
          name: "Internet Connectivity",
          status: :warning,
          message: "Internet connectivity slow (timeout)"
        }

      {:error, reason} ->
        %{
          name: "Internet Connectivity",
          status: :error,
          message: "Internet connectivity failed",
          details: inspect(reason)
        }
    end
  end

  defp check_external_https do
    # Check HTTPS/TLS functionality
    case HTTPoison.head("https://www.google.com", [], timeout: 10_000) do
      {:ok, %{status_code: status_code}} when status_code in 200..399 ->
        %{
          name: "HTTPS/TLS",
          status: :ok,
          message: "HTTPS connectivity working"
        }

      {:error, {:tls_alert, _}} ->
        %{
          name: "HTTPS/TLS",
          status: :error,
          message: "TLS/SSL certificate validation failed"
        }

      {:error, reason} ->
        %{
          name: "HTTPS/TLS",
          status: :warning,
          message: "HTTPS check failed",
          details: inspect(reason)
        }
    end
  end
end
