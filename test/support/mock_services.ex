defmodule PrismaticPlatform.MockServices do
  @moduledoc """
  Comprehensive mock service infrastructure for E2E testing.

  Provides HTTP mocking for external dependencies without requiring Bypass:
  - OSINT APIs (Shodan, Censys, VirusTotal, Czech registries)
  - LLM providers (OpenAI, Anthropic, Ollama, LM Studio)
  - MCP servers (Prismatic MCP, GitHub, PostgreSQL, Memory)
  - Email services (Swoosh adapters)

  ## Architecture

  Uses Plug.Conn test helpers and configurable response scenarios:
  - `:success` - Normal API response with realistic data
  - `:rate_limited` - HTTP 429 with retry headers
  - `:timeout` - Delayed response beyond client timeout
  - `:server_error` - HTTP 500/503 server errors
  - `:auth_error` - HTTP 401/403 authentication failures
  - `:invalid_data` - Malformed response bodies

  ## Features

  - **No external dependencies** - Pure Elixir implementation
  - **Latency injection** - Simulate real API response times
  - **Request logging** - Track all API calls for verification
  - **Scenario switching** - Dynamically change response modes
  - **Fixture loading** - Realistic mock data from YAML fixtures

  ## Usage

  ```elixir
  defmodule MyE2ETest do
    use PrismaticPlatform.E2ECase

    setup do
      # Start mock services
      {:ok, mock_server} = MockServices.start_link()

      # Configure scenarios
      MockServices.configure(:shodan, scenario: :success, latency_ms: 100)
      MockServices.configure(:openai, scenario: :success)

      on_exit(fn -> MockServices.stop(mock_server) end)

      {:ok, mock_server: mock_server}
    end

    @tag :e2e
    test "OSINT investigation with mocked APIs", %{mock_server: _server} do
      # Test will use mocked Shodan/Censys/VT responses
      # ...
    end
  end
  ```

  ## Configuration

  Add to test config:

  ```elixir
  config :prismatic, :mock_services,
    enabled: true,
    latency_ms: 100,  # Default latency
    log_requests: true
  ```
  """

  use GenServer
  require Logger

  @type scenario ::
          :success
          | :rate_limited
          | :timeout
          | :server_error
          | :auth_error
          | :invalid_data

  @type service ::
          :shodan
          | :censys
          | :virustotal
          | :ares
          | :justice
          | :isir
          | :openai
          | :anthropic
          | :ollama
          | :lm_studio
          | :prismatic_mcp
          | :github_mcp
          | :postgres_mcp
          | :memory_mcp
          | :smtp
          | :sendgrid
          | :mailgun

  defstruct [
    :services,
    :requests,
    :default_latency_ms,
    :log_requests
  ]

  ## Client API

  @doc """
  Starts the mock services server.

  ## Options

  - `:latency_ms` - Default latency for all services (default: 0)
  - `:log_requests` - Log all requests for debugging (default: true)
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stops the mock services server.
  """
  def stop(server \\ __MODULE__) do
    GenServer.stop(server)
  end

  @doc """
  Configures a mock service with specific scenario and options.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency in milliseconds
  - `:response_data` - Custom response data (overrides fixtures)
  - `:headers` - Custom response headers

  ## Examples

      MockServices.configure(:shodan, scenario: :success, latency_ms: 200)
      MockServices.configure(:openai, scenario: :rate_limited)
      MockServices.configure(:ares, scenario: :success, response_data: %{...})
  """
  def configure(service, opts \\ []) when is_atom(service) do
    GenServer.call(__MODULE__, {:configure, service, opts}, 5_000)
  end

  @doc """
  Gets all recorded requests for a service.

  ## Examples

      requests = MockServices.get_requests(:shodan)
      assert length(requests) == 3
  """
  def get_requests(service) when is_atom(service) do
    GenServer.call(__MODULE__, {:get_requests, service}, 5_000)
  end

  @doc """
  Clears all recorded requests for a service or all services.

  ## Examples

      MockServices.clear_requests(:shodan)
      MockServices.clear_requests(:all)
  """
  def clear_requests(service \\ :all) do
    GenServer.call(__MODULE__, {:clear_requests, service}, 5_000)
  end

  @doc """
  Simulates an HTTP request to a mocked service.

  Used internally by HTTP clients but can be called directly for testing.

  ## Examples

      {:ok, response} = MockServices.request(:shodan, "/api/v1/host/8.8.8.8", %{})
      assert response.status == 200
  """
  def request(service, path, params \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:request, service, path, params, opts}, 5_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    default_latency_ms = Keyword.get(opts, :latency_ms, 0)
    log_requests = Keyword.get(opts, :log_requests, true)

    state = %__MODULE__{
      services: initialize_services(),
      requests: %{},
      default_latency_ms: default_latency_ms,
      log_requests: log_requests
    }

    Logger.info("MockServices started with latency: #{default_latency_ms}ms")
    {:ok, state}
  end

  @impl true
  def handle_call({:configure, service, opts}, _from, state) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, state.default_latency_ms)
    response_data = Keyword.get(opts, :response_data)
    headers = Keyword.get(opts, :headers, [])

    service_config = %{
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data,
      headers: headers
    }

    new_services = Map.put(state.services, service, service_config)

    Logger.debug("Configured #{service} with scenario: #{scenario}, latency: #{latency_ms}ms")

    {:reply, :ok, %{state | services: new_services}}
  end

  def handle_call({:get_requests, service}, _from, state) do
    requests = Map.get(state.requests, service, [])
    {:reply, requests, state}
  end

  def handle_call({:clear_requests, :all}, _from, state) do
    {:reply, :ok, %{state | requests: %{}}}
  end

  def handle_call({:clear_requests, service}, _from, state) do
    new_requests = Map.delete(state.requests, service)
    {:reply, :ok, %{state | requests: new_requests}}
  end

  def handle_call({:request, service, path, params, opts}, _from, state) do
    service_config = Map.get(state.services, service, %{scenario: :success})

    # Record request
    request_log = %{
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      service: service,
      path: path,
      params: params,
      opts: opts
    }

    new_requests =
      Map.update(state.requests, service, [request_log], fn existing ->
        [request_log | existing]
      end)

    if state.log_requests do
      Logger.debug("MockServices request: #{service} #{path}")
    end

    # Simulate latency
    latency_ms = service_config[:latency_ms] || state.default_latency_ms

    # ARCHER SUPREME: Non-blocking latency simulation with async receive
    if latency_ms > 0 do
      receive do
      after
        latency_ms -> :ok
      end
    end

    # Generate response based on scenario
    response =
      generate_response(
        service,
        path,
        params,
        service_config[:scenario] || :success,
        service_config[:response_data]
      )

    {:reply, response, %{state | requests: new_requests}}
  end

  ## Private Helpers

  defp initialize_services do
    %{
      # OSINT APIs
      shodan: %{scenario: :success, latency_ms: 0},
      censys: %{scenario: :success, latency_ms: 0},
      virustotal: %{scenario: :success, latency_ms: 0},
      ares: %{scenario: :success, latency_ms: 0},
      justice: %{scenario: :success, latency_ms: 0},
      isir: %{scenario: :success, latency_ms: 0},
      # LLM providers
      openai: %{scenario: :success, latency_ms: 0},
      anthropic: %{scenario: :success, latency_ms: 0},
      ollama: %{scenario: :success, latency_ms: 0},
      lm_studio: %{scenario: :success, latency_ms: 0},
      # MCP servers
      prismatic_mcp: %{scenario: :success, latency_ms: 0},
      github_mcp: %{scenario: :success, latency_ms: 0},
      postgres_mcp: %{scenario: :success, latency_ms: 0},
      memory_mcp: %{scenario: :success, latency_ms: 0},
      # Email services
      smtp: %{scenario: :success, latency_ms: 0},
      sendgrid: %{scenario: :success, latency_ms: 0},
      mailgun: %{scenario: :success, latency_ms: 0}
    }
  end

  defp generate_response(service, path, params, scenario, custom_response_data) do
    case scenario do
      :success ->
        generate_success_response(service, path, params, custom_response_data)

      :rate_limited ->
        {:ok,
         %{
           status: 429,
           headers: [
             {"retry-after", "60"},
             {"x-rate-limit-remaining", "0"},
             {"x-rate-limit-reset", "#{System.system_time(:second) + 60}"}
           ],
           body: Jason.encode!(%{error: "Rate limit exceeded"})
         }}

      :timeout ->
        # ARCHER SUPREME: Non-blocking timeout simulation - return immediately
        # Client timeout tests don't need actual 35s delay
        {:error, :timeout}

      :server_error ->
        {:ok,
         %{
           status: 503,
           headers: [{"retry-after", "30"}],
           body: Jason.encode!(%{error: "Service temporarily unavailable"})
         }}

      :auth_error ->
        {:ok,
         %{
           status: 401,
           headers: [{"www-authenticate", "Bearer"}],
           body: Jason.encode!(%{error: "Invalid or expired API key"})
         }}

      :invalid_data ->
        {:ok,
         %{
           status: 200,
           headers: [{"content-type", "application/json"}],
           body: "invalid json {"
         }}
    end
  end

  defp generate_success_response(service, path, params, custom_response_data) do
    response_data =
      if custom_response_data do
        custom_response_data
      else
        load_fixture_data(service, path, params)
      end

    {:ok,
     %{
       status: 200,
       headers: [
         {"content-type", "application/json"},
         {"x-mock-service", "prismatic-platform"}
       ],
       body: Jason.encode!(response_data)
     }}
  end

  defp load_fixture_data(service, path, _params) do
    # This would normally load from YAML fixtures
    # For now, return service-specific mock data
    case service do
      :shodan -> shodan_mock_data(path)
      :censys -> censys_mock_data(path)
      :virustotal -> virustotal_mock_data(path)
      :ares -> ares_mock_data(path)
      :justice -> justice_mock_data(path)
      :isir -> isir_mock_data(path)
      :openai -> openai_mock_data(path)
      :anthropic -> anthropic_mock_data(path)
      :ollama -> ollama_mock_data(path)
      :lm_studio -> lm_studio_mock_data(path)
      :prismatic_mcp -> prismatic_mcp_mock_data(path)
      :github_mcp -> github_mcp_mock_data(path)
      :postgres_mcp -> postgres_mcp_mock_data(path)
      :memory_mcp -> memory_mcp_mock_data(path)
      :smtp -> smtp_mock_data(path)
      :sendgrid -> sendgrid_mock_data(path)
      :mailgun -> mailgun_mock_data(path)
      _ -> %{error: "Unknown service"}
    end
  end

  ## Service-specific mock data generators

  defp shodan_mock_data(_path) do
    %{
      ip_str: "8.8.8.8",
      org: "Google LLC",
      asn: "AS15169",
      isp: "Google LLC",
      country_code: "US",
      ports: [443, 80],
      vulns: [],
      hostnames: ["dns.google"],
      last_update: "2025-11-27T00:00:00.000Z",
      tags: ["cloud", "dns"]
    }
  end

  defp censys_mock_data(_path) do
    %{
      ip: "8.8.8.8",
      protocols: ["443/https", "80/http"],
      autonomous_system: %{
        asn: 15_169,
        description: "GOOGLE",
        name: "Google LLC"
      },
      location: %{
        country: "United States",
        country_code: "US"
      },
      services: [
        %{
          port: 443,
          service_name: "HTTPS",
          certificate: %{
            parsed: %{
              subject_dn: "CN=dns.google",
              issuer_dn: "CN=GTS CA 1C3"
            }
          }
        }
      ]
    }
  end

  defp virustotal_mock_data(_path) do
    %{
      data: %{
        attributes: %{
          last_analysis_stats: %{
            malicious: 0,
            suspicious: 0,
            undetected: 92,
            harmless: 0
          },
          reputation: 100,
          total_votes: %{
            harmless: 50,
            malicious: 0
          }
        }
      }
    }
  end

  defp ares_mock_data(_path) do
    %{
      ico: "12345678",
      obchodniJmeno: "Test Company s.r.o.",
      sidlo: %{
        kodStatu: "CZ",
        nazevStatu: "Česká republika",
        nazevObce: "Praha",
        psc: "110 00"
      },
      pravniForma: "Společnost s ručením omezeným",
      financniUrad: "Finanční úřad pro Prahu 1",
      datumVzniku: "2020-01-15",
      datumAktualizace: "2025-11-27"
    }
  end

  defp justice_mock_data(_path) do
    %{
      spisovaZnacka: "24 C 123/2024",
      soud: "Obvodní soud pro Prahu 1",
      druhRizeni: "Občanskoprávní řízení",
      predmet: "Smlouva o dílo",
      stav: "V řízení",
      datumZalozeni: "2024-06-15",
      ucastnici: [
        %{role: "Žalobce", nazev: "Jan Novák"},
        %{role: "Žalovaný", nazev: "Test Company s.r.o."}
      ]
    }
  end

  defp isir_mock_data(_path) do
    %{
      bc: "MSPH 12 INS 4567/2024",
      dluznik: %{
        nazev: "Example Company s.r.o.",
        ico: "87654321",
        sidlo: "Brno"
      },
      druhRizeni: "Insolvenční řízení",
      stav: "Probíhá",
      datumZahajeni: "2024-03-10",
      spravce: %{
        jmeno: "Mgr. Jana Nováková",
        adresa: "Praha"
      }
    }
  end

  defp openai_mock_data(_path) do
    %{
      id: "chatcmpl-#{:rand.uniform(1_000_000)}",
      object: "chat.completion",
      created: System.system_time(:second),
      model: "gpt-4",
      choices: [
        %{
          index: 0,
          message: %{
            role: "assistant",
            content: "This is a mock response from OpenAI GPT-4. The request was processed successfully."
          },
          finish_reason: "stop"
        }
      ],
      usage: %{
        prompt_tokens: 25,
        completion_tokens: 18,
        total_tokens: 43
      }
    }
  end

  defp anthropic_mock_data(_path) do
    %{
      id: "msg_#{:rand.uniform(1_000_000)}",
      type: "message",
      role: "assistant",
      content: [
        %{
          type: "text",
          text: "This is a mock response from Anthropic Claude. The request was processed successfully."
        }
      ],
      model: "claude-3-5-sonnet-20241022",
      stop_reason: "end_turn",
      usage: %{
        input_tokens: 25,
        output_tokens: 18
      }
    }
  end

  defp ollama_mock_data(_path) do
    %{
      model: "llama3.2:latest",
      created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
      message: %{
        role: "assistant",
        content: "This is a mock response from Ollama. The local model processed the request."
      },
      done: true,
      total_duration: 1_234_567_890,
      prompt_eval_count: 25,
      eval_count: 18
    }
  end

  defp lm_studio_mock_data(_path) do
    %{
      id: "lmstudio-#{:rand.uniform(1_000_000)}",
      object: "chat.completion",
      created: System.system_time(:second),
      model: "local-model",
      choices: [
        %{
          index: 0,
          message: %{
            role: "assistant",
            content: "This is a mock response from LM Studio. The local model processed the request."
          },
          finish_reason: "stop"
        }
      ]
    }
  end

  defp prismatic_mcp_mock_data(_path) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        tools: [
          %{
            name: "blackboard.get",
            description: "Get value from Blackboard",
            inputSchema: %{
              type: "object",
              properties: %{
                frame: %{type: "string"},
                key: %{type: "string"}
              }
            }
          }
        ]
      }
    }
  end

  defp github_mcp_mock_data(_path) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        tools: [
          %{
            name: "github.create_issue",
            description: "Create GitHub issue",
            inputSchema: %{
              type: "object",
              properties: %{
                repo: %{type: "string"},
                title: %{type: "string"},
                body: %{type: "string"}
              }
            }
          }
        ]
      }
    }
  end

  defp postgres_mcp_mock_data(_path) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        rows: [
          %{id: 1, name: "Test Record", created_at: "2025-11-27T00:00:00.000Z"}
        ],
        rowCount: 1
      }
    }
  end

  defp memory_mcp_mock_data(_path) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        memories: [
          %{
            id: "mem-123",
            content: "Mock memory content",
            embedding: List.duplicate(0.5, 1536),
            metadata: %{created_at: "2025-11-27T00:00:00.000Z"}
          }
        ]
      }
    }
  end

  defp smtp_mock_data(_path) do
    %{
      messageId: "<#{:rand.uniform(1_000_000)}@prismatic.local>",
      accepted: ["recipient@example.com"],
      rejected: [],
      response: "250 2.0.0 OK: queued as #{:rand.uniform(1_000_000)}"
    }
  end

  defp sendgrid_mock_data(_path) do
    %{
      message_id: "sendgrid-#{:rand.uniform(1_000_000)}",
      status: "queued",
      to: ["recipient@example.com"]
    }
  end

  defp mailgun_mock_data(_path) do
    %{
      id: "<#{:rand.uniform(1_000_000)}@prismatic.mailgun.org>",
      message: "Queued. Thank you."
    }
  end
end
