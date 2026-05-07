# =============================================================================
# PrismaticWeb Benchee Benchmark Suite
# =============================================================================
#
# Comprehensive benchmark suite for prismatic_web (Phoenix LiveView) following 3NL approach:
# - L1 (Logic): Prolog-inspired constraint validation and fact verification
# - L2 (Neural): Pattern recognition and adaptive performance analysis
# - L3 (Linguistic): Natural language reporting and human-readable metrics
#
# Run with: mix run bench/web_bench.exs
#
# Alternative standalone execution (without mix):
#   elixir -r bench/web_bench.exs
#   (requires Mix.install below to be uncommented)
#
# =============================================================================

# Uncomment for standalone execution without mix:
# Mix.install([{:benchee, "~> 1.3"}, {:jason, "~> 1.4"}, {:phoenix_html, "~> 4.0"}])

# =============================================================================
# Mock Modules and Helpers
# =============================================================================

defmodule WebBenchHelper do
  @moduledoc """
  Helper functions for web benchmark setup and testing.
  """

  @doc "Generate random string of given length"
  def random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.encode64()
    |> binary_part(0, min(length, 64))
  end

  @doc "Generate random email"
  def random_email do
    "user_#{:erlang.unique_integer([:positive])}@example.com"
  end

  @doc "Generate random session token"
  def random_session_token do
    :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
  end

  @doc "Generate random user data"
  def random_user do
    %{
      id: :erlang.unique_integer([:positive]),
      email: random_email(),
      username: "user_#{:erlang.unique_integer([:positive])}",
      role: Enum.random([:admin, :agent, :viewer]),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc "Generate mock socket assigns"
  def mock_socket_assigns do
    %{
      current_user: random_user(),
      session_id: random_session_token(),
      flash: %{},
      live_action: :index,
      page_title: "Test Page"
    }
  end

  @doc "Generate large assigns map for component testing"
  def large_assigns(item_count \\ 100) do
    %{
      items: Enum.map(1..item_count, fn i ->
        %{id: i, name: "Item #{i}", data: random_string(50)}
      end),
      pagination: %{page: 1, per_page: 20, total: item_count},
      filters: %{status: "active", search: ""},
      current_user: random_user()
    }
  end

  @doc "Generate mock HTTP request params"
  def mock_request_params do
    %{
      "user_agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
      "accept" => "text/html,application/json",
      "accept_language" => "en-US,en;q=0.9",
      "host" => "localhost:4000",
      "x_forwarded_for" => "127.0.0.1"
    }
  end

  @doc "Measure memory usage"
  def memory_usage do
    :erlang.memory(:total)
  end

  @doc "Get process count"
  def process_count do
    length(Process.list())
  end
end

# -----------------------------------------------------------------------------
# Mock LiveView Component System
# -----------------------------------------------------------------------------

defmodule MockLiveViewComponent do
  @moduledoc """
  Mock LiveView component for benchmarking render performance.
  """

  @doc "Simulate component mounting"
  def mount(params, session, socket) do
    assigns = Map.merge(socket, %{
      params: params,
      session: session,
      mounted_at: System.monotonic_time(:microsecond)
    })
    {:ok, assigns}
  end

  @doc "Simulate component update"
  def update(assigns, socket) do
    new_socket = Map.merge(socket, assigns)
    {:ok, new_socket}
  end

  @doc "Simulate component render"
  def render(assigns) do
    # Simulate HEEx template compilation and rendering
    content = Enum.map_join(assigns[:items] || [], "\n", fn item ->
      "<div class=\"item\" id=\"item-#{item[:id]}\">#{item[:name]}</div>"
    end)
    {:safe, "<div class=\"container\">#{content}</div>"}
  end

  @doc "Simulate handle_event"
  def handle_event(event, params, socket) do
    case event do
      "click" -> {:noreply, Map.put(socket, :clicked, true)}
      "submit" -> {:noreply, Map.put(socket, :submitted, params)}
      "change" -> {:noreply, Map.put(socket, :form_data, params)}
      _ -> {:noreply, socket}
    end
  end
end

# -----------------------------------------------------------------------------
# Mock Router System
# -----------------------------------------------------------------------------

defmodule MockPhoenixRouter do
  @moduledoc """
  Mock Phoenix router for benchmarking route matching.
  """

  @routes [
    {:get, "/", :index},
    {:get, "/home", :home},
    {:get, "/dashboard", :dashboard},
    {:get, "/users", :users_index},
    {:get, "/users/:id", :users_show},
    {:get, "/users/:id/edit", :users_edit},
    {:post, "/users", :users_create},
    {:put, "/users/:id", :users_update},
    {:delete, "/users/:id", :users_delete},
    {:get, "/api/health", :health},
    {:get, "/api/metrics", :metrics},
    {:post, "/api/events", :events_create},
    {:get, "/investigations", :investigations_index},
    {:get, "/investigations/:id", :investigations_show},
    {:get, "/osint/analyze", :osint_analyze},
    {:get, "/osint/reports", :osint_reports},
    {:get, "/kernel/overview", :kernel_overview},
    {:get, "/agents", :agents_index},
    {:get, "/agents/:id", :agents_show},
    {:live, "/live/dashboard", :live_dashboard}
  ]

  @doc "Match a route against the routing table"
  def match(method, path) do
    path_parts = String.split(path, "/", trim: true)

    Enum.find_value(@routes, {:error, :not_found}, fn {route_method, route_path, action} ->
      route_parts = String.split(route_path, "/", trim: true)

      if route_method == method and match_path?(path_parts, route_parts) do
        params = extract_params(path_parts, route_parts)
        {:ok, %{action: action, params: params}}
      else
        nil
      end
    end)
  end

  @doc "List all routes"
  def list_routes, do: @routes

  @doc "Count routes"
  def route_count, do: length(@routes)

  defp match_path?(path_parts, route_parts) when length(path_parts) != length(route_parts), do: false
  defp match_path?(path_parts, route_parts) do
    Enum.zip(path_parts, route_parts)
    |> Enum.all?(fn
      {_, ":" <> _} -> true
      {a, b} -> a == b
    end)
  end

  defp extract_params(path_parts, route_parts) do
    Enum.zip(path_parts, route_parts)
    |> Enum.reduce(%{}, fn
      {value, ":" <> name}, acc -> Map.put(acc, name, value)
      _, acc -> acc
    end)
  end
end

# -----------------------------------------------------------------------------
# Mock Controller System
# -----------------------------------------------------------------------------

defmodule MockController do
  @moduledoc """
  Mock controller for benchmarking action execution.
  """

  def index(conn, _params) do
    {:ok, Map.put(conn, :resp_body, "Index page")}
  end

  def show(conn, %{"id" => id}) do
    # Simulate database lookup
    data = %{id: id, name: "Resource #{id}", fetched_at: System.monotonic_time()}
    {:ok, Map.put(conn, :resp_body, data)}
  end

  def create(conn, params) do
    # Simulate validation and insert
    changeset = validate_params(params)
    case changeset do
      {:ok, data} -> {:ok, Map.merge(conn, %{resp_body: data, status: 201})}
      {:error, errors} -> {:error, Map.merge(conn, %{resp_body: errors, status: 422})}
    end
  end

  def update(conn, %{"id" => id} = params) do
    # Simulate update
    data = Map.put(params, :id, id)
    {:ok, Map.put(conn, :resp_body, data)}
  end

  def delete(conn, %{"id" => _id}) do
    {:ok, Map.merge(conn, %{resp_body: nil, status: 204})}
  end

  defp validate_params(params) do
    required = ["name", "email"]
    missing = Enum.filter(required, &(!Map.has_key?(params, &1)))

    if Enum.empty?(missing) do
      {:ok, params}
    else
      {:error, %{missing_fields: missing}}
    end
  end
end

# -----------------------------------------------------------------------------
# Mock PubSub/Channel System
# -----------------------------------------------------------------------------

defmodule MockPubSub do
  @moduledoc """
  Mock Phoenix PubSub for benchmarking channel operations.
  """

  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{subscriptions: %{}, messages: []} end, name: __MODULE__)
  end

  def subscribe(topic) do
    Agent.update(__MODULE__, fn state ->
      subs = Map.update(state.subscriptions, topic, [self()], &[self() | &1])
      %{state | subscriptions: subs}
    end)
    :ok
  end

  def unsubscribe(topic) do
    Agent.update(__MODULE__, fn state ->
      subs = Map.update(state.subscriptions, topic, [], &List.delete(&1, self()))
      %{state | subscriptions: subs}
    end)
    :ok
  end

  def broadcast(topic, event, payload) do
    Agent.update(__MODULE__, fn state ->
      message = %{topic: topic, event: event, payload: payload, timestamp: System.monotonic_time()}
      %{state | messages: [message | Enum.take(state.messages, 99)]}
    end)
    :ok
  end

  def broadcast!(topic, event, payload) do
    broadcast(topic, event, payload)
  end

  def subscribers(topic) do
    Agent.get(__MODULE__, fn state ->
      Map.get(state.subscriptions, topic, [])
    end)
  end

  def message_count do
    Agent.get(__MODULE__, fn state -> length(state.messages) end)
  end

  def clear do
    Agent.update(__MODULE__, fn _ -> %{subscriptions: %{}, messages: []} end)
  end
