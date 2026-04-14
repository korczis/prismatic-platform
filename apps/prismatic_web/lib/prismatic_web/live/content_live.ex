defmodule PrismaticWeb.ContentLive do
  @moduledoc """
  Universal content LiveView that renders Zola-sourced Markdown pages.

  Serves all formerly-Zola-owned routes (`/about`, `/capabilities`, `/developers/*`,
  etc.) within the unified hub layout (topnav + sidebar). Uses `ContentLoader` to
  resolve URL paths to Markdown files and `MarkdownRenderer` for HTML conversion.

  ## Routing

  Matches path segments and passes them to `ContentLoader.load/1`:

      live "/about",                    ContentLive, :show
      live "/:section",                 ContentLive, :show
      live "/:section/:slug",           ContentLive, :show
      live "/:section/:sub/:slug",      ContentLive, :show

  ## Fallback

  When a content file is not found, shows a friendly 404 with navigation back.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Content.ContentLoader

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(_params, url, socket) do
    path = URI.parse(url).path || "/"

    socket =
      case ContentLoader.load(path) do
        {:ok, page} ->
          assign(socket,
            page: page,
            page_title: "#{page.title} | Prismatic Platform",
            current_page: path_to_page_atom(path),
            hide_sidebar_hamburger: true,
            not_found: false
          )

        {:error, :not_found} ->
          assign(socket,
            page: nil,
            page_title: "Not Found | Prismatic Platform",
            current_page: nil,
            hide_sidebar_hamburger: true,
            not_found: true
          )
      end

    {:noreply, socket}
  end

  # FLLM:CSS_OK — one-line override to hide the Flowbite drawer toggle button
  # on a page that intentionally has no sidebar. Cannot be expressed as a
  # Tailwind utility since the selector targets a data attribute on an element
  # rendered by the parent layout.
  @impl true
  def render(assigns) do
    ~H"""
    <style>
      /* Hide the main navbar hamburger since this page has no sidebar */
      [data-drawer-toggle="sidebar-navigation"] { display: none !important; }
    </style>
    <div class="min-h-screen bg-gray-950">
      <%!-- Dummy sidebar for Flowbite to avoid JS error on DOMContentLoaded --%>
      <div id="sidebar-navigation" class="hidden"></div>
      <%= if @not_found do %>
        <div class="flex flex-col items-center justify-center min-h-[60vh] text-center px-4">
          <div class="w-16 h-16 bg-gray-800 rounded-2xl flex items-center justify-center mb-6">
            <svg class="w-8 h-8 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9.172 16.172a4 4 0 015.656 0M9 10h.01M15 10h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          </div>
          <h1 class="text-3xl font-bold text-white mb-3">Page Not Found</h1>
          <p class="text-gray-400 mb-8 max-w-md">
            This content page doesn't exist yet or is being migrated from the old site.
          </p>
          <div class="flex gap-4">
            <.link
              navigate={~p"/hub/dashboard"}
              class="px-6 py-3 bg-indigo-600 hover:bg-indigo-700 text-white rounded-xl font-medium transition-colors"
            >
              Go to Dashboard
            </.link>
            <.link
              navigate={~p"/blog"}
              class="px-6 py-3 bg-gray-800 hover:bg-gray-700 text-gray-300 hover:text-white rounded-xl font-medium transition-colors border border-gray-700"
            >
              Visit Blog
            </.link>
          </div>
        </div>
      <% else %>
        <%!-- TALL HERO HEADER --%>
        <div class="w-full border-b border-gray-800 bg-gray-900/40 pt-24 pb-20 px-6 mb-12">
          <div class="max-w-5xl mx-auto">
            <%!-- Breadcrumb --%>
            <nav class="flex items-center gap-2 text-sm text-gray-500 mb-6 font-medium">
              <.link navigate={~p"/"} class="hover:text-gray-300 transition-colors">Home</.link>
              <%= for {segment, path} <- breadcrumb_segments(@page.path) do %>
                <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                </svg>
                <.link navigate={path} class="hover:text-gray-300 transition-colors capitalize">
                  {segment}
                </.link>
              <% end %>
            </nav>

            <h1 class="text-5xl font-extrabold text-white tracking-tight">{@page.title}</h1>
            <%= if @page.description != "" do %>
              <p class="text-gray-400 mt-6 text-xl max-w-3xl leading-relaxed">{@page.description}</p>
            <% end %>
          </div>
        </div>

        <%!-- CONTENT BODY --%>
        <div class="px-6 pb-24">
          <div class="max-w-4xl mx-auto prose prose-invert prose-indigo prose-lg">
            {Phoenix.HTML.raw(Phoenix.HTML.safe_to_string(@page.html))}
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Generate breadcrumb segments from a URL path
  defp breadcrumb_segments("/"), do: []

  defp breadcrumb_segments(path) do
    segments = path |> String.trim_leading("/") |> String.split("/", trim: true)

    segments
    |> Enum.with_index()
    |> Enum.map(fn {segment, i} ->
      partial_path = "/" <> Enum.join(Enum.take(segments, i + 1), "/")
      {String.replace(segment, "-", " "), partial_path}
    end)
  end

  # Map path to an atom for nav highlighting
  defp path_to_page_atom("/about"), do: :about
  defp path_to_page_atom("/blog" <> _), do: :blog
  defp path_to_page_atom("/glossary" <> _), do: :glossary
  defp path_to_page_atom("/academy" <> _), do: :academy
  defp path_to_page_atom("/developers" <> _), do: :developers
  defp path_to_page_atom("/capabilities" <> _), do: :capabilities
  defp path_to_page_atom("/architecture" <> _), do: :architecture
  defp path_to_page_atom(_), do: nil
end
