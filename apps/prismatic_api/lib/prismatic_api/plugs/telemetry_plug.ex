defmodule PrismaticApi.Plugs.TelemetryPlug do
  @moduledoc """
  Plug for emitting telemetry events around API dispatch operations.

  Emits the following telemetry events:

  - `[:prismatic_api, :dispatch, :start]` - Request started
    - Metadata: `app_name`, `action_name`, `method`, `path`

  - `[:prismatic_api, :dispatch, :stop]` - Request completed
    - Measurements: `duration` (microseconds)
    - Metadata: `app_name`, `action_name`, `module`, `function`, `status_code`

  - `[:prismatic_api, :dispatch, :error]` - Request failed
    - Measurements: `duration` (microseconds)
    - Metadata: `app_name`, `action_name`, `error`, `status_code`
  """

  @behaviour Plug

  require Logger

  @impl true
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @impl true
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, _opts) do
    start_time = System.monotonic_time(:microsecond)

    # Extract app and action from path params if available
    app_name = conn.path_params["app"]
    action_name = conn.path_params["action"]

    # Emit start event
    :telemetry.execute(
      [:prismatic_api, :dispatch, :start],
      %{system_time: System.system_time()},
      %{
        app_name: app_name,
        action_name: action_name,
        method: conn.method,
        path: conn.request_path,
        request_id: get_request_id(conn)
      }
    )

    # Register callback for when response is sent
    Plug.Conn.register_before_send(conn, fn conn ->
      emit_stop_event(conn, start_time, app_name, action_name)
      conn
    end)
  end

  @spec emit_stop_event(Plug.Conn.t(), integer(), String.t() | nil, String.t() | nil) :: :ok
  defp emit_stop_event(conn, start_time, app_name, action_name) do
    duration = System.monotonic_time(:microsecond) - start_time
    status_code = conn.status

    # Determine if this was an error response
    event_name =
      if status_code >= 400 do
        [:prismatic_api, :dispatch, :error]
      else
        [:prismatic_api, :dispatch, :stop]
      end

    # Build metadata from conn assigns if available
    metadata = build_metadata(conn, app_name, action_name, status_code)

    :telemetry.execute(
      event_name,
      %{duration: duration},
      metadata
    )

    # Log slow requests
    if duration > 1_000_000 do
      Logger.warning(
        "Slow API request: #{conn.method} #{conn.request_path} took #{div(duration, 1000)}ms",
        app_name: app_name,
        action_name: action_name,
        duration_ms: div(duration, 1000),
        status_code: status_code
      )
    end

    :ok
  end

  @spec build_metadata(
          Plug.Conn.t(),
          String.t() | nil,
          String.t() | nil,
          non_neg_integer()
        ) :: map()
  defp build_metadata(conn, app_name, action_name, status_code) do
    base_metadata = %{
      app_name: app_name,
      action_name: action_name,
      status_code: status_code,
      method: conn.method,
      path: conn.request_path,
      request_id: get_request_id(conn)
    }

    # Add endpoint metadata if available from dispatch
    endpoint_metadata =
      case Map.get(conn.assigns, :endpoint_def) do
        nil ->
          %{}

        endpoint_def ->
          %{
            module: endpoint_def.module,
            function: endpoint_def.function,
            arity: endpoint_def.arity
          }
      end

    # Add error info if present
    error_metadata =
      case Map.get(conn.assigns, :api_error) do
        nil -> %{}
        error -> %{error: format_error(error)}
      end

    # Add user info if authenticated
    user_metadata =
      case Map.get(conn.assigns, :current_user) do
        nil -> %{}
        user -> %{user_id: user.id}
      end

    Map.merge(base_metadata, endpoint_metadata)
    |> Map.merge(error_metadata)
    |> Map.merge(user_metadata)
  end

  @spec get_request_id(Plug.Conn.t()) :: String.t() | nil
  defp get_request_id(conn) do
    case Plug.Conn.get_resp_header(conn, "x-request-id") do
      [request_id | _] -> request_id
      [] -> nil
    end
  end

  @spec format_error(term()) :: String.t()
  defp format_error(error) when is_binary(error), do: error
  defp format_error(error) when is_atom(error), do: Atom.to_string(error)
  defp format_error(error), do: inspect(error)
end