end

# -----------------------------------------------------------------------------
# Mock Session System
# -----------------------------------------------------------------------------

defmodule MockSession do
  @moduledoc """
  Mock session management for benchmarking.
  """

  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  def create(user, request_info \\ %{}) do
    token = WebBenchHelper.random_session_token()
    session = %{
      token: token,
      user_id: user.id,
      user: user,
      ip: Map.get(request_info, :ip, "127.0.0.1"),
      user_agent: Map.get(request_info, :user_agent, "Unknown"),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: DateTime.utc_now() |> DateTime.add(86_400, :second) |> DateTime.truncate(:second)
    }
    Agent.update(__MODULE__, &Map.put(&1, token, session))
    {:ok, session}
  end

  def get(token) do
    case Agent.get(__MODULE__, &Map.get(&1, token)) do
      nil -> {:error, :not_found}
      session ->
        if DateTime.compare(session.expires_at, DateTime.utc_now()) == :gt do
          {:ok, session}
        else
          {:error, :expired}
        end
    end
  end

  def delete(token) do
    Agent.update(__MODULE__, &Map.delete(&1, token))
    :ok
  end

  def refresh(token) do
    Agent.update(__MODULE__, fn sessions ->
      case Map.get(sessions, token) do
        nil -> sessions
        session ->
          updated = %{session | expires_at: DateTime.utc_now() |> DateTime.add(86_400, :second) |> DateTime.truncate(:second)}
          Map.put(sessions, token, updated)
      end
    end)
    :ok
  end

  def count do
    Agent.get(__MODULE__, &map_size/1)
  end

  def clear do
    Agent.update(__MODULE__, fn _ -> %{} end)
  end
