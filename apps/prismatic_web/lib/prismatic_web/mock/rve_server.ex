defmodule PrismaticWeb.Mock.RVEServer do
  @moduledoc """
  Mock RVE server for testing and development.

  Provides deterministic responses based on replay seeds for consistent testing.
  Supports error injection and various response scenarios.
  """

  use GenServer

  require Logger

  @default_port 4001

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    port = Keyword.get(opts, :port, @default_port)
    GenServer.start_link(__MODULE__, %{port: port}, name: __MODULE__)
  end

  @spec stop() :: term()
  def stop do
    GenServer.stop(__MODULE__)
  end

  @spec get_port() :: {:ok, term()} | {:error, term()}
  def get_port do
    GenServer.call(__MODULE__, :get_port, 30_000)
  end

  # GenServer callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(%{port: port}) do
    case start_cowboy_server(port) do
      {:ok, pid} ->
        Logger.info("Mock RVE server started on port #{port}")
        {:ok, %{port: port, cowboy_pid: pid}}

      {:error, reason} ->
        Logger.error("Failed to start mock RVE server: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_port, _from, %{port: port} = state) do
    {:reply, port, state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(_reason, %{cowboy_pid: pid}) do
    :cowboy.stop_listener(pid)
    :ok
  end

  # HTTP handlers

  defp start_cowboy_server(port) do
    dispatch =
      :cowboy_router.compile([
        {:_,
         [
           {"/v1/reports/generate", __MODULE__.ReportHandler, []},
           {"/v1/test-inject", __MODULE__.TestInjectHandler, []},
           {"/health", __MODULE__.HealthHandler, []},
           {:_, __MODULE__.NotFoundHandler, []}
         ]}
      ])

    :cowboy.start_clear(
      :mock_rve_server,
      [{:port, port}],
      %{env: %{dispatch: dispatch}}
    )
  end
end

defmodule PrismaticWeb.Mock.RVEServer.ReportHandler do
  @moduledoc """
  Handles /v1/reports/generate endpoint with deterministic responses.
  """

  @behaviour :cowboy_handler

  @impl true
  def init(req, state) do
    method = :cowboy_req.method(req)
    handle_request(method, req, state)
  end

  defp handle_request("POST", req, state) do
    # Extract replay seed from headers
    replay_seed = :cowboy_req.header("x-replay-seed", req, "default")

    # Parse request body
    {:ok, body, req2} = :cowboy_req.read_body(req)

    case Jason.decode(body) do
      {:ok, payload} ->
        response = generate_deterministic_response(payload, replay_seed)

        req3 =
          :cowboy_req.reply(
            200,
            %{"content-type" => "application/json"},
            Jason.encode!(response),
            req2
          )

        {:ok, req3, state}

      {:error, _} ->
        error_response = %{
          error: "invalid_json",
          message: "Request body must be valid JSON"
        }

        req3 =
          :cowboy_req.reply(
            400,
            %{"content-type" => "application/json"},
            Jason.encode!(error_response),
            req2
          )

        {:ok, req3, state}
    end
  end

  defp handle_request(_, req, state) do
    req2 =
      :cowboy_req.reply(
        405,
        %{"content-type" => "application/json"},
        Jason.encode!(%{error: "method_not_allowed"}),
        req
      )

    {:ok, req2, state}
  end

  defp generate_deterministic_response(payload, replay_seed) do
    # Generate deterministic UUID based on seed and payload
    seed_hash = :crypto.hash(:md5, "#{replay_seed}#{Jason.encode!(payload)}")
    report_id = Base.encode16(seed_hash, case: :lower)

    # Generate deterministic content based on payload
    subject = Map.get(payload, "subject", "Unknown Subject")
    scope = Map.get(payload, "scope", "standard")
    depth = Map.get(payload, "depth", "basic")

    summary = generate_summary(subject, scope, depth, replay_seed)

    response = %{
      report_id: report_id,
      subject: subject,
      scope: scope,
      depth: depth,
      summary: summary,
      status: "completed",
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      hash: generate_content_hash(summary),
      metadata: %{
        replay_seed: replay_seed,
        deterministic: true,
        mock_version: "1.0"
      }
    }

    # Truncate summary for audit preview (max 500 chars)
    truncated_summary = String.slice(summary, 0, 500)

    if String.length(summary) > 500 do
      Map.put(response, :summary_preview, truncated_summary <> "...")
    else
      response
    end
  end

  defp generate_summary(subject, scope, depth, seed) do
    # Generate deterministic content based on inputs
    base_content =
      case scope do
        "public_records" ->
          "Public records search for #{subject} revealed standard information available through official channels."

        "corporate" ->
          "Corporate analysis of #{subject} shows business registration and public filings."

        "social_media" ->
          "Social media presence analysis for #{subject} based on publicly available information."

        _ ->
          "Standard information gathering for #{subject} completed successfully."
      end

    # Add depth-specific content
    depth_content =
      case depth do
        "basic" -> " Basic verification completed."
        "standard" -> " Standard analysis with cross-referencing completed."
        "comprehensive" -> " Comprehensive analysis with multiple source verification completed."
        _ -> " Analysis completed."
      end

    # Add deterministic variation based on seed
    seed_variation =
      case rem(:erlang.phash2(seed), 3) do
        0 -> " All sources verified and consistent."
        1 -> " Minor discrepancies noted and flagged for review."
        2 -> " Additional verification recommended for complete accuracy."
      end

    base_content <> depth_content <> seed_variation
  end

  defp generate_content_hash(content) do
    :sha256 |> :crypto.hash(content) |> Base.encode16(case: :lower)
  end
end

defmodule PrismaticWeb.Mock.RVEServer.TestInjectHandler do
  @moduledoc """
  Handles test error injection for testing failure scenarios.
  """

  @behaviour :cowboy_handler

  @impl true
  def init(req, state) do
    query_params = :cowboy_req.parse_qs(req)

    code = query_params |> get_param("code", "200") |> String.to_integer()
    delay = query_params |> get_param("delay", "0") |> String.to_integer()

    # Simulate delay if requested
    if delay > 0 do
      # ARCHER SUPREME FIX: Use receive/after instead of blocking :timer.sleep
      receive do
      after
        delay -> :delay_complete
      end
    end

    response =
      case code do
        200 -> %{status: "ok", injected: false}
        _ -> %{error: "injected_error", code: code, message: "Test error injection"}
      end

    req2 =
      :cowboy_req.reply(
        code,
        %{"content-type" => "application/json"},
        Jason.encode!(response),
        req
      )

    {:ok, req2, state}
  end

  defp get_param(params, key, default) do
    case List.keyfind(params, key, 0) do
      {^key, value} -> value
      nil -> default
    end
  end
end

defmodule PrismaticWeb.Mock.RVEServer.HealthHandler do
  @moduledoc """
  Health check endpoint for monitoring.
  """

  @behaviour :cowboy_handler

  @impl true
  def init(req, state) do
    response = %{
      status: "healthy",
      service: "mock-rve-server",
      version: "1.0.0",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    req2 =
      :cowboy_req.reply(
        200,
        %{"content-type" => "application/json"},
        Jason.encode!(response),
        req
      )

    {:ok, req2, state}
  end
end

defmodule PrismaticWeb.Mock.RVEServer.NotFoundHandler do
  @moduledoc """
  Handles 404 responses for unknown endpoints.
  """

  @behaviour :cowboy_handler

  @impl true
  def init(req, state) do
    path = :cowboy_req.path(req)

    response = %{
      error: "not_found",
      message: "Endpoint not found",
      path: path,
      available_endpoints: [
        "/v1/reports/generate",
        "/v1/test-inject",
        "/health"
      ]
    }

    req2 =
      :cowboy_req.reply(
        404,
        %{"content-type" => "application/json"},
        Jason.encode!(response),
        req
      )

    {:ok, req2, state}
  end
end
