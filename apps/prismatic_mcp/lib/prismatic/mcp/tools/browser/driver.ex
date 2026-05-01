# TACH:EXEMPT - behaviour module; tested via the StubDriver implementation in
# test/prismatic/mcp/tools/browser_test.exs and the default
# Drivers.PrismaticBrowser shim.
defmodule Prismatic.MCP.Tools.Browser.Driver do
  @moduledoc """
  Behaviour every browser-MCP driver must implement.

  This is the **Atlas extension point**. To plug a different browser
  backend (Atlas GPT Browser, a remote CDP endpoint, a custom MCP browser
  server) into the platform's `browser.*` MCP tools, implement this
  behaviour and configure:

      config :prismatic_mcp, browser_driver: MyApp.AtlasBrowserDriver

  Drivers MUST be stateless from the caller's point of view. Session state
  is keyed by an opaque `session_id` returned by `open_session/1`.

  ## Targets

  Every action that addresses a UI element accepts a `target` map:

      %{
        "strategy" => "css" | "text" | "role" | "test_id",
        "value"    => String.t(),
        "role_name" => optional String.t()
      }

  Drivers translate that into engine-native locators.

  ## Snapshots

  `navigate/2`, `click/2`, `fill/3`, and `snapshot/1` return a snapshot
  struct or map with at least these keys: `url`, `title`, `timestamp`.
  """

  @type session_id :: String.t()
  @type target :: %{required(String.t() | atom()) => term()}
  @type snapshot :: %{required(atom() | String.t()) => term()} | struct()
  @type events :: %{required(String.t()) => list(map())}

  @callback open_session(opts :: keyword()) :: {:ok, session_id()} | {:error, term()}
  @callback close_session(session_id()) :: :ok | {:error, term()}
  @callback navigate(session_id(), url :: String.t()) :: {:ok, snapshot()} | {:error, term()}
  @callback click(session_id(), target()) :: {:ok, snapshot()} | {:error, term()}
  @callback fill(session_id(), target(), text :: String.t()) ::
              {:ok, snapshot()} | {:error, term()}
  @callback screenshot(session_id(), opts :: keyword()) :: {:ok, binary()} | {:error, term()}
  @callback snapshot(session_id()) :: {:ok, snapshot()} | {:error, term()}
  @callback drain_events(session_id()) :: {:ok, events()} | {:error, term()}
end