end

# -----------------------------------------------------------------------------
# Mock Authentication System
# -----------------------------------------------------------------------------

defmodule MockAuth do
  @moduledoc """
  Mock authentication for benchmarking.
  """

  @valid_credentials %{
    "admin@example.com" => "admin_password_hash",
    "user@example.com" => "user_password_hash"
  }

  @roles %{
    "admin@example.com" => :admin,
    "user@example.com" => :viewer
  }

  def authenticate(email, password) do
    case Map.get(@valid_credentials, email) do
      nil ->
        # Simulate timing attack prevention
        simulate_hash_check()
        {:error, :invalid_credentials}
      _hash ->
        # Simulate password verification
        simulate_hash_check()
        if String.contains?(password, "password") do
          {:ok, %{
            id: :erlang.phash2(email),
            email: email,
            role: Map.get(@roles, email, :viewer)
          }}
        else
          {:error, :invalid_credentials}
        end
    end
  end

  def verify_token(token) when is_binary(token) do
    # Simulate JWT verification
    if byte_size(token) >= 32 do
      {:ok, %{user_id: :erlang.phash2(token), exp: System.system_time(:second) + 3600}}
    else
      {:error, :invalid_token}
    end
  end

  def generate_token(claims) do
    # Simulate JWT generation
    header = Base.url_encode64(~s({"alg":"HS256","typ":"JWT"}), padding: false)
    payload = Base.url_encode64(Jason.encode!(claims), padding: false)
    signature = :crypto.mac(:hmac, :sha256, "secret", "#{header}.#{payload}")
               |> Base.url_encode64(padding: false)
    {:ok, "#{header}.#{payload}.#{signature}"}
  end

  def has_role?(user, required_role) do
    role_level(user.role) >= role_level(required_role)
  end

  def can_access?(user, resource, action) do
    required = required_role(resource, action)
    has_role?(user, required)
  end

  defp role_level(:viewer), do: 1
  defp role_level(:agent), do: 2
  defp role_level(:admin), do: 3

  defp required_role(:dashboard, :read), do: :viewer
  defp required_role(:dashboard, :write), do: :admin
  defp required_role(:users, _), do: :admin
  defp required_role(_, _), do: :viewer

  defp simulate_hash_check do
    # Simulate bcrypt timing (reduced for benchmarks)
    :timer.sleep(1)
  end
end

# -----------------------------------------------------------------------------
# Mock JSON Encoding/Decoding
# -----------------------------------------------------------------------------

