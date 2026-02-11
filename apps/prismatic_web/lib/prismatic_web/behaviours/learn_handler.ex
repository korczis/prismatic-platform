defmodule PrismaticWeb.Behaviours.LearnHandler do
  @moduledoc """
  Shared behavior for handling Learn button events across LiveViews.

  This module provides the universal "open_learn" event handler that can be
  included in any LiveView to enable contextual learning experiences.

  ## Usage

      defmodule MyLive do
        use PrismaticWeb, :live_view
        import PrismaticWeb.Behaviours.LearnHandler

        def handle_event("open_learn", params, socket) do
          handle_learn_event(params, socket)
        end
      end

  ## Architecture Compliance

  - Client-side navigation only (NO new APIs)
  - Context preservation through URL parameters
  - Universal integration across all LiveViews
  """

  import Phoenix.LiveView

  @doc """
  Handle "open_learn" event from Learn Button component.

  Extracts learn target and context, then navigates to Learn Router
  with proper URL encoding and context preservation.
  """
  def handle_learn_event(params, socket) do
    %{
      "target" => target,
      "context" => encoded_context,
      "mode" => mode
    } = params

    # Parse target
    {type, slug} = parse_learn_target(target)

    # Build learn URL with query parameters
    learn_url = build_learn_url(type, slug, mode, encoded_context, socket)

    # Navigate to learn experience
    {:noreply, push_navigate(socket, to: learn_url)}
  end

  # Parse learn target string
  defp parse_learn_target(target) when is_binary(target) do
    case String.split(target, ":", parts: 2) do
      [type, slug] -> {type, slug}
      [slug] -> {"concept", slug}
      _ -> {"unknown", "invalid"}
    end
  end

  defp parse_learn_target(_), do: {"unknown", "invalid"}

  # Build learn URL with context preservation
  defp build_learn_url(type, slug, mode, encoded_context, socket) do
    base_url = "/learn/#{type}/#{slug}"

    # Build query parameters
    query_params = []

    query_params =
      if mode && mode != "auto" do
        [{"mode", mode} | query_params]
      else
        query_params
      end

    query_params =
      if encoded_context && encoded_context != "" do
        [{"context", encoded_context} | query_params]
      else
        query_params
      end

    # Add current page as return URL
    current_path = get_current_path(socket)

    query_params =
      if current_path do
        enhanced_context = enhance_context_with_return_url(encoded_context, current_path)
        [{"context", enhanced_context} | Enum.reject(query_params, &(elem(&1, 0) == "context"))]
      else
        query_params
      end

    # Build final URL
    if query_params == [] do
      base_url
    else
      query_string = URI.encode_query(query_params)
      "#{base_url}?#{query_string}"
    end
  end

  # Get current path from socket
  defp get_current_path(socket) do
    case socket.assigns do
      %{live_action: %{path: path}} ->
        path

      %{current_path: path} ->
        path

      _ ->
        # Fallback: try to extract from current URL
        case socket.private[:connect_info] do
          %{request_path: path} -> path
          _ -> "/"
        end
    end
  rescue
    _ -> "/"
  end

  # Enhance context with return URL
  defp enhance_context_with_return_url("", return_url) do
    %{source_page: return_url}
    |> Jason.encode!()
    |> Base.encode64()
  rescue
    _ -> ""
  end

  defp enhance_context_with_return_url(encoded_context, return_url) when is_binary(encoded_context) do
    context =
      encoded_context
      |> Base.decode64!()
      |> Jason.decode!()

    enhanced_context = Map.put(context, :source_page, return_url)

    enhanced_context
    |> Jason.encode!()
    |> Base.encode64()
  rescue
    _ ->
      # Fallback to just return URL
      enhance_context_with_return_url("", return_url)
  end

  defp enhance_context_with_return_url(_, return_url) do
    enhance_context_with_return_url("", return_url)
  end

  @doc """
  Convenience macro to add learn event handling to a LiveView.

  ## Usage

      defmodule MyLive do
        use PrismaticWeb, :live_view
        use PrismaticWeb.Behaviours.LearnHandler

        # Other event handlers...
      end
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticWeb.Behaviours.LearnHandler

      def handle_event("open_learn", params, socket) do
        handle_learn_event(params, socket)
      end
    end
  end
end
