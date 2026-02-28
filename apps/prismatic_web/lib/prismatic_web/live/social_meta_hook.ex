defmodule PrismaticWeb.SocialMetaHook do
  @moduledoc """
  LiveView hook for automatically setting social media meta tags.

  Attaches to LiveView lifecycle and sets Open Graph and Twitter Card
  metadata based on the current route path.

  ## Usage

  Add to your LiveView module:

      defmodule MyLive do
        use PrismaticWeb, :live_view

        on_mount PrismaticWeb.SocialMetaHook

        # Your LiveView implementation
      end

  Or attach globally in router.ex:

      live_session :default, on_mount: [PrismaticWeb.SocialMetaHook] do
        # Your routes
      end
  """

  import Phoenix.Component
  import Phoenix.LiveView

  @doc """
  Attaches social metadata based on current route.

  Sets the following assigns:
  - `:social_meta` - Map with title, description, image, type, etc.
  - `:page_title` - Page title for <title> tag
  - `:current_url` - Full URL for og:url tag
  - `:current_uri` - Route path for sidebar active state detection
  """
  @spec on_mount(term(), term(), term(), term()) :: term()
  def on_mount(:default, _params, _session, socket) do
    socket = attach_hook(socket, :set_social_meta, :handle_params, &set_social_meta/3)
    {:cont, socket}
  end

  defp set_social_meta(_params, url, socket) do
    # Extract route path from URI
    route = URI.parse(url).path || "/"

    # Get metadata for this route
    social_meta = PrismaticWeb.SocialMeta.for_route(route)

    # Build full URL
    base_url = PrismaticWeb.Endpoint.url()
    current_url = "#{base_url}#{route}"

    socket =
      socket
      |> assign(:social_meta, social_meta)
      |> assign(:page_title, extract_page_title(social_meta.title))
      |> assign(:current_url, current_url)
      |> assign(:current_route, route)
      |> assign(:current_uri, route)
      # Also set landing layout assigns for og: tags
      |> assign(:og_title, social_meta.title)
      |> assign(:og_description, social_meta.description)
      |> assign(:og_url, current_url)
      |> assign(:meta_description, social_meta.description)

    {:cont, socket}
  end

  # Extract page title without suffix
  defp extract_page_title(full_title) do
    full_title
    |> String.split(" - ")
    |> List.first()
  end
end
