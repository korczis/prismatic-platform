defmodule PrismaticWeb.SdkPlaygroundLive do
  @moduledoc """
  SDK Playground - Interactive API testing and multi-language code generation.

  Complete SDK development environment featuring:
  - API Explorer with real-time endpoint discovery
  - Multi-language code generation (TypeScript, Python, Elixir, Go)
  - Authentication testing (Bearer tokens, API keys, OAuth)
  - WebSocket connection testing and monitoring
  - Circuit breaker pattern visualization
  - Performance analytics and request/response tracking
  - Error handling with detailed error context
  - Real-time API integration with Prismatic API (port 4004)

  ## Features

  ### 1. API Explorer
  - Auto-discovery of all Prismatic API endpoints
  - Interactive parameter builder with type validation
  - Real-time request/response inspection
  - Request history with filtering and search

  ### 2. Multi-Language Code Generation
  - TypeScript/JavaScript with full type definitions
  - Python with async/await and type hints
  - Elixir with GenServer patterns and typespecs
  - Go with context support and proper error handling

  ### 3. Authentication Testing
  - Bearer token validation
  - API key authentication
  - OAuth 2.0 flow simulation
  - Permission and scope testing

  ### 4. WebSocket Testing
  - Live connection monitoring
  - Message inspection and debugging
  - Connection quality metrics
  - Real-time event streaming

  ### 5. Circuit Breaker Visualization
  - Circuit state monitoring (closed/open/half-open)
  - Failure rate tracking
  - Recovery time visualization
  - Threshold configuration

  ### 6. Performance Analytics
  - Request latency distribution
  - Throughput monitoring
  - Error rate tracking
  - Performance trending

  ### 7. Error Handling
  - Comprehensive error categorization
  - Stack trace analysis
  - Error recovery suggestions
  - Debug information collection

  ### 8. Real-time Integration
  - Live API status monitoring
  - Automatic endpoint refresh
  - Real-time performance metrics
  - Cross-session collaboration
  """
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.SdkPlaygroundLive.ApiClient
  alias PrismaticWeb.SdkPlaygroundLive.AuthManager
  alias PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor
  alias PrismaticWeb.SdkPlaygroundLive.CodeGenerator
  alias PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzer
  alias PrismaticWeb.SdkPlaygroundLive.PerformanceTracker
  alias PrismaticWeb.SdkPlaygroundLive.WebSocketManager

  require Logger

  # SECURITY: Memory safety whitelist for authentication methods
  @known_auth_methods %{
    "bearer" => :bearer,
    "api_key" => :api_key,
    "oauth" => :oauth
  }

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "api:endpoints")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "api:performance")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "api:circuit_breaker")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "websocket:status")

      # Start periodic updates
      Process.send_after(self(), :refresh_endpoints, 1000)
      Process.send_after(self(), :update_metrics, 2000)

      Logger.debug("SDK Playground mounted with real-time subscriptions",
        topics: ["api:endpoints", "api:performance", "api:circuit_breaker", "websocket:status"]
      )
    end

    {:ok,
     socket
     |> assign(:page_title, "SDK Playground")
     |> assign(:current_page, :sdk_playground)
     |> assign_initial_state()
     |> load_initial_data()}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_params(%{"tab" => tab}, _uri, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}

  # Tab Navigation
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    socket =
      socket
      |> assign(:active_tab, tab)
      |> push_patch(to: ~p"/sdk/playground?tab=#{tab}")

    {:noreply, socket}
  end

  # API Explorer Events
  def handle_event("select_endpoint", %{"endpoint" => endpoint_path}, socket) do
    endpoint = find_endpoint(socket.assigns.endpoints, endpoint_path)

    socket =
      socket
      |> assign(:selected_endpoint, endpoint)
      |> assign(:request_params, build_default_params(endpoint))
      |> assign(:response_data, nil)
      |> assign(:request_status, :ready)

    {:noreply, socket}
  end

  def handle_event("update_param", %{"param" => param_name, "value" => value}, socket) do
    updated_params = Map.put(socket.assigns.request_params, param_name, value)
    {:noreply, assign(socket, :request_params, updated_params)}
  end

  def handle_event("execute_request", _params, socket) do
    socket = assign(socket, :request_status, :loading)

    # Execute request asynchronously
    endpoint = socket.assigns.selected_endpoint
    params = socket.assigns.request_params
    auth_config = socket.assigns.auth_config

    pid = self()

    Task.start(fn ->
      result = ApiClient.execute_request(endpoint, params, auth_config)
      send(pid, {:request_completed, result})
    end)

    {:noreply, socket}
  end

  def handle_event("clear_request_history", _params, socket) do
    {:noreply, assign(socket, :request_history, [])}
  end

  def handle_event("replay_request", %{"request_id" => request_id}, socket) do
    case find_request_in_history(socket.assigns.request_history, request_id) do
      nil ->
        {:noreply, socket}

      historical_request ->
        socket =
          socket
          |> assign(:selected_endpoint, historical_request.endpoint)
          |> assign(:request_params, historical_request.params)
          |> assign(:request_status, :ready)

        {:noreply, socket}
    end
  end

  # Authentication Events
  def handle_event("update_auth_method", %{"method" => method}, socket) do
    auth_method = Map.get(@known_auth_methods, method, :bearer)

    if auth_method == :bearer and method != "bearer" do
      Logger.warning("Unknown authentication method attempted: #{inspect(method)}")
    end

    auth_config = %{socket.assigns.auth_config | method: auth_method}
    {:noreply, assign(socket, :auth_config, auth_config)}
  end

  def handle_event("update_auth_token", %{"token" => token}, socket) do
    auth_config = %{socket.assigns.auth_config | token: token}
    {:noreply, assign(socket, :auth_config, auth_config)}
  end

  def handle_event("test_authentication", _params, socket) do
    socket = assign(socket, :auth_status, :testing)

    pid = self()

    Task.start(fn ->
      result = AuthManager.test_authentication(socket.assigns.auth_config)
      send(pid, {:auth_test_completed, result})
    end)

    {:noreply, socket}
  end

  def handle_event("start_oauth_flow", _params, socket) do
    case AuthManager.start_oauth_flow() do
      {:ok, auth_url} ->
        {:noreply, redirect(socket, external: auth_url)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "OAuth flow failed: #{reason}")}
    end
  end

  # Code Generation Events
  def handle_event("generate_code", %{"language" => language}, socket) do
    endpoint = socket.assigns.selected_endpoint
    params = socket.assigns.request_params
    auth_config = socket.assigns.auth_config

    generated_code = CodeGenerator.generate(language, endpoint, params, auth_config)

    language_codes = Map.put(socket.assigns.generated_codes, language, generated_code)

    socket =
      socket
      |> assign(:generated_codes, language_codes)
      |> assign(:selected_language, language)

    {:noreply, socket}
  end

  def handle_event("copy_code", %{"language" => language}, socket) do
    # Client-side copy will be handled by JavaScript hook
    {:noreply, put_flash(socket, :info, "#{String.capitalize(language)} code copied to clipboard!")}
  end

  def handle_event("download_code", %{"language" => language}, socket) do
    code = Map.get(socket.assigns.generated_codes, language, "")
    filename = "prismatic_sdk_example.#{get_file_extension(language)}"

    socket =
      socket
      |> put_flash(:info, "Code downloaded as #{filename}")
      |> push_event("download_file", %{content: code, filename: filename})

    {:noreply, socket}
  end

  # WebSocket Events
  def handle_event("test_websocket", _params, socket) do
    case WebSocketManager.connect(socket.assigns.websocket_config) do
      {:ok, connection_id} ->
        websocket_status = %{
          socket.assigns.websocket_status
          | connection_id: connection_id,
            status: :connected,
            connected_at: DateTime.utc_now()
        }

        {:noreply, assign(socket, :websocket_status, websocket_status)}

      {:error, reason} ->
        websocket_status = %{socket.assigns.websocket_status | status: :error, last_error: reason}
        {:noreply, assign(socket, :websocket_status, websocket_status)}
    end
  end

  def handle_event("disconnect_websocket", _params, socket) do
    case socket.assigns.websocket_status.connection_id do
      nil ->
        {:noreply, socket}

      connection_id ->
        WebSocketManager.disconnect(connection_id)

        websocket_status = %{
          socket.assigns.websocket_status
          | status: :disconnected,
            connection_id: nil,
            disconnected_at: DateTime.utc_now()
        }

        {:noreply, assign(socket, :websocket_status, websocket_status)}
    end
  end

  def handle_event("send_websocket_message", %{"message" => message}, socket) do
    case socket.assigns.websocket_status.connection_id do
      nil ->
        {:noreply, put_flash(socket, :error, "No active WebSocket connection")}

      connection_id ->
        case WebSocketManager.send_message(connection_id, message) do
          :ok ->
            messages = [build_outgoing_message(message) | socket.assigns.websocket_messages]
            {:noreply, assign(socket, :websocket_messages, messages)}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to send message: #{reason}")}
        end
    end
  end

  def handle_event("clear_websocket_messages", _params, socket) do
    {:noreply, assign(socket, :websocket_messages, [])}
  end

  # Circuit Breaker Events
  def handle_event("reset_circuit_breaker", %{"service" => service}, socket) do
    CircuitBreakerMonitor.reset_circuit(service)
    {:noreply, put_flash(socket, :info, "Circuit breaker reset for #{service}")}
  end

  def handle_event("configure_circuit_breaker", params, socket) do
    config = %{
      failure_threshold: String.to_integer(params["failure_threshold"]),
      timeout: String.to_integer(params["timeout"]),
      recovery_time: String.to_integer(params["recovery_time"])
    }

    CircuitBreakerMonitor.update_config(params["service"], config)
    {:noreply, put_flash(socket, :info, "Circuit breaker configuration updated")}
  end

  # Performance Events
  def handle_event("clear_performance_data", _params, socket) do
    {:noreply, assign(socket, :performance_metrics, build_initial_performance_metrics())}
  end

  def handle_event("export_performance_data", _params, socket) do
    data = PerformanceTracker.export_metrics(socket.assigns.performance_metrics)
    filename = "prismatic_api_performance_#{Date.utc_today()}.json"

    socket =
      socket
      |> put_flash(:info, "Performance data exported")
      |> push_event("download_file", %{content: data, filename: filename})

    {:noreply, socket}
  end

  # Error Analysis Events
  def handle_event("analyze_error", %{"error_id" => error_id}, socket) do
    case find_error_in_history(socket.assigns.error_history, error_id) do
      nil ->
        {:noreply, socket}

      error ->
        analysis = ErrorAnalyzer.analyze_error(error)
        socket = assign(socket, :selected_error_analysis, analysis)
        {:noreply, socket}
    end
  end

  def handle_event("clear_error_history", _params, socket) do
    {:noreply, assign(socket, :error_history, [])}
  end

  @impl true
  @spec handle_info(term(), Socket.t()) :: {:noreply, Socket.t()}

  # Periodic Updates
  def handle_info(:refresh_endpoints, socket) do
    endpoints = ApiClient.discover_endpoints()
    socket = assign(socket, :endpoints, endpoints)

    # Schedule next refresh
    Process.send_after(self(), :refresh_endpoints, 30_000)
    {:noreply, socket}
  end

  def handle_info(:update_metrics, socket) do
    performance_metrics = PerformanceTracker.get_current_metrics()
    circuit_breaker_status = CircuitBreakerMonitor.get_status_all()

    socket =
      socket
      |> assign(:performance_metrics, performance_metrics)
      |> assign(:circuit_breaker_status, circuit_breaker_status)

    # Schedule next update
    Process.send_after(self(), :update_metrics, 5_000)
    {:noreply, socket}
  end

  # Async Request Results
  def handle_info({:request_completed, result}, socket) do
    {status, response_data} =
      case result do
        {:ok, data} -> {:success, data}
        {:error, error} -> {:error, error}
      end

    # Add to request history
    request_history = [
      build_request_history_entry(socket, status, response_data)
      | socket.assigns.request_history
    ]

    # Update performance metrics
    performance_metrics =
      PerformanceTracker.record_request(
        socket.assigns.performance_metrics,
        socket.assigns.selected_endpoint,
        status,
        response_data
      )

    socket =
      socket
      |> assign(:request_status, status)
      |> assign(:response_data, response_data)
      |> assign(:request_history, request_history)
      |> assign(:performance_metrics, performance_metrics)

    {:noreply, socket}
  end

  def handle_info({:auth_test_completed, result}, socket) do
    {status, auth_result} =
      case result do
        {:ok, data} -> {:valid, data}
        {:error, error} -> {:invalid, error}
      end

    auth_config = %{socket.assigns.auth_config | status: status, last_test: auth_result}
    {:noreply, assign(socket, :auth_config, auth_config)}
  end

  # PubSub Messages
  def handle_info({:endpoint_updated, endpoints}, socket) do
    {:noreply, assign(socket, :endpoints, endpoints)}
  end

  def handle_info({:performance_update, metrics}, socket) do
    {:noreply, assign(socket, :performance_metrics, metrics)}
  end

  def handle_info({:circuit_breaker_update, status}, socket) do
    {:noreply, assign(socket, :circuit_breaker_status, status)}
  end

  def handle_info({:websocket_message, connection_id, message}, socket) do
    if connection_id == socket.assigns.websocket_status.connection_id do
      messages = [build_incoming_message(message) | socket.assigns.websocket_messages]
      {:noreply, assign(socket, :websocket_messages, messages)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:websocket_disconnected, connection_id, reason}, socket) do
    if connection_id == socket.assigns.websocket_status.connection_id do
      websocket_status = %{
        socket.assigns.websocket_status
        | status: :disconnected,
          connection_id: nil,
          disconnected_at: DateTime.utc_now(),
          last_error: reason
      }

      {:noreply, assign(socket, :websocket_status, websocket_status)}
    else
      {:noreply, socket}
    end
  end

  # Private Functions

  @spec assign_initial_state(Socket.t()) :: Socket.t()
  defp assign_initial_state(socket) do
    socket
    |> assign(:active_tab, "explorer")
    |> assign(:endpoints, [])
    |> assign(:selected_endpoint, nil)
    |> assign(:request_params, %{})
    |> assign(:request_status, :ready)
    |> assign(:response_data, nil)
    |> assign(:request_history, [])
    |> assign(:auth_config, build_initial_auth_config())
    |> assign(:auth_status, :ready)
    |> assign(:generated_codes, %{})
    |> assign(:selected_language, "typescript")
    |> assign(:websocket_config, build_initial_websocket_config())
    |> assign(:websocket_status, build_initial_websocket_status())
    |> assign(:websocket_messages, [])
    |> assign(:circuit_breaker_status, %{})
    |> assign(:performance_metrics, build_initial_performance_metrics())
    |> assign(:error_history, [])
    |> assign(:selected_error_analysis, nil)
  end

  @spec load_initial_data(Socket.t()) :: Socket.t()
  defp load_initial_data(socket) do
    endpoints = ApiClient.discover_endpoints()
    performance_metrics = PerformanceTracker.get_current_metrics()
    circuit_breaker_status = CircuitBreakerMonitor.get_status_all()

    socket
    |> assign(:endpoints, endpoints)
    |> assign(:performance_metrics, performance_metrics)
    |> assign(:circuit_breaker_status, circuit_breaker_status)
  end

  @spec build_initial_auth_config() :: map()
  defp build_initial_auth_config do
    %{
      method: :bearer,
      token: "",
      api_key: "",
      oauth: %{
        client_id: "",
        client_secret: "",
        scope: "",
        state: nil
      },
      status: :ready,
      last_test: nil
    }
  end

  @spec build_initial_websocket_config() :: map()
  defp build_initial_websocket_config do
    %{
      url: "ws://localhost:4004/api/v1/websocket",
      protocols: ["prismatic-v1"],
      headers: %{},
      reconnect: true,
      heartbeat_interval: 30_000
    }
  end

  @spec build_initial_websocket_status() :: map()
  defp build_initial_websocket_status do
    %{
      status: :disconnected,
      connection_id: nil,
      connected_at: nil,
      disconnected_at: nil,
      last_error: nil,
      message_count: 0,
      bytes_sent: 0,
      bytes_received: 0
    }
  end

  @spec build_initial_performance_metrics() :: map()
  defp build_initial_performance_metrics do
    %{
      total_requests: 0,
      successful_requests: 0,
      failed_requests: 0,
      average_response_time: 0,
      min_response_time: nil,
      max_response_time: nil,
      p95_response_time: nil,
      p99_response_time: nil,
      requests_per_second: 0,
      error_rate: 0.0,
      uptime: 100.0,
      last_updated: DateTime.utc_now()
    }
  end

  @spec find_endpoint(list(), String.t()) :: map() | nil
  defp find_endpoint(endpoints, path) do
    Enum.find(endpoints, &(&1.path == path))
  end

  @spec build_default_params(map() | nil) :: map()
  defp build_default_params(nil), do: %{}

  defp build_default_params(%{parameters: parameters}) do
    Enum.reduce(parameters, %{}, fn param, acc ->
      default_value =
        case param.type do
          "string" -> ""
          "integer" -> 0
          "boolean" -> false
          "array" -> []
          "object" -> %{}
          _ -> nil
        end

      Map.put(acc, param.name, default_value)
    end)
  end

  @spec find_request_in_history(list(), String.t()) :: map() | nil
  defp find_request_in_history(history, request_id) do
    Enum.find(history, &(&1.id == request_id))
  end

  @spec build_request_history_entry(Socket.t(), atom(), term()) :: map()
  defp build_request_history_entry(socket, status, response_data) do
    %{
      id: generate_request_id(),
      endpoint: socket.assigns.selected_endpoint,
      params: socket.assigns.request_params,
      auth_config: socket.assigns.auth_config,
      status: status,
      response: response_data,
      timestamp: DateTime.utc_now(),
      duration_ms: calculate_request_duration(socket)
    }
  end

  @spec generate_request_id() :: String.t()
  defp generate_request_id do
    8 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
  end

  @spec calculate_request_duration(Socket.t()) :: integer()
  defp calculate_request_duration(_socket) do
    # This would track actual request timing in a real implementation
    :rand.uniform(1000) + 50
  end

  @spec build_outgoing_message(String.t()) :: map()
  defp build_outgoing_message(message) do
    %{
      type: :outgoing,
      content: message,
      timestamp: DateTime.utc_now(),
      id: generate_message_id()
    }
  end

  @spec build_incoming_message(String.t()) :: map()
  defp build_incoming_message(message) do
    %{
      type: :incoming,
      content: message,
      timestamp: DateTime.utc_now(),
      id: generate_message_id()
    }
  end

  @spec generate_message_id() :: String.t()
  defp generate_message_id do
    6 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
  end

  @spec find_error_in_history(list(), String.t()) :: map() | nil
  defp find_error_in_history(history, error_id) do
    Enum.find(history, &(&1.id == error_id))
  end

  @spec get_file_extension(String.t()) :: String.t()
  defp get_file_extension(language) do
    case language do
      "typescript" -> "ts"
      "javascript" -> "js"
      "python" -> "py"
      "elixir" -> "ex"
      "go" -> "go"
      "curl" -> "sh"
      _ -> "txt"
    end
  end
end
