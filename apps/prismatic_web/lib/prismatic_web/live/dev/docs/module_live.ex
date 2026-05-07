# OTEL:NO_LOGGING_OK - Pre-existing gap, change was moduledoc or atom fix only
# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.DevTools.Docs.ModuleLive do
  @moduledoc """
  Module detail LiveView for the Documentation Browser.

  Displays comprehensive documentation for a single module including:
  - Full @moduledoc rendered via Earmark
  - @spec annotations with syntax highlighting
  - @type definitions
  - Callback specifications
  - Function documentation with inline specs
  - Cross-links to coverage, tests, and benchmarks
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DevToolsComponents

  alias PrismaticWeb.DevTools.DocBrowser

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Module Documentation")
      |> assign(:module_doc, nil)
      |> assign(:function_docs, [])
      |> assign(:specs, [])
      |> assign(:types, [])
      |> assign(:callbacks, [])
      |> assign(:app_name, nil)
      |> assign(:module_name, nil)
      |> assign(:module_atom, nil)
      |> assign(:error, nil)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"app" => app_name, "module" => module_param}, _uri, socket) do
    module_atom = param_to_module(module_param)

    case DocBrowser.get_module_doc(module_atom) do
      {:ok, module_doc} ->
        function_docs = DocBrowser.get_function_docs(module_atom)
        specs = DocBrowser.get_module_specs(module_atom)
        types = DocBrowser.get_module_types(module_atom)
        callbacks = DocBrowser.get_module_callbacks(module_atom)

        socket =
          socket
          |> assign(:page_title, "#{inspect(module_atom)} - Documentation")
          |> assign(:module_doc, module_doc)
          |> assign(:function_docs, function_docs)
          |> assign(:specs, specs)
          |> assign(:types, types)
          |> assign(:callbacks, callbacks)
          |> assign(:app_name, app_name)
          |> assign(:module_name, module_param)
          |> assign(:module_atom, module_atom)
          |> assign(:error, nil)

        {:noreply, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> assign(:app_name, app_name)
          |> assign(:module_name, module_param)
          |> assign(:error, :not_found)
          |> assign(:page_title, "Module Not Found")

        {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 py-8">
      <.dev_breadcrumb items={breadcrumb_items(@app_name, @module_name)} />

      <%= if @error == :not_found do %>
        <div class="text-center py-16">
          <.icon name="hero-exclamation-triangle" class="w-16 h-16 text-yellow-500 mx-auto mb-4" />
          <h3 class="text-lg font-medium text-white mb-2">Module Not Found</h3>
          <p class="text-gray-400 mb-4">
            Documentation for "{@module_name}" could not be found.
          </p>
          <.link
            navigate={~p"/dev/docs/#{@app_name}"}
            class="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg"
          >
            Back to {@app_name}
          </.link>
        </div>
      <% else %>
        <%= if @module_doc do %>
          <.render_module_detail
            module_doc={@module_doc}
            function_docs={@function_docs}
            specs={@specs}
            types={@types}
            callbacks={@callbacks}
            app_name={@app_name}
            module_atom={@module_atom}
          />
        <% end %>
      <% end %>
    </div>
    """
  end

  defp render_module_detail(assigns) do
    ~H"""
    <!-- Module Header -->
    <div class="mb-8">
      <div class="flex items-start justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            {inspect(@module_atom)}
          </h1>
          <p class="text-gray-400">
            {@app_name} &bull; {length(@function_docs)} functions &bull; {length(@specs)} specs &bull; {length(@types)} types
          </p>
        </div>
        <div class="flex-shrink-0">
          <.cross_links module={@module_atom} app={@app_name} />
        </div>
      </div>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
      <!-- Sidebar Navigation -->
      <div class="lg:col-span-1 hidden lg:block">
        <div class="sticky top-4">
          <.module_nav
            functions={@function_docs}
            types={@types}
            callbacks={@callbacks}
          />
          
    <!-- Quick Stats -->
          <div class="mt-4 bg-gray-800 border border-gray-700 rounded-lg p-4 space-y-3">
            <h4 class="text-xs font-semibold text-gray-400 uppercase tracking-wide">Stats</h4>
            <div class="space-y-2">
              <div class="flex justify-between text-sm">
                <span class="text-gray-400">Functions</span>
                <span class="text-white font-medium">{length(@function_docs)}</span>
              </div>
              <div class="flex justify-between text-sm">
                <span class="text-gray-400">Specs</span>
                <span class="text-white font-medium">{length(@specs)}</span>
              </div>
              <div class="flex justify-between text-sm">
                <span class="text-gray-400">Types</span>
                <span class="text-white font-medium">{length(@types)}</span>
              </div>
              <div class="flex justify-between text-sm">
                <span class="text-gray-400">Callbacks</span>
                <span class="text-white font-medium">{length(@callbacks)}</span>
              </div>
              <div class="flex justify-between text-sm">
                <span class="text-gray-400">Spec Coverage</span>
                <span class={"font-medium #{spec_coverage_text(@function_docs, @specs)}"}>
                  {spec_coverage_pct(@function_docs, @specs)}%
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="lg:col-span-3 space-y-8">
        <!-- Module Documentation -->
        <section class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <h2 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
            <.icon name="hero-document-text" class="w-5 h-5 text-indigo-400" /> Module Documentation
          </h2>
          <div class="prose prose-invert prose-sm max-w-none">
            {raw(format_doc_content(@module_doc.doc))}
          </div>
        </section>
        
    <!-- Types Section -->
        <%= if @types != [] do %>
          <section class="bg-gray-800 border border-gray-700 rounded-lg p-6">
            <h2 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
              <.icon name="hero-tag" class="w-5 h-5 text-blue-400" /> Types ({length(@types)})
            </h2>
            <.type_display types={@types} />
          </section>
        <% end %>
        
    <!-- Callbacks Section -->
        <%= if @callbacks != [] do %>
          <section class="bg-gray-800 border border-gray-700 rounded-lg p-6">
            <h2 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
              <.icon name="hero-arrow-right-circle" class="w-5 h-5 text-amber-400" /> Callbacks ({length(@callbacks)})
            </h2>
            <div class="space-y-4">
              <div
                :for={cb <- @callbacks}
                id={"callback-#{cb.name}"}
                class="bg-gray-900 border border-gray-700 rounded-md p-4"
              >
                <h3 class="text-sm font-medium text-amber-300 mb-2">
                  {cb.name}/{cb.arity}
                </h3>
                <pre class="text-sm text-green-300 font-mono whitespace-pre-wrap"><code>{cb.spec_string}</code></pre>
              </div>
            </div>
          </section>
        <% end %>
        
    <!-- Functions Section -->
        <section class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <h2 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
            <.icon name="hero-code-bracket" class="w-5 h-5 text-green-400" /> Functions ({length(@function_docs)})
          </h2>

          <%= if @function_docs == [] do %>
            <p class="text-gray-400 italic">No exported functions documented.</p>
          <% else %>
            <div class="space-y-6">
              <div
                :for={func <- @function_docs}
                id={"#{func.function}-#{func.arity}"}
                class="border-b border-gray-700 pb-6 last:border-b-0 last:pb-0"
              >
                <div class="flex items-start justify-between mb-2">
                  <h3 class="text-lg font-medium text-white">
                    {func.function}/{func.arity}
                  </h3>
                  <span class={"text-xs px-2 py-0.5 rounded-full #{type_badge_class(func.type)}"}>
                    {func.type}
                  </span>
                </div>
                
    <!-- Inline spec for this function -->
                <%= if func.metadata[:spec] do %>
                  <div class="mb-3 bg-gray-900 border border-gray-700 rounded-md px-3 py-2">
                    <span class="text-xs font-medium text-purple-400 uppercase tracking-wide">@spec</span>
                    <pre class="text-sm text-green-300 font-mono whitespace-pre-wrap mt-1"><code>{func.metadata.spec.spec_string}</code></pre>
                  </div>
                <% end %>

                <div class="prose prose-invert prose-sm max-w-none">
                  {raw(format_doc_content(func.doc))}
                </div>
              </div>
            </div>
          <% end %>
        </section>
        
    <!-- All Specs Summary -->
        <%= if @specs != [] do %>
          <section class="bg-gray-800 border border-gray-700 rounded-lg p-6">
            <h2 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
              <.icon name="hero-clipboard-document-list" class="w-5 h-5 text-purple-400" /> All Specs ({length(@specs)})
            </h2>
            <.spec_display specs={@specs} />
          </section>
        <% end %>
      </div>
    </div>
    """
  end

  # Helpers

  defp breadcrumb_items(app_name, module_name) do
    [
      {"Dev Tools", "/dev/tools"},
      {"Documentation", "/dev/docs"},
      {app_name || "App", "/dev/docs/#{app_name}"},
      {module_name || "Module", "#"}
    ]
  end

  defp param_to_module(param) when is_binary(param) do
    # Convert URL param format "Elixir-Foo-Bar" or "Elixir.Foo.Bar" to module atom
    module_string = String.replace(param, "-", ".")

    # Ensure it starts with "Elixir." prefix
    module_string =
      if String.starts_with?(module_string, "Elixir.") do
        module_string
      else
        "Elixir.#{module_string}"
      end

    String.to_existing_atom(module_string)
  rescue
    ArgumentError -> String.to_existing_atom("Elixir.#{param}")
  end

  defp format_doc_content(content) when is_binary(content) do
    case Earmark.as_html(content) do
      {:ok, html, _} -> html
      {:error, _html, _messages} -> Phoenix.HTML.html_escape(content)
    end
  end

  defp format_doc_content(_), do: ""

  defp type_badge_class(:function), do: "bg-green-500/10 text-green-400 border border-green-500/30"
  defp type_badge_class(:macro), do: "bg-purple-500/10 text-purple-400 border border-purple-500/30"
  defp type_badge_class(:callback), do: "bg-amber-500/10 text-amber-400 border border-amber-500/30"
  defp type_badge_class(_), do: "bg-gray-500/10 text-gray-400 border border-gray-500/30"

  defp spec_coverage_pct(function_docs, specs) do
    total = length(function_docs)

    if total > 0 do
      Float.round(length(specs) / total * 100.0, 1)
    else
      0.0
    end
  end

  defp spec_coverage_text(function_docs, specs) do
    pct = spec_coverage_pct(function_docs, specs)

    cond do
      pct >= 80.0 -> "text-green-400"
      pct >= 60.0 -> "text-yellow-400"
      pct >= 40.0 -> "text-orange-400"
      true -> "text-red-400"
    end
  end
end
