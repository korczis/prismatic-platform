defmodule PrismaticApi.DevTools.ApiExplorer do
  @moduledoc """
  Interactive API explorer UI for the Prismatic API.

  Provides a web-based interface for:
  - Browsing discovered endpoints
  - Testing API calls interactively
  - Viewing request/response history
  - Generating code snippets

  ## Features

  - Endpoint browser with search and filtering
  - Request builder with parameter auto-completion
  - Response viewer with syntax highlighting
  - Request history with replay capability
  - Code snippet generation (curl, JavaScript, Python, Elixir)

  ## Routes

  - `GET /api/explorer` - Main explorer UI
  - `GET /api/explorer/endpoints` - Endpoint catalog
  - `POST /api/explorer/execute` - Execute test request
  - `GET /api/explorer/history` - Request history
  """

  use Phoenix.Controller, formats: [:json, :html]

  alias PrismaticApi.Discovery.Registry

  require Logger

  @history_limit 100

  @doc """
  Serves the API explorer HTML interface.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    html = explorer_html()

    conn
    |> put_resp_content_type("text/html")
    |> send_resp(200, html)
  end

  @doc """
  Returns all endpoints with their documentation.
  """
  @spec endpoints(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def endpoints(conn, params) do
    search = Map.get(params, "search", "")
    method_filter = Map.get(params, "method")
    app_filter = Map.get(params, "app")

    endpoints =
      Registry.all_endpoints()
      |> filter_by_search(search)
      |> filter_by_method(method_filter)
      |> filter_by_app(app_filter)
      |> Enum.map(&format_endpoint/1)
      |> Enum.sort_by(& &1.app)

    apps =
      Registry.all_endpoints()
      |> Enum.map(& &1.app_name)
      |> Enum.uniq()
      |> Enum.sort()

    json(conn, %{
      endpoints: endpoints,
      count: length(endpoints),
      apps: apps,
      methods: [:get, :post, :put, :delete, :patch]
    })
  end

  @doc """
  Returns details for a specific endpoint.
  """
  @spec endpoint_detail(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def endpoint_detail(conn, %{"app" => app, "action" => action}) do
    case Registry.lookup(app, action) do
      {:ok, endpoint} ->
        detail = format_endpoint_detail(endpoint)
        json(conn, %{ok: true, endpoint: detail})

      {:error, :not_found} ->
        conn
        |> put_status(404)
        |> json(%{ok: false, error: "Endpoint not found"})
    end
  end

  @doc """
  Executes a test request and returns the result.
  """
  @spec execute(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def execute(conn, params) do
    app = Map.get(params, "app")
    action = Map.get(params, "action")
    method = Map.get(params, "method", "GET") |> String.upcase()
    request_params = Map.get(params, "params", %{})

    start_time = System.monotonic_time(:microsecond)

    result =
      case Registry.lookup(app, action) do
        {:ok, endpoint} ->
          execute_request(endpoint, method, request_params)

        {:error, :not_found} ->
          {:error, 404, "Endpoint not found"}
      end

    duration = System.monotonic_time(:microsecond) - start_time

    response =
      case result do
        {:ok, status, data} ->
          %{
            ok: true,
            status: status,
            data: data,
            duration_us: duration,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
          }

        {:error, status, reason} ->
          %{
            ok: false,
            status: status,
            error: reason,
            duration_us: duration,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
          }
      end

    # Record in history
    record_history(conn, app, action, method, request_params, response)

    json(conn, response)
  end

  @doc """
  Returns request history for the current session.
  """
  @spec history(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def history(conn, _params) do
    history = get_history(conn)
    json(conn, %{history: history, count: length(history)})
  end

  @doc """
  Generates code snippets for an endpoint.
  """
  @spec snippets(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def snippets(conn, %{"app" => app, "action" => action} = params) do
    case Registry.lookup(app, action) do
      {:ok, endpoint} ->
        request_params = Map.get(params, "params", %{})

        snippets = %{
          curl: generate_curl_snippet(endpoint, request_params),
          javascript: generate_js_snippet(endpoint, request_params),
          python: generate_python_snippet(endpoint, request_params),
          elixir: generate_elixir_snippet(endpoint, request_params)
        }

        json(conn, %{ok: true, snippets: snippets})

      {:error, :not_found} ->
        conn
        |> put_status(404)
        |> json(%{ok: false, error: "Endpoint not found"})
    end
  end

  # Private functions

  defp filter_by_search(endpoints, ""), do: endpoints

  defp filter_by_search(endpoints, search) do
    search_lower = String.downcase(search)

    Enum.filter(endpoints, fn ep ->
      String.contains?(String.downcase(ep.app_name), search_lower) or
        String.contains?(String.downcase(ep.action_name), search_lower) or
        (ep.doc && String.contains?(String.downcase(ep.doc), search_lower))
    end)
  end

  # Exposed (`@doc false`) so AtomSafetyRegressionTest can assert the
  # adversarial-method-string path does not raise, at runtime.
  @doc false
  def filter_by_method(endpoints, nil), do: endpoints
  def filter_by_method(endpoints, ""), do: endpoints

  # Whitelist over the canonical HTTP method atoms — prevents ArgumentError
  # from String.to_existing_atom/1 on adversarial query input (#1425, ZERO).
  @http_methods %{
    "get" => :get,
    "post" => :post,
    "put" => :put,
    "delete" => :delete,
    "patch" => :patch,
    "head" => :head,
    "options" => :options
  }

  def filter_by_method(endpoints, method) when is_binary(method) do
    case Map.get(@http_methods, String.downcase(method)) do
      nil -> endpoints
      method_atom -> Enum.filter(endpoints, &(&1.http_method == method_atom))
    end
  end

  def filter_by_method(endpoints, _other), do: endpoints

  defp filter_by_app(endpoints, nil), do: endpoints
  defp filter_by_app(endpoints, ""), do: endpoints
  defp filter_by_app(endpoints, app), do: Enum.filter(endpoints, &(&1.app_name == app))

  defp format_endpoint(ep) do
    %{
      app: ep.app_name,
      action: ep.action_name,
      method: ep.http_method |> Atom.to_string() |> String.upcase(),
      path: "/api/v1/#{ep.app_name}/#{ep.action_name}",
      arity: ep.arity,
      summary: truncate_doc(ep.doc)
    }
  end

  defp format_endpoint_detail(ep) do
    %{
      app: ep.app_name,
      action: ep.action_name,
      method: ep.http_method |> Atom.to_string() |> String.upcase(),
      path: "/api/v1/#{ep.app_name}/#{ep.action_name}",
      module: inspect(ep.module),
      function: "#{ep.function}/#{ep.arity}",
      doc: ep.doc,
      parameters:
        Enum.map(ep.param_specs, fn spec ->
          %{
            name: spec.name,
            type: spec.type,
            required: spec.required,
            doc: spec.doc,
            default: spec.default
          }
        end)
    }
  end

  defp execute_request(endpoint, _method, params) do
    args = build_args(endpoint, params)

    try do
      result = apply(endpoint.module, endpoint.function, args)

      case result do
        {:ok, data} -> {:ok, 200, PrismaticApi.Plugs.Serializer.serialize(data)}
        {:error, reason} -> {:error, 422, format_error(reason)}
        :ok -> {:ok, 200, %{status: "ok"}}
        data -> {:ok, 200, PrismaticApi.Plugs.Serializer.serialize(data)}
      end
    rescue
      e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        {:error, 500, Exception.message(e)}
    end
  end

  defp build_args(endpoint, params) do
    case endpoint.arity do
      0 -> []
      1 -> [params]
      n -> Enum.map(1..n, &Map.get(params, "arg#{&1}"))
    end
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_error(reason), do: inspect(reason)

  defp truncate_doc(nil), do: nil
  defp truncate_doc(doc) when byte_size(doc) > 100, do: String.slice(doc, 0, 100) <> "..."
  defp truncate_doc(doc), do: doc

  defp record_history(conn, app, action, method, params, response) do
    history_key = {:api_explorer_history, get_session_id(conn)}

    entry = %{
      app: app,
      action: action,
      method: method,
      params: params,
      response: response,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    history = Process.get(history_key, [])
    updated = [entry | history] |> Enum.take(@history_limit)
    Process.put(history_key, updated)
  end

  defp get_history(conn) do
    history_key = {:api_explorer_history, get_session_id(conn)}
    Process.get(history_key, [])
  end

  defp get_session_id(conn) do
    case Plug.Conn.get_session(conn, :explorer_session_id) do
      nil -> "anonymous"
      id -> id
    end
  end

  defp generate_curl_snippet(ep, params) do
    url = "http://localhost:4004/api/v1/#{ep.app_name}/#{ep.action_name}"
    method = ep.http_method |> Atom.to_string() |> String.upcase()

    params_str =
      if method == "GET" && map_size(params) > 0 do
        query = URI.encode_query(params)
        "?#{query}"
      else
        ""
      end

    body_opt =
      if method != "GET" && map_size(params) > 0 do
        " \\\n  -d '#{Jason.encode!(params)}'"
      else
        ""
      end

    """
    curl -X #{method} '#{url}#{params_str}' \\
      -H 'Content-Type: application/json' \\
      -H 'Authorization: Bearer YOUR_API_KEY'#{body_opt}
    """
    |> String.trim()
  end

  defp generate_js_snippet(ep, params) do
    url = "/api/v1/#{ep.app_name}/#{ep.action_name}"
    method = ep.http_method |> Atom.to_string() |> String.upcase()

    """
    const response = await fetch('#{url}', {
      method: '#{method}',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer YOUR_API_KEY'
      },
      #{if method == "GET", do: "", else: "body: JSON.stringify(#{Jason.encode!(params)})"}
    });

    const data = await response.json();
    console.log(data);
    """
    |> String.trim()
  end

  defp generate_python_snippet(ep, params) do
    url = "http://localhost:4004/api/v1/#{ep.app_name}/#{ep.action_name}"
    method = ep.http_method |> Atom.to_string()

    """
    import requests

    response = requests.#{method}(
        '#{url}',
        headers={
            'Content-Type': 'application/json',
            'Authorization': 'Bearer YOUR_API_KEY'
        },
        #{if method == "get", do: "", else: "json=#{inspect(params, limit: :infinity)}"}
    )

    print(response.json())
    """
    |> String.trim()
  end

  defp generate_elixir_snippet(ep, params) do
    """
    # Using Req library
    {:ok, response} = Req.#{ep.http_method}(
      "http://localhost:4004/api/v1/#{ep.app_name}/#{ep.action_name}",
      headers: [
        {"content-type", "application/json"},
        {"authorization", "Bearer YOUR_API_KEY"}
      ],
      #{if ep.http_method == :get, do: "", else: "json: #{inspect(params)}"}
    )

    IO.inspect(response.body)
    """
    |> String.trim()
  end

  defp explorer_html do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Prismatic API Explorer</title>
      <script src="https://cdn.tailwindcss.com"></script>
      <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/styles/github-dark.min.css">
      <script src="https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/highlight.min.js"></script>
    </head>
    <body class="bg-gray-900 text-gray-100 min-h-screen">
      <div class="container mx-auto px-4 py-8">
        <header class="mb-8">
          <h1 class="text-3xl font-bold text-blue-400">Prismatic API Explorer</h1>
          <p class="text-gray-400 mt-2">Interactive API testing and documentation</p>
        </header>

        <div class="grid grid-cols-12 gap-6">
          <!-- Endpoint List -->
          <div class="col-span-4 bg-gray-800 rounded-lg p-4">
            <div class="mb-4">
              <input type="text" id="search" placeholder="Search endpoints..."
                class="w-full px-3 py-2 bg-gray-700 rounded border border-gray-600 focus:border-blue-500 focus:outline-none">
            </div>
            <div class="mb-4 flex gap-2">
              <select id="method-filter" class="px-3 py-2 bg-gray-700 rounded border border-gray-600">
                <option value="">All Methods</option>
                <option value="GET">GET</option>
                <option value="POST">POST</option>
                <option value="PUT">PUT</option>
                <option value="DELETE">DELETE</option>
              </select>
              <select id="app-filter" class="px-3 py-2 bg-gray-700 rounded border border-gray-600">
                <option value="">All Apps</option>
              </select>
            </div>
            <div id="endpoint-list" class="space-y-2 max-h-96 overflow-y-auto">
              <!-- Endpoints loaded here -->
            </div>
          </div>

          <!-- Request Builder -->
          <div class="col-span-8 space-y-6">
            <div class="bg-gray-800 rounded-lg p-4">
              <h2 class="text-xl font-semibold mb-4">Request Builder</h2>
              <div id="request-builder" class="space-y-4">
                <p class="text-gray-500">Select an endpoint to start testing</p>
              </div>
            </div>

            <div class="bg-gray-800 rounded-lg p-4">
              <h2 class="text-xl font-semibold mb-4">Response</h2>
              <div id="response-viewer" class="min-h-32">
                <pre><code class="language-json text-sm">// Response will appear here</code></pre>
              </div>
            </div>
          </div>
        </div>
      </div>

      <script>
        let selectedEndpoint = null;

        async function loadEndpoints() {
          const search = document.getElementById('search').value;
          const method = document.getElementById('method-filter').value;
          const app = document.getElementById('app-filter').value;

          const params = new URLSearchParams();
          if (search) params.set('search', search);
          if (method) params.set('method', method);
          if (app) params.set('app', app);

          const res = await fetch('/api/explorer/endpoints?' + params.toString());
          const data = await res.json();

          const list = document.getElementById('endpoint-list');
          list.innerHTML = data.endpoints.map(ep => `
            <div class="p-3 bg-gray-700 rounded cursor-pointer hover:bg-gray-600"
                 onclick="selectEndpoint('${ep.app}', '${ep.action}')">
              <div class="flex justify-between items-center">
                <span class="font-mono text-sm">${ep.app}/${ep.action}</span>
                <span class="text-xs px-2 py-1 rounded ${methodColor(ep.method)}">${ep.method}</span>
              </div>
              <p class="text-xs text-gray-400 mt-1">${ep.summary || ''}</p>
            </div>
          `).join('');

          // Update app filter
          const appFilter = document.getElementById('app-filter');
          appFilter.innerHTML = '<option value="">All Apps</option>' +
            data.apps.map(a => `<option value="${a}">${a}</option>`).join('');
        }

        function methodColor(method) {
          const colors = {
            'GET': 'bg-green-600',
            'POST': 'bg-blue-600',
            'PUT': 'bg-yellow-600',
            'DELETE': 'bg-red-600'
          };
          return colors[method] || 'bg-gray-600';
        }

        async function selectEndpoint(app, action) {
          const res = await fetch(`/api/explorer/endpoints/${app}/${action}`);
          const data = await res.json();

          if (!data.ok) return;

          selectedEndpoint = data.endpoint;
          renderRequestBuilder(data.endpoint);
        }

        function renderRequestBuilder(ep) {
          const builder = document.getElementById('request-builder');
          const paramsHtml = ep.parameters.length > 0
            ? ep.parameters.map(p => `
                <div class="flex items-center gap-2">
                  <label class="w-32 text-sm">${p.name}${p.required ? '*' : ''}</label>
                  <input type="text" name="${p.name}" placeholder="${p.type}"
                    class="flex-1 px-3 py-2 bg-gray-700 rounded border border-gray-600">
                </div>
              `).join('')
            : '<p class="text-gray-500">No parameters required</p>';

          builder.innerHTML = `
            <div class="flex items-center gap-4 mb-4">
              <span class="px-3 py-1 rounded ${methodColor(ep.method)}">${ep.method}</span>
              <code class="text-blue-400">${ep.path}</code>
            </div>
            <p class="text-sm text-gray-400 mb-4">${ep.doc || ''}</p>
            <div class="space-y-3 mb-4">
              ${paramsHtml}
            </div>
            <button onclick="executeRequest()"
              class="px-4 py-2 bg-blue-600 hover:bg-blue-500 rounded font-semibold">
              Execute Request
            </button>
          `;
        }

        async function executeRequest() {
          if (!selectedEndpoint) return;

          const params = {};
          document.querySelectorAll('#request-builder input').forEach(input => {
            if (input.value) params[input.name] = input.value;
          });

          const res = await fetch('/api/explorer/execute', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              app: selectedEndpoint.app,
              action: selectedEndpoint.action,
              method: selectedEndpoint.method,
              params: params
            })
          });

          const data = await res.json();

          const viewer = document.getElementById('response-viewer');
          viewer.innerHTML = `<pre><code class="language-json">${JSON.stringify(data, null, 2)}</code></pre>`;
          hljs.highlightAll();
        }

        // Event listeners
        document.getElementById('search').addEventListener('input', loadEndpoints);
        document.getElementById('method-filter').addEventListener('change', loadEndpoints);
        document.getElementById('app-filter').addEventListener('change', loadEndpoints);

        // Initial load
        loadEndpoints();
      </script>
    </body>
    </html>
    """
  end
end