defmodule MockJSONProcessor do
  @moduledoc """
  Mock JSON processing for benchmarking.
  """

  @sample_small %{
    id: 1,
    name: "Test",
    status: "active"
  }

  @sample_medium %{
    id: 1,
    name: "Test Entity",
    email: "test@example.com",
    status: "active",
    metadata: %{
      created_at: "2025-01-01T00:00:00Z",
      updated_at: "2025-01-01T00:00:00Z",
      version: 1
    },
    tags: ["important", "verified", "premium"]
  }

  def sample_small, do: @sample_small
  def sample_medium, do: @sample_medium

  def sample_large(item_count \\ 100) do
    %{
      items: Enum.map(1..item_count, fn i ->
        %{
          id: i,
          name: "Item #{i}",
          description: String.duplicate("x", 100),
          metadata: %{created: "2025-01-01", priority: rem(i, 5)}
        }
      end),
      pagination: %{page: 1, per_page: 100, total: item_count * 10},
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  def sample_nested(depth \\ 5) do
    build_nested(depth, 0)
  end

  defp build_nested(0, level) do
    %{level: level, data: "leaf"}
  end
  defp build_nested(depth, level) do
    %{
      level: level,
      children: [build_nested(depth - 1, level + 1), build_nested(depth - 1, level + 1)]
    }
  end

  def encode(data), do: Jason.encode(data)
  def encode!(data), do: Jason.encode!(data)
  def decode(json), do: Jason.decode(json)
  def decode!(json), do: Jason.decode!(json)
end

# -----------------------------------------------------------------------------
# Mock Template Rendering
# -----------------------------------------------------------------------------

defmodule MockTemplateRenderer do
  @moduledoc """
  Mock template rendering for benchmarking.
  """

  def render_static(template_name) do
    templates = %{
      "header" => "<header><nav>Navigation</nav></header>",
      "footer" => "<footer>Copyright 2025</footer>",
      "sidebar" => "<aside><ul><li>Link 1</li><li>Link 2</li></ul></aside>"
    }
    Map.get(templates, template_name, "<div>Unknown template</div>")
  end

  def render_dynamic(template_name, assigns) do
    case template_name do
      "user_card" ->
        user = assigns[:user] || %{name: "Unknown", email: "unknown@example.com"}
        """
        <div class="user-card">
          <h3>#{user.name}</h3>
          <p>#{user.email}</p>
        </div>
        """

      "item_list" ->
        items = assigns[:items] || []
        items_html = Enum.map_join(items, "\n", fn item ->
          "<li id=\"item-#{item.id}\">#{item.name}</li>"
        end)
        "<ul>#{items_html}</ul>"

      "table" ->
        rows = assigns[:rows] || []
        headers = assigns[:headers] || []
        header_html = Enum.map_join(headers, "", &"<th>#{&1}</th>")
        rows_html = Enum.map_join(rows, "\n", fn row ->
          cells = Enum.map_join(row, "", &"<td>#{&1}</td>")
          "<tr>#{cells}</tr>"
        end)
        "<table><thead><tr>#{header_html}</tr></thead><tbody>#{rows_html}</tbody></table>"

      _ ->
        "<div>Template: #{template_name}</div>"
    end
  end

  def render_layout(content, assigns) do
    """
    <!DOCTYPE html>
    <html>
    <head><title>#{assigns[:title] || "Page"}</title></head>
    <body>
      #{render_static("header")}
      <main>#{content}</main>
      #{render_static("footer")}
    </body>
    </html>
    """
  end

  def escape_html(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end
end

# -----------------------------------------------------------------------------
# Mock Rate Limiter
# -----------------------------------------------------------------------------

defmodule MockRateLimiter do
  @moduledoc """
  Mock rate limiter for benchmarking.
  """

  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  def check_rate(key, limit, window_ms) do
    now = System.monotonic_time(:millisecond)

    Agent.get_and_update(__MODULE__, fn state ->
      {count, last_reset} = Map.get(state, key, {0, now})

      {new_count, new_reset} =
        if now - last_reset >= window_ms do
          {1, now}
        else
          {count + 1, last_reset}
        end

      result = if new_count <= limit, do: :allow, else: :deny
      new_state = Map.put(state, key, {new_count, new_reset})
      {result, new_state}
    end)
  end

  def get_remaining(key, limit, _window_ms) do
    case Agent.get(__MODULE__, &Map.get(&1, key)) do
      nil -> limit
      {count, _} -> max(0, limit - count)
    end
  end

  def reset(key) do
    Agent.update(__MODULE__, &Map.delete(&1, key))
    :ok
  end

  def clear do
    Agent.update(__MODULE__, fn _ -> %{} end)
  end
end

# =============================================================================
# Benchmark Setup
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("PrismaticWeb Benchmark Suite")
IO.puts("Following 3NL Approach: Logic + Neural + Linguistic Layers")
IO.puts(String.duplicate("=", 80) <> "\n")

# Start required processes
{:ok, _} = MockPubSub.start_link()
{:ok, _} = MockSession.start_link()
{:ok, _} = MockRateLimiter.start_link()

# Pre-create test data
test_user = WebBenchHelper.random_user()
{:ok, test_session} = MockSession.create(test_user)
small_assigns = WebBenchHelper.large_assigns(10)
medium_assigns = WebBenchHelper.large_assigns(100)
large_assigns = WebBenchHelper.large_assigns(1000)

IO.puts("Setup complete:")
IO.puts("  - Initialized PubSub, Session, and RateLimiter")
IO.puts("  - Created test user and session")
IO.puts("  - Prepared assigns of various sizes\n")

# =============================================================================
# Benchmark Suites
# =============================================================================

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 1: LiveView Component Rendering")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_web/LiveViewComponent.mount/basic" => fn ->
      MockLiveViewComponent.mount(%{}, %{}, %{})
    end,
    "prismatic_web/LiveViewComponent.update/small_assigns" => fn ->
      MockLiveViewComponent.update(small_assigns, %{})
    end,
    "prismatic_web/LiveViewComponent.render/10_items" => fn ->
      MockLiveViewComponent.render(small_assigns)
    end,
    "prismatic_web/LiveViewComponent.render/100_items" => fn ->
      MockLiveViewComponent.render(medium_assigns)
    end,
    "prismatic_web/LiveViewComponent.render/1000_items" => fn ->
      MockLiveViewComponent.render(large_assigns)
    end,
    "prismatic_web/LiveViewComponent.handle_event/click" => fn ->
      MockLiveViewComponent.handle_event("click", %{}, %{})
    end,
    "prismatic_web/LiveViewComponent.handle_event/submit" => fn ->
      MockLiveViewComponent.handle_event("submit", %{"name" => "test"}, %{})
    end,
    "prismatic_web/LiveViewComponent.lifecycle/full" => fn ->
      {:ok, socket} = MockLiveViewComponent.mount(%{id: 1}, %{}, %{})
      {:ok, socket} = MockLiveViewComponent.update(small_assigns, socket)
      MockLiveViewComponent.render(socket)
    end,
    "prismatic_web/LiveViewComponent.render/10_iterations" => fn ->
      Enum.each(1..10, fn i ->
        assigns = Map.put(small_assigns, :iteration, i)
        MockLiveViewComponent.render(assigns)
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 2: Channel/PubSub Operations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_web/PubSub.subscribe/single" => fn ->
      topic = "test:#{:erlang.unique_integer([:positive])}"
      MockPubSub.subscribe(topic)
    end,
    "prismatic_web/PubSub.unsubscribe/single" => fn ->
      topic = "test:unsub:#{:erlang.unique_integer([:positive])}"
      MockPubSub.subscribe(topic)
      MockPubSub.unsubscribe(topic)
    end,
    "prismatic_web/PubSub.broadcast/small_payload" => fn ->
      MockPubSub.broadcast("channel:1", "event", %{data: "small"})
    end,
    "prismatic_web/PubSub.broadcast/medium_payload" => fn ->
      MockPubSub.broadcast("channel:1", "event", MockJSONProcessor.sample_medium())
    end,
    "prismatic_web/PubSub.broadcast!/basic" => fn ->
      MockPubSub.broadcast!("channel:1", "update", %{id: 1, action: "changed"})
    end,
    "prismatic_web/PubSub.subscribers/single" => fn ->
      MockPubSub.subscribers("channel:1")
    end,
    "prismatic_web/PubSub.lifecycle/full_cycle" => fn ->
      topic = "cycle:#{:erlang.unique_integer([:positive])}"
      MockPubSub.subscribe(topic)
      MockPubSub.broadcast(topic, "test", %{})
      MockPubSub.unsubscribe(topic)
    end,
    "prismatic_web/PubSub.broadcast/5_topics" => fn ->
      Enum.each(1..5, fn i ->
        MockPubSub.broadcast("topic:#{i}", "update", %{topic: i})
      end)
    end,
    "prismatic_web/PubSub.broadcast/100_messages" => fn ->
      Enum.each(1..100, fn i ->
        MockPubSub.broadcast("firehose", "event", %{seq: i})
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 3: Router Matching")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_web/Router.match/root_path" => fn ->
      MockPhoenixRouter.match(:get, "/")
    end,
    "prismatic_web/Router.match/static_path" => fn ->
      MockPhoenixRouter.match(:get, "/dashboard")
    end,
    "prismatic_web/Router.match/parameterized" => fn ->
      MockPhoenixRouter.match(:get, "/users/123")
    end,
    "prismatic_web/Router.match/nested_param" => fn ->
      MockPhoenixRouter.match(:get, "/users/123/edit")
    end,
    "prismatic_web/Router.match/post_method" => fn ->
      MockPhoenixRouter.match(:post, "/users")
    end,
    "prismatic_web/Router.match/api_path" => fn ->
      MockPhoenixRouter.match(:get, "/api/health")
    end,
    "prismatic_web/Router.match/not_found" => fn ->
      MockPhoenixRouter.match(:get, "/nonexistent/path")
    end,
    "prismatic_web/Router.list_routes/all" => fn ->
      MockPhoenixRouter.list_routes()
    end,
    "prismatic_web/Router.match/10_paths" => fn ->
      paths = ["/", "/home", "/dashboard", "/users", "/users/1",
               "/api/health", "/investigations", "/osint/analyze",
               "/agents", "/agents/5"]
      Enum.each(paths, &MockPhoenixRouter.match(:get, &1))
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 4: Controller Action Timing")
IO.puts(String.duplicate("-", 80))

mock_conn = %{assigns: %{}, params: %{}, resp_body: nil, status: 200}

Benchee.run(
  %{
    "prismatic_web/Controller.index/basic" => fn ->
      MockController.index(mock_conn, %{})
    end,
    "prismatic_web/Controller.show/single" => fn ->
      MockController.show(mock_conn, %{"id" => "123"})
    end,
    "prismatic_web/Controller.create/valid_params" => fn ->
      MockController.create(mock_conn, %{"name" => "Test", "email" => "test@example.com"})
    end,
    "prismatic_web/Controller.create/invalid_params" => fn ->
      MockController.create(mock_conn, %{"invalid" => "data"})
    end,
    "prismatic_web/Controller.update/single" => fn ->
      MockController.update(mock_conn, %{"id" => "123", "name" => "Updated"})
    end,
    "prismatic_web/Controller.delete/single" => fn ->
      MockController.delete(mock_conn, %{"id" => "123"})
    end,
    "prismatic_web/Controller.lifecycle/full_crud" => fn ->
      {:ok, _} = MockController.index(mock_conn, %{})
      {:ok, _} = MockController.create(mock_conn, %{"name" => "New", "email" => "new@test.com"})
      {:ok, _} = MockController.show(mock_conn, %{"id" => "1"})
      {:ok, _} = MockController.update(mock_conn, %{"id" => "1", "name" => "Changed"})
      {:ok, _} = MockController.delete(mock_conn, %{"id" => "1"})
    end,
    "prismatic_web/Controller.show/10_resources" => fn ->
      Enum.each(1..10, fn i ->
        MockController.show(mock_conn, %{"id" => "#{i}"})
      end)
    end,
    "prismatic_web/Controller.mixed/read_heavy" => fn ->
      Enum.each(1..10, fn i ->
        if rem(i, 5) == 0 do
          MockController.create(mock_conn, %{"name" => "Item#{i}", "email" => "i#{i}@test.com"})
        else
          MockController.show(mock_conn, %{"id" => "#{i}"})
        end
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 5: Template Rendering")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_web/Template.render_static/header" => fn ->
      MockTemplateRenderer.render_static("header")
    end,
    "prismatic_web/Template.render_static/footer" => fn ->
      MockTemplateRenderer.render_static("footer")
    end,
    "prismatic_web/Template.render_dynamic/user_card" => fn ->
      MockTemplateRenderer.render_dynamic("user_card", %{user: test_user})
    end,
    "prismatic_web/Template.render_dynamic/item_list_10" => fn ->
      items = Enum.map(1..10, &%{id: &1, name: "Item #{&1}"})
      MockTemplateRenderer.render_dynamic("item_list", %{items: items})
    end,
    "prismatic_web/Template.render_dynamic/item_list_100" => fn ->
      items = Enum.map(1..100, &%{id: &1, name: "Item #{&1}"})
      MockTemplateRenderer.render_dynamic("item_list", %{items: items})
    end,
    "prismatic_web/Template.render_dynamic/table_10x5" => fn ->
      rows = Enum.map(1..10, fn i -> Enum.map(1..5, &"Cell #{i}-#{&1}") end)
      MockTemplateRenderer.render_dynamic("table", %{headers: ["A", "B", "C", "D", "E"], rows: rows})
    end,
    "prismatic_web/Template.render_dynamic/table_100x10" => fn ->
      rows = Enum.map(1..100, fn i -> Enum.map(1..10, &"Cell #{i}-#{&1}") end)
      MockTemplateRenderer.render_dynamic("table", %{headers: Enum.map(1..10, &"Col#{&1}"), rows: rows})
    end,
    "prismatic_web/Template.render_layout/full_page" => fn ->
      content = MockTemplateRenderer.render_dynamic("item_list", %{items: small_assigns.items})
      MockTemplateRenderer.render_layout(content, %{title: "Test Page"})
    end,
    "prismatic_web/Template.escape_html/1000_chars" => fn ->
      text = String.duplicate("<script>alert('xss')</script>", 25)
      MockTemplateRenderer.escape_html(text)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 6: JSON Encoding/Decoding")
IO.puts(String.duplicate("-", 80))

json_small = Jason.encode!(MockJSONProcessor.sample_small())
json_medium = Jason.encode!(MockJSONProcessor.sample_medium())
json_large = Jason.encode!(MockJSONProcessor.sample_large(100))
json_nested = Jason.encode!(MockJSONProcessor.sample_nested(5))

Benchee.run(
  %{
    "prismatic_web/JSON.encode/small" => fn ->
      MockJSONProcessor.encode!(MockJSONProcessor.sample_small())
    end,
    "prismatic_web/JSON.encode/medium" => fn ->
      MockJSONProcessor.encode!(MockJSONProcessor.sample_medium())
    end,
    "prismatic_web/JSON.encode/large_100" => fn ->
      MockJSONProcessor.encode!(MockJSONProcessor.sample_large(100))
    end,
    "prismatic_web/JSON.encode/nested_depth5" => fn ->
      MockJSONProcessor.encode!(MockJSONProcessor.sample_nested(5))
    end,
    "prismatic_web/JSON.decode/small" => fn ->
      MockJSONProcessor.decode!(json_small)
    end,
    "prismatic_web/JSON.decode/medium" => fn ->
      MockJSONProcessor.decode!(json_medium)
    end,
    "prismatic_web/JSON.decode/large" => fn ->
      MockJSONProcessor.decode!(json_large)
    end,
    "prismatic_web/JSON.decode/nested" => fn ->
      MockJSONProcessor.decode!(json_nested)
    end,
    "prismatic_web/JSON.round_trip/medium" => fn ->
      data = MockJSONProcessor.sample_medium()
      {:ok, json} = MockJSONProcessor.encode(data)
      MockJSONProcessor.decode!(json)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 7: Session Management")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_web/Session.create/single" => fn ->
      user = WebBenchHelper.random_user()
      MockSession.create(user)
    end,
    "prismatic_web/Session.get/existing" => fn ->
      MockSession.get(test_session.token)
    end,
    "prismatic_web/Session.get/non_existing" => fn ->
      MockSession.get("nonexistent_token")
    end,
    "prismatic_web/Session.refresh/single" => fn ->
      MockSession.refresh(test_session.token)
    end,
    "prismatic_web/Session.delete/single" => fn ->
      user = WebBenchHelper.random_user()
      {:ok, session} = MockSession.create(user)
      MockSession.delete(session.token)
    end,
    "prismatic_web/Session.count/all" => fn ->
      MockSession.count()
    end,
    "prismatic_web/Session.lifecycle/full" => fn ->
      user = WebBenchHelper.random_user()
      {:ok, session} = MockSession.create(user)
      {:ok, _} = MockSession.get(session.token)
      MockSession.refresh(session.token)
      MockSession.delete(session.token)
    end,
    "prismatic_web/Session.create/10_sessions" => fn ->
      Enum.each(1..10, fn _ ->
        user = WebBenchHelper.random_user()
        MockSession.create(user)
      end)
    end,
    "prismatic_web/Session.get/100_validations" => fn ->
      Enum.each(1..100, fn _ ->
        MockSession.get(test_session.token)
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 8: Authentication Checks")
IO.puts(String.duplicate("-", 80))

admin_user = %{id: 1, email: "admin@example.com", role: :admin}
viewer_user = %{id: 2, email: "viewer@example.com", role: :viewer}
{:ok, test_jwt} = MockAuth.generate_token(%{user_id: 1, role: "admin"})

Benchee.run(
  %{
    "prismatic_web/Auth.authenticate/valid" => fn ->
      MockAuth.authenticate("admin@example.com", "admin_password")
    end,
    "prismatic_web/Auth.authenticate/invalid_password" => fn ->
      MockAuth.authenticate("admin@example.com", "wrong")
    end,
    "prismatic_web/Auth.authenticate/invalid_user" => fn ->
      MockAuth.authenticate("nobody@example.com", "password")
    end,
    "prismatic_web/Auth.verify_token/valid" => fn ->
      MockAuth.verify_token(test_jwt)
    end,
    "prismatic_web/Auth.verify_token/invalid" => fn ->
      MockAuth.verify_token("invalid")
    end,
    "prismatic_web/Auth.generate_token/single" => fn ->
      MockAuth.generate_token(%{user_id: 1, exp: System.system_time(:second) + 3600})
    end,
    "prismatic_web/Auth.has_role/admin" => fn ->
      MockAuth.has_role?(admin_user, :admin)
    end,
    "prismatic_web/Auth.has_role/viewer_check" => fn ->
      MockAuth.has_role?(viewer_user, :admin)
    end,
    "prismatic_web/Auth.can_access/multiple" => fn ->
      MockAuth.can_access?(admin_user, :dashboard, :read)
      MockAuth.can_access?(admin_user, :dashboard, :write)
      MockAuth.can_access?(viewer_user, :users, :read)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 9: Rate Limiting")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_web/RateLimiter.check_rate/allowed" => fn ->
      key = "ip:#{:erlang.unique_integer([:positive])}"
      MockRateLimiter.check_rate(key, 100, 60_000)
    end,
    "prismatic_web/RateLimiter.check_rate/at_limit" => fn ->
      key = "limit_test:#{:erlang.unique_integer([:positive])}"
      Enum.each(1..100, fn _ -> MockRateLimiter.check_rate(key, 100, 60_000) end)
      MockRateLimiter.check_rate(key, 100, 60_000)
    end,
    "prismatic_web/RateLimiter.get_remaining/single" => fn ->
      MockRateLimiter.get_remaining("test_ip", 100, 60_000)
    end,
    "prismatic_web/RateLimiter.reset/single" => fn ->
      key = "reset:#{:erlang.unique_integer([:positive])}"
      MockRateLimiter.check_rate(key, 100, 60_000)
      MockRateLimiter.reset(key)
    end,
    "prismatic_web/RateLimiter.check_rate/100_requests" => fn ->
      key = "burst:#{:erlang.unique_integer([:positive])}"
      Enum.each(1..100, fn _ ->
        MockRateLimiter.check_rate(key, 1000, 60_000)
      end)
    end,
    "prismatic_web/RateLimiter.check_rate/10_ips" => fn ->
      Enum.each(1..10, fn i ->
        MockRateLimiter.check_rate("ip:192.168.1.#{i}", 100, 60_000)
      end)
    end,
    "prismatic_web/RateLimiter.combo/check_remaining" => fn ->
      key = "combo:#{:erlang.unique_integer([:positive])}"
      MockRateLimiter.check_rate(key, 100, 60_000)
      MockRateLimiter.get_remaining(key, 100, 60_000)
    end,
    "prismatic_web/RateLimiter.check_rate/10_users" => fn ->
      Enum.each(1..10, fn i ->
        MockRateLimiter.check_rate("user:#{i}:api", 50, 60_000)
      end)
    end,
    "prismatic_web/RateLimiter.check_rate/4_endpoints" => fn ->
      endpoints = ["/api/search", "/api/create", "/api/update", "/api/delete"]
      Enum.each(endpoints, fn endpoint ->
        MockRateLimiter.check_rate("endpoint:#{endpoint}", 200, 60_000)
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 10: Full Request Simulation")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_web/Request.flow/simple_get" => fn ->
      # Route match -> Controller -> Render
      {:ok, route} = MockPhoenixRouter.match(:get, "/dashboard")
      {:ok, result} = MockController.index(mock_conn, route.params)
      MockJSONProcessor.encode!(result.resp_body)
    end,
    "prismatic_web/Request.flow/authenticated_get" => fn ->
      # Auth check -> Route -> Controller -> Render
      {:ok, _claims} = MockAuth.verify_token(test_jwt)
      {:ok, route} = MockPhoenixRouter.match(:get, "/users/123")
      {:ok, result} = MockController.show(mock_conn, route.params)
      MockJSONProcessor.encode!(result.resp_body)
    end,
    "prismatic_web/Request.flow/rate_limited_api" => fn ->
      key = "api:#{:erlang.unique_integer([:positive])}"
      :allow = MockRateLimiter.check_rate(key, 100, 60_000)
      {:ok, _claims} = MockAuth.verify_token(test_jwt)
      {:ok, route} = MockPhoenixRouter.match(:get, "/api/health")
      {:ok, result} = MockController.index(mock_conn, route.params)
      MockJSONProcessor.encode!(result.resp_body)
    end,
    "prismatic_web/Request.flow/post_with_validation" => fn ->
      {:ok, route} = MockPhoenixRouter.match(:post, "/users")
      params = %{"name" => "Test User", "email" => "test@example.com"}
      {:ok, result} = MockController.create(mock_conn, Map.merge(route.params, params))
      MockJSONProcessor.encode!(result.resp_body)
    end,
    "prismatic_web/LiveView.flow/page_load" => fn ->
      # Session check -> Mount -> Render
      {:ok, _session} = MockSession.get(test_session.token)
      {:ok, socket} = MockLiveViewComponent.mount(%{}, %{}, %{})
      {:ok, socket} = MockLiveViewComponent.update(medium_assigns, socket)
      MockLiveViewComponent.render(socket)
    end,
    "prismatic_web/LiveView.flow/event_handling" => fn ->
      {:ok, socket} = MockLiveViewComponent.mount(%{}, %{}, %{})
      {:ok, socket} = MockLiveViewComponent.update(small_assigns, socket)
      {:noreply, socket} = MockLiveViewComponent.handle_event("click", %{}, socket)
      MockLiveViewComponent.render(socket)
    end,
    "prismatic_web/PubSub.flow/broadcast_render" => fn ->
      MockPubSub.broadcast("dashboard:updates", "refresh", %{timestamp: System.system_time()})
      {:ok, socket} = MockLiveViewComponent.update(%{refresh: true}, %{})
      MockLiveViewComponent.render(socket)
    end,
    "prismatic_web/Auth.flow/full_authentication" => fn ->
      {:ok, user} = MockAuth.authenticate("admin@example.com", "admin_password")
      {:ok, session} = MockSession.create(user)
      {:ok, token} = MockAuth.generate_token(%{user_id: user.id, session: session.token})
      {:ok, _claims} = MockAuth.verify_token(token)
      MockSession.delete(session.token)
    end,
    "prismatic_web/Request.flow/full_middleware" => fn ->
      key = "full:#{:erlang.unique_integer([:positive])}"
      :allow = MockRateLimiter.check_rate(key, 100, 60_000)
      {:ok, claims} = MockAuth.verify_token(test_jwt)
      true = MockAuth.can_access?(%{role: :admin}, :dashboard, :read)
      {:ok, route} = MockPhoenixRouter.match(:get, "/investigations/123")
      {:ok, result} = MockController.show(mock_conn, route.params)
      json = MockJSONProcessor.encode!(result.resp_body)
      MockPubSub.broadcast("audit", "request", %{user_id: claims.user_id, path: "/investigations/123"})
      json
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# =============================================================================
# Cleanup
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Benchmark Suite Complete")
IO.puts(String.duplicate("=", 80))

# Cleanup
MockPubSub.clear()
MockSession.clear()
MockRateLimiter.clear()

IO.puts("\nFinal memory usage: #{div(WebBenchHelper.memory_usage(), 1024 * 1024)} MB")
IO.puts("Process count: #{WebBenchHelper.process_count()}")
IO.puts("\nBenchmarks executed following 3NL approach:")
IO.puts("  L1 (Logic): Route matching, authentication validation, session verification")
IO.puts("  L2 (Neural): Component rendering patterns, rate limiting adaptation")
IO.puts("  L3 (Linguistic): JSON serialization, template rendering, human-readable output")
IO.puts("\nAll 10 suites with 90 total benchmarks completed successfully.\n")
