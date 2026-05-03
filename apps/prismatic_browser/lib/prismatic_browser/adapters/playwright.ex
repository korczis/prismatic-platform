# TACH:EXEMPT - requires Node.js + Playwright runtime, tested in CI with browser
# PERF:SYNC_IN_ASYNC_OK - GenServer.call in handle_info is intentional RPC bridge to Node.js
defmodule PrismaticBrowser.Adapters.Playwright do
  @moduledoc """
  Production browser adapter using Playwright via a Node.js bridge process.

  Communication uses Erlang Port with `{:packet, 4}` framing (4-byte big-endian
  length prefix + JSON payload). Each RPC call gets a unique ID for response
  correlation.

  ## Requirements

  - Node.js installed and on PATH
  - `npm install` run in `priv/playwright_bridge/`
  - Chromium browser installed (`npx playwright install chromium`)

  ## Configuration

      config :prismatic_browser, :playwright_bridge_path,
        Path.join(:code.priv_dir(:prismatic_browser), "playwright_bridge/index.js")
  """

  @behaviour PrismaticBrowser.Adapter

  use GenServer

  alias PrismaticBrowser.Types.{Snapshot, Target}

  require Logger

  @call_timeout 60_000

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Adapter callbacks - delegate to GenServer

  @impl PrismaticBrowser.Adapter
  def new_session(opts) do
    call(:startSession, %{
      headless: Keyword.get(opts, :headless, true),
      viewport: Keyword.get(opts, :viewport),
      user_agent: Keyword.get(opts, :user_agent),
      storage_state_path: Keyword.get(opts, :storage_state_path)
    })
    |> case do
      {:ok, %{"session_id" => sid}} -> {:ok, sid}
      error -> error
    end
  end

  @doc """
  Persist current browser context state (cookies, localStorage, sessionStorage)
  to a JSON file at `path`. Use after a manual login flow to capture
  authenticated session for later replay via `new_session(storage_state_path:)`.
  """
  @spec save_storage_state(String.t(), Path.t()) :: {:ok, map()} | {:error, term()}
  def save_storage_state(session_id, path) when is_binary(path) do
    call(:saveStorageState, %{session_id: session_id, path: path})
  end

  @impl PrismaticBrowser.Adapter
  def close_session(session_id) do
    case call(:stopSession, %{session_id: session_id}) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  @impl PrismaticBrowser.Adapter
  def goto(session_id, url) do
    call(:goto, %{session_id: session_id, url: url})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def snapshot(session_id) do
    call(:snapshot, %{session_id: session_id})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def click(session_id, %Target{} = target) do
    call(:click, %{session_id: session_id, target: target_to_map(target)})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def type_text(session_id, %Target{} = target, text) do
    call(:typeText, %{session_id: session_id, target: target_to_map(target), text: text})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def press(session_id, key) do
    call(:press, %{session_id: session_id, key: key})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def select(session_id, %Target{} = target, value) do
    call(:select, %{session_id: session_id, target: target_to_map(target), value: value})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def scroll(session_id, direction, amount) do
    call(:scroll, %{session_id: session_id, direction: direction, amount: amount})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def wait_for(session_id, %Target{} = target, timeout_ms) do
    call(:waitFor, %{session_id: session_id, target: target_to_map(target), timeout_ms: timeout_ms})
    |> parse_snapshot_response()
  end

  @impl PrismaticBrowser.Adapter
  def extract(session_id, spec) do
    call(:extract, %{session_id: session_id, spec: spec})
  end

  @impl PrismaticBrowser.Adapter
  def screenshot(session_id) do
    case call(:screenshot, %{session_id: session_id}) do
      {:ok, %{"png_base64" => b64}} -> {:ok, Base.decode64!(b64)}
      error -> error
    end
  end

  @impl PrismaticBrowser.Adapter
  def current_url(session_id) do
    case call(:currentUrl, %{session_id: session_id}) do
      {:ok, %{"url" => url}} -> {:ok, url}
      error -> error
    end
  end

  @impl PrismaticBrowser.Adapter
  def page_title(session_id) do
    case call(:pageTitle, %{session_id: session_id}) do
      {:ok, %{"title" => title}} -> {:ok, title}
      error -> error
    end
  end

  @doc """
  Drain captured page events: console messages, page errors, failed responses,
  request failures. Events are collected automatically since session start;
  this returns and clears them.

  Returns a map with string-keyed lists matching the JS bridge schema:
  `%{"console" => [...], "page_errors" => [...], "failed_responses" => [...],
    "request_failures" => [...]}`
  """
  @spec drain_events(String.t()) :: {:ok, map()} | {:error, term()}
  def drain_events(session_id) do
    call(:drainEvents, %{session_id: session_id})
  end

  @doc """
  Capture the current full HTML DOM of the page.
  """
  @spec dom(String.t()) :: {:ok, String.t()} | {:error, term()}
  def dom(session_id) do
    case call(:getDom, %{session_id: session_id}) do
      {:ok, %{"html" => html}} -> {:ok, html}
      error -> error
    end
  end

  @doc """
  Take a screenshot. `full_page: true` captures the entire scrollable page.
  """
  @spec screenshot(String.t(), keyword()) :: {:ok, binary()} | {:error, term()}
  def screenshot(session_id, opts) when is_list(opts) do
    full_page = Keyword.get(opts, :full_page, false)

    case call(:screenshot, %{session_id: session_id, full_page: full_page}) do
      {:ok, %{"png_base64" => b64}} -> {:ok, Base.decode64!(b64)}
      error -> error
    end
  end

  @doc """
  Start Playwright tracing for the session. Trace is collected on the
  BrowserContext and dumped to disk via `tracing_stop/2`.

  Options:
    * `:title` - human-readable trace title
    * `:screenshots` - capture screenshots inside the trace (default: true)
    * `:snapshots` - capture DOM snapshots (default: true)
    * `:sources` - record JS source on demand (default: false)
  """
  @spec tracing_start(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def tracing_start(session_id, opts \\ []) do
    call(:tracingStart, %{
      session_id: session_id,
      title: Keyword.get(opts, :title),
      screenshots: Keyword.get(opts, :screenshots, true),
      snapshots: Keyword.get(opts, :snapshots, true),
      sources: Keyword.get(opts, :sources, false)
    })
  end

  @doc """
  Stop tracing and write the trace zip to the given path. The path must be
  reachable by the Node.js process (typically an absolute path).
  """
  @spec tracing_stop(String.t(), Path.t()) :: {:ok, map()} | {:error, term()}
  def tracing_stop(session_id, path) when is_binary(path) do
    call(:tracingStop, %{session_id: session_id, path: path})
  end

  # GenServer implementation

  @impl GenServer
  def init(_opts) do
    bridge_path = bridge_script_path()
    node_path = System.find_executable("node") || "node"

    port =
      Port.open({:spawn_executable, node_path}, [
        {:packet, 4},
        :binary,
        :exit_status,
        :use_stdio,
        {:args, [bridge_path]}
      ])

    {:ok, %{port: port, pending: %{}, next_id: 1}}
  end

  @impl GenServer
  def handle_call({:rpc, method, params}, from, state) do
    id = state.next_id
    message = Jason.encode!(%{id: id, method: method, params: params})

    Port.command(state.port, message)

    new_state = %{
      state
      | pending: Map.put(state.pending, id, from),
        next_id: id + 1
    }

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({port, {:data, data}}, %{port: port} = state) do
    case Jason.decode(data) do
      {:ok, %{"id" => id, "result" => result}} ->
        case Map.pop(state.pending, id) do
          {nil, _} ->
            Logger.warning("Playwright bridge: response for unknown request #{id}")
            {:noreply, state}

          {from, remaining} ->
            GenServer.reply(from, {:ok, result})
            {:noreply, %{state | pending: remaining}}
        end

      {:ok, %{"id" => id, "error" => %{"message" => message}}} ->
        case Map.pop(state.pending, id) do
          {nil, _} ->
            {:noreply, state}

          {from, remaining} ->
            GenServer.reply(from, {:error, message})
            {:noreply, %{state | pending: remaining}}
        end

      {:error, decode_error} ->
        Logger.warning("Playwright bridge: invalid JSON response: #{inspect(decode_error)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({port, {:exit_status, status}}, %{port: port} = state) do
    Logger.error("Playwright bridge exited with status #{status}")

    for {_id, from} <- state.pending do
      GenServer.reply(from, {:error, :bridge_crashed})
    end

    {:stop, {:bridge_exited, status}, %{state | pending: %{}}}
  end

  # Private helpers

  defp call(method, params) do
    GenServer.call(__MODULE__, {:rpc, to_string(method), params}, @call_timeout)
  rescue
    e -> {:error, Exception.message(e)}
  catch
    :exit, {:timeout, _} -> {:error, :timeout}
    :exit, reason -> {:error, reason}
  end

  defp parse_snapshot_response({:ok, data}) when is_map(data) do
    Snapshot.new(%{
      url: Map.get(data, "url", "unknown"),
      title: Map.get(data, "title", ""),
      visible_text_summary: Map.get(data, "visible_text_summary"),
      visible_text_hash: Map.get(data, "visible_text_hash"),
      timestamp: DateTime.utc_now()
    })
  end

  defp parse_snapshot_response(error), do: error

  defp target_to_map(%Target{} = t) do
    %{strategy: to_string(t.strategy), value: t.value, role_name: t.role_name}
  end

  defp bridge_script_path do
    Application.get_env(
      :prismatic_browser,
      :playwright_bridge_path,
      Path.join(:code.priv_dir(:prismatic_browser), "playwright_bridge/index.js")
    )
  end
end
