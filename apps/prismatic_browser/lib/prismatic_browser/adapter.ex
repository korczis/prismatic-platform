# TACH:EXEMPT - behaviour module tested via adapter implementations (69 tests total)
defmodule PrismaticBrowser.Adapter do
  @moduledoc """
  Behaviour for browser automation backends.

  Adapters implement the bridge between Elixir and a browser engine (Playwright,
  CDP, or a test double). The adapter is responsible for session lifecycle,
  action execution, and snapshot capture.

  ## Implementations

  - `PrismaticBrowser.Adapters.Playwright` - Production adapter using Playwright via Node.js bridge
  - `PrismaticBrowser.Adapters.Test` - Deterministic test adapter for unit/integration tests

  ## Security

  Adapters MUST NOT:
  - Execute arbitrary JavaScript from external input
  - Store credentials in session state
  - Allow navigation outside policy-approved domains (enforcement is in PolicyGuard,
    but adapters should not circumvent it)
  """

  alias PrismaticBrowser.Types.{Action, Snapshot, Target}

  @type session_ref :: reference() | pid() | port() | term()

  @doc """
  Start a new browser session.

  Options:
  - `:headless` - Run in headless mode (default: true)
  - `:timeout` - Default timeout in ms (default: 30_000)
  - `:viewport` - `{width, height}` tuple (default: {1280, 720})
  - `:user_agent` - Custom user agent string
  """
  @callback new_session(opts :: keyword()) :: {:ok, session_ref()} | {:error, term()}

  @doc """
  Close an existing browser session and release resources.
  """
  @callback close_session(session :: session_ref()) :: :ok | {:error, term()}

  @doc """
  Navigate to a URL.
  """
  @callback goto(session :: session_ref(), url :: String.t()) :: {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Take a snapshot of the current page state.
  """
  @callback snapshot(session :: session_ref()) :: {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Click an element identified by target.
  """
  @callback click(session :: session_ref(), target :: Target.t()) :: {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Type text into an element identified by target.
  """
  @callback type_text(session :: session_ref(), target :: Target.t(), text :: String.t()) ::
              {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Press a keyboard key.
  """
  @callback press(session :: session_ref(), key :: String.t()) :: {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Select a value in a dropdown/select element.
  """
  @callback select(session :: session_ref(), target :: Target.t(), value :: String.t()) ::
              {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Scroll the page in a direction.
  """
  @callback scroll(session :: session_ref(), direction :: :up | :down | :left | :right, amount :: integer()) ::
              {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Wait for a condition to be met.
  """
  @callback wait_for(session :: session_ref(), target :: Target.t(), timeout_ms :: non_neg_integer()) ::
              {:ok, Snapshot.t()} | {:error, term()}

  @doc """
  Extract structured data from the page.

  The extraction spec defines what to extract:
  - `:text` - visible text content
  - `:html` - inner HTML
  - `:attribute` - element attribute value
  - `:table` - table data as list of maps
  """
  @callback extract(session :: session_ref(), spec :: map()) :: {:ok, map()} | {:error, term()}

  @doc """
  Capture a screenshot as PNG binary.
  """
  @callback screenshot(session :: session_ref()) :: {:ok, binary()} | {:error, term()}

  @doc """
  Get the current page URL.
  """
  @callback current_url(session :: session_ref()) :: {:ok, String.t()} | {:error, term()}

  @doc """
  Get the current page title.
  """
  @callback page_title(session :: session_ref()) :: {:ok, String.t()} | {:error, term()}

  @doc """
  Execute a typed `BrowserAction` through the appropriate adapter callback.

  This is the primary dispatch function used by the session runtime.
  """
  @spec execute_action(module(), session_ref(), Action.t()) :: {:ok, Snapshot.t()} | {:ok, map()} | {:error, term()}
  def execute_action(adapter, session, %Action{type: type} = action) do
    case type do
      :goto ->
        adapter.goto(session, action.value)

      :click ->
        adapter.click(session, action.target)

      :type ->
        adapter.type_text(session, action.target, action.value)

      :press ->
        adapter.press(session, action.value)

      :select ->
        adapter.select(session, action.target, action.value)

      :scroll ->
        direction = if action.value in ["up", "left"], do: String.to_existing_atom(action.value), else: :down
        adapter.scroll(session, direction, 300)

      :wait_for ->
        adapter.wait_for(session, action.target, 10_000)

      :extract ->
        adapter.extract(session, %{target: action.target, type: :text})

      :screenshot ->
        adapter.screenshot(session)

      :done ->
        adapter.snapshot(session)

      :blocked ->
        adapter.snapshot(session)
    end
  end
end
