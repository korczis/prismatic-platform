defmodule PrismaticApi.Realtime.ApiChannel do
  @moduledoc """
  Phoenix Channel for real-time API interactions.

  Provides:
  - Real-time notifications when API endpoints are called
  - WebSocket-based API call execution
  - Subscription to specific endpoints or apps

  ## Topics

  - `api:*` - All API events (requires admin role)
  - `api:<app>` - Events for a specific app (e.g., `api:storage`)
  - `api:<app>:<action>` - Events for a specific action

  ## Incoming Events

  - `call` - Execute an API call
  - `subscribe_pattern` - Subscribe to a topic pattern
  - `unsubscribe_pattern` - Unsubscribe from a pattern

  ## Outgoing Events

  - `api_call` - An API endpoint was called
  - `api_result` - Result of a `call` request
  - `api_error` - Error from a `call` request
  - `endpoint_update` - Endpoint metadata changed
  """

  use Phoenix.Channel

  alias PrismaticApi.Discovery.Registry
  alias PrismaticApi.Realtime.{EventBroadcaster, SubscriptionManager}

  require Logger

  @impl true
  def join("api:" <> subtopic, _payload, socket) do
    case authorize_join(subtopic, socket) do
      :ok ->
        send(self(), :after_join)
        {:ok, assign(socket, :topic_pattern, subtopic)}

      {:error, reason} ->
        {:error, %{reason: reason}}
    end
  end

  @impl true
  def handle_info(:after_join, socket) do
    # Send current state to newly joined client
    push_initial_state(socket)
    {:noreply, socket}
  end

  def handle_info({:api_event, event}, socket) do
    # Forward API events to the client
    push(socket, "api_call", event)
    {:noreply, socket}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_in("call", %{"app" => app, "action" => action} = payload, socket) do
    start_time = System.monotonic_time(:microsecond)
    ref = Map.get(payload, "ref", generate_ref())
    params = Map.get(payload, "params", %{})

    # Check authorization
    case authorize_call(app, action, socket) do
      :ok ->
        # Execute the API call
        result = execute_call(app, action, params, socket)
        duration = System.monotonic_time(:microsecond) - start_time

        case result do
          {:ok, data} ->
            response = %{
              ref: ref,
              ok: true,
              data: data,
              duration_us: duration
            }

            # Broadcast to subscribers
            EventBroadcaster.broadcast_api_call(
              app,
              action,
              params,
              data,
              Map.get(socket.assigns, :user_id)
            )

            {:reply, {:ok, response}, socket}

          {:error, reason} ->
            response = %{
              ref: ref,
              ok: false,
              error: format_error(reason),
              duration_us: duration
            }

            {:reply, {:error, response}, socket}
        end

      {:error, reason} ->
        {:reply, {:error, %{ref: ref, ok: false, error: reason}}, socket}
    end
  end

  def handle_in("subscribe_pattern", %{"pattern" => pattern}, socket) do
    case validate_pattern(pattern) do
      :ok ->
        subscriptions = MapSet.put(Map.get(socket.assigns, :subscriptions, MapSet.new()), pattern)
        socket = assign(socket, :subscriptions, subscriptions)
        SubscriptionManager.subscribe(self(), pattern)
        {:reply, {:ok, %{subscribed: pattern}}, socket}

      {:error, reason} ->
        {:reply, {:error, %{error: reason}}, socket}
    end
  end

  def handle_in("unsubscribe_pattern", %{"pattern" => pattern}, socket) do
    subscriptions = MapSet.delete(Map.get(socket.assigns, :subscriptions, MapSet.new()), pattern)
    socket = assign(socket, :subscriptions, subscriptions)
    SubscriptionManager.unsubscribe(self(), pattern)
    {:reply, {:ok, %{unsubscribed: pattern}}, socket}
  end

  def handle_in("list_endpoints", _payload, socket) do
    endpoints =
      Registry.all_endpoints()
      |> filter_endpoints_for_user(socket)
      |> Enum.map(fn ep ->
        %{
          app: ep.app_name,
          action: ep.action_name,
          method: ep.http_method,
          arity: ep.arity,
          doc: truncate_doc(ep.doc)
        }
      end)

    {:reply, {:ok, %{endpoints: endpoints, count: length(endpoints)}}, socket}
  end

  def handle_in("ping", _payload, socket) do
    {:reply, {:ok, %{pong: DateTime.utc_now() |> DateTime.to_iso8601()}}, socket}
  end

  def handle_in(event, _payload, socket) do
    Logger.warning("Unknown event in ApiChannel: #{event}")
    {:reply, {:error, %{error: "unknown_event", event: event}}, socket}
  end

  @impl true
  def terminate(reason, socket) do
    Logger.debug(
      "ApiChannel terminated: #{inspect(reason)}, user=#{Map.get(socket.assigns, :user_id)}"
    )

    # Clean up subscriptions
    Map.get(socket.assigns, :subscriptions, MapSet.new())
    |> Enum.each(fn pattern ->
      SubscriptionManager.unsubscribe(self(), pattern)
    end)

    :ok
  end

  # Private functions

  defp authorize_join("*", socket) do
    # Wildcard subscription requires admin role
    user_context = Map.get(socket.assigns, :user_context, %{})
    roles = Map.get(user_context, :roles, [])

    if :admin in roles do
      :ok
    else
      {:error, "admin_required"}
    end
  end

  defp authorize_join(_subtopic, _socket) do
    # Allow joining specific app/action topics
    :ok
  end

  defp authorize_call(_app, _action, socket) do
    # Check if user can make API calls
    user_context = Map.get(socket.assigns, :user_context, %{})

    if Map.get(user_context, :anonymous, false) == true do
      {:error, "authentication_required"}
    else
      :ok
    end
  end

  defp execute_call(app, action, params, socket) do
    case Registry.lookup(app, action) do
      {:ok, endpoint_def} ->
        # Build arguments and call
        args = build_args(endpoint_def, params, socket)

        try do
          result = apply(endpoint_def.module, endpoint_def.function, args)
          normalize_result(result)
        rescue
          e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
            Logger.error("WebSocket API call error: #{Exception.message(e)}")
            {:error, "internal_error"}
        end

      {:error, :not_found} ->
        {:error, "endpoint_not_found"}
    end
  end

  defp build_args(endpoint_def, params, _socket) do
    case endpoint_def.arity do
      0 ->
        []

      1 ->
        # Single argument - pass params map or first param
        [Map.get(params, "arg1") || params]

      n ->
        # Multiple arguments
        Enum.map(1..n, fn i ->
          Map.get(params, "arg#{i}")
        end)
    end
  end

  defp normalize_result({:ok, value}), do: {:ok, serialize(value)}
  defp normalize_result({:error, _} = error), do: error
  defp normalize_result(:ok), do: {:ok, %{status: "ok"}}
  defp normalize_result(value) when is_map(value) or is_list(value), do: {:ok, serialize(value)}
  defp normalize_result(value), do: {:ok, serialize(value)}

  defp serialize(value) do
    PrismaticApi.Plugs.Serializer.serialize(value)
  end

  defp push_initial_state(socket) do
    topic_pattern = Map.get(socket.assigns, :topic_pattern)

    case topic_pattern do
      "*" ->
        # Send all endpoints for wildcard
        endpoints = Registry.all_endpoints()

        push(socket, "endpoint_list", %{
          endpoints: format_endpoints(endpoints),
          count: length(endpoints)
        })

      app when is_binary(app) ->
        # Send endpoints for specific app (filter out patterns with ":")
        if not String.contains?(app, ":") do
          endpoints =
            Registry.all_endpoints()
            |> Enum.filter(fn ep -> ep.app_name == app end)

          push(socket, "endpoint_list", %{
            endpoints: format_endpoints(endpoints),
            count: length(endpoints)
          })
        else
          :ok
        end

      _ ->
        # Specific action - no initial state needed
        :ok
    end
  end

  defp format_endpoints(endpoints) do
    Enum.map(endpoints, fn ep ->
      %{
        app: ep.app_name,
        action: ep.action_name,
        method: ep.http_method,
        path: "/api/v1/#{ep.app_name}/#{ep.action_name}"
      }
    end)
  end

  defp filter_endpoints_for_user(endpoints, socket) do
    user_roles = get_in(socket.assigns, [:current_user, :roles]) || ["viewer"]

    Enum.filter(endpoints, fn endpoint ->
      endpoint_access_level = endpoint_access_level(endpoint)
      has_sufficient_role?(user_roles, endpoint_access_level)
    end)
  end

  defp endpoint_access_level(endpoint) do
    method = Map.get(endpoint, :http_method, "GET") |> to_string() |> String.upcase()

    cond do
      method in ["DELETE"] -> :admin
      method in ["PUT", "PATCH", "POST"] -> :operator
      true -> :viewer
    end
  end

  defp has_sufficient_role?(roles, :viewer),
    do: Enum.any?(roles, &(&1 in ["viewer", "operator", "admin"]))

  defp has_sufficient_role?(roles, :operator),
    do: Enum.any?(roles, &(&1 in ["operator", "admin"]))

  defp has_sufficient_role?(roles, :admin), do: Enum.any?(roles, &(&1 in ["admin"]))

  defp validate_pattern(pattern) when is_binary(pattern) do
    cond do
      String.match?(pattern, ~r/^[a-z0-9_*:]+$/) ->
        :ok

      true ->
        {:error, "invalid_pattern"}
    end
  end

  defp validate_pattern(_), do: {:error, "pattern_must_be_string"}

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_error(reason), do: inspect(reason)

  defp truncate_doc(nil), do: nil
  defp truncate_doc(doc) when byte_size(doc) > 200, do: String.slice(doc, 0, 200) <> "..."
  defp truncate_doc(doc), do: doc

  defp generate_ref do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end
end
