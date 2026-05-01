defmodule Prismatic.MCP.Tools.Browser do
  @moduledoc """
  MCP Tools for Browser Automation.

  Exposes the platform's browser automation surface as MCP tools so that
  external agents (Atlas GPT Browser, other MCP clients) can drive a real
  browser through a uniform contract.

  ## Tool namespace

  Every tool is namespaced `browser.*`:

  - `browser.session.open`  - Open a new browser session
  - `browser.session.close` - Close a session
  - `browser.navigate`      - Navigate to a URL
  - `browser.click`         - Click an element
  - `browser.fill`          - Fill an input field
  - `browser.screenshot`    - Capture a PNG screenshot (base64)
  - `browser.snapshot`      - Snapshot URL/title/visible-text
  - `browser.events.drain`  - Drain console / page error / failed response events

  ## Driver abstraction (Atlas extension point)

  The actual browser engine is plugged in via the
  `Prismatic.MCP.Tools.Browser.Driver` behaviour. The default driver
  delegates to `PrismaticBrowser.Adapters.Playwright` (via the
  `PrismaticBrowserDriver` shim).

  To plug Atlas GPT Browser in, implement
  `Prismatic.MCP.Tools.Browser.Driver` against Atlas's MCP/CDP endpoint and
  configure:

      config :prismatic_mcp,
        browser_driver: MyApp.AtlasBrowserDriver

  The shim will be invoked at runtime; no compile-time dependency is
  introduced into `prismatic_mcp`.

  ## Security

  - Tool inputs are validated against JSON Schema by the MCP server.
  - The driver MUST NOT execute arbitrary JavaScript from input arguments.
  - Sessions are referenced by opaque IDs; they are tied to the MCP
    server process and cleaned up on shutdown.
  """

  require Logger

  @vsn "1.0.0"

  @default_driver Prismatic.MCP.Tools.Browser.Drivers.PrismaticBrowser

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  @doc """
  Returns MCP tool definitions for browser automation.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      %{
        name: "browser.session.open",
        description: "Open a new browser session and return its session_id",
        inputSchema: %{
          type: "object",
          properties: %{
            headless: %{type: "boolean", description: "Run headless (default: true)"},
            viewport_width: %{type: "integer", minimum: 320, maximum: 4096},
            viewport_height: %{type: "integer", minimum: 240, maximum: 4096},
            user_agent: %{type: "string"}
          },
          required: []
        }
      },
      %{
        name: "browser.session.close",
        description: "Close a browser session by id",
        inputSchema: %{
          type: "object",
          properties: %{session_id: %{type: "string"}},
          required: ["session_id"]
        }
      },
      %{
        name: "browser.navigate",
        description: "Navigate the session to a URL",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{type: "string"},
            url: %{type: "string", format: "uri"}
          },
          required: ["session_id", "url"]
        }
      },
      %{
        name: "browser.click",
        description: "Click an element by CSS / text / role / test_id",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{type: "string"},
            strategy: %{type: "string", enum: ["css", "text", "role", "test_id"]},
            value: %{type: "string"},
            role_name: %{type: "string"}
          },
          required: ["session_id", "strategy", "value"]
        }
      },
      %{
        name: "browser.fill",
        description: "Type text into an input field",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{type: "string"},
            strategy: %{type: "string", enum: ["css", "text", "role", "test_id"]},
            value: %{type: "string"},
            text: %{type: "string"}
          },
          required: ["session_id", "strategy", "value", "text"]
        }
      },
      %{
        name: "browser.screenshot",
        description: "Capture a PNG screenshot, returned as base64",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{type: "string"},
            full_page: %{type: "boolean"}
          },
          required: ["session_id"]
        }
      },
      %{
        name: "browser.snapshot",
        description: "Snapshot URL, title, and visible text summary",
        inputSchema: %{
          type: "object",
          properties: %{session_id: %{type: "string"}},
          required: ["session_id"]
        }
      },
      %{
        name: "browser.events.drain",
        description:
          "Return and clear captured events (console, page_errors, failed_responses, request_failures)",
        inputSchema: %{
          type: "object",
          properties: %{session_id: %{type: "string"}},
          required: ["session_id"]
        }
      }
    ]
  end

  # ===========================================================================
  # Tool Execution
  # ===========================================================================

  @doc """
  Execute a browser tool by name.

  Returns `{:ok, %{...}}` on success or `{:error, %{...}}` on failure.
  Always wraps the result in a metadata envelope.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, args \\ %{}) do
    start_us = System.monotonic_time(:microsecond)

    result =
      case tool_name do
        "browser.session.open" -> open_session(args)
        "browser.session.close" -> close_session(args)
        "browser.navigate" -> navigate(args)
        "browser.click" -> click(args)
        "browser.fill" -> fill(args)
        "browser.screenshot" -> screenshot(args)
        "browser.snapshot" -> snapshot(args)
        "browser.events.drain" -> drain_events(args)
        other -> {:error, error("INVALID_TOOL", "Unknown tool: #{other}")}
      end

    duration_ms = (System.monotonic_time(:microsecond) - start_us) / 1000
    wrap(result, tool_name, duration_ms)
  end

  # ---------------------------------------------------------------------------
  # Handlers
  # ---------------------------------------------------------------------------

  defp open_session(args) do
    opts =
      []
      |> put_if(:headless, Map.get(args, "headless"))
      |> put_if(:user_agent, Map.get(args, "user_agent"))
      |> put_viewport(args)

    case driver().open_session(opts) do
      {:ok, session_id} -> {:ok, %{"session_id" => session_id}}
      {:error, reason} -> {:error, error("SESSION_OPEN_FAILED", inspect(reason))}
    end
  end

  defp close_session(%{"session_id" => sid}) do
    case driver().close_session(sid) do
      :ok -> {:ok, %{"closed" => true}}
      {:error, reason} -> {:error, error("SESSION_CLOSE_FAILED", inspect(reason))}
    end
  end

  defp close_session(_), do: {:error, error("MISSING_PARAM", "session_id is required")}

  defp navigate(%{"session_id" => sid, "url" => url}) do
    case driver().navigate(sid, url) do
      {:ok, snap} -> {:ok, %{"snapshot" => snapshot_to_map(snap)}}
      {:error, reason} -> {:error, error("NAVIGATE_FAILED", inspect(reason))}
    end
  end

  defp navigate(_), do: {:error, error("MISSING_PARAM", "session_id and url are required")}

  defp click(%{"session_id" => sid} = args) do
    with {:ok, target} <- target_from_args(args),
         {:ok, snap} <- driver().click(sid, target) do
      {:ok, %{"snapshot" => snapshot_to_map(snap)}}
    else
      {:error, reason} -> {:error, error("CLICK_FAILED", inspect(reason))}
    end
  end

  defp click(_), do: {:error, error("MISSING_PARAM", "session_id is required")}

  defp fill(%{"session_id" => sid, "text" => text} = args) do
    with {:ok, target} <- target_from_args(args),
         {:ok, snap} <- driver().fill(sid, target, text) do
      {:ok, %{"snapshot" => snapshot_to_map(snap)}}
    else
      {:error, reason} -> {:error, error("FILL_FAILED", inspect(reason))}
    end
  end

  defp fill(_), do: {:error, error("MISSING_PARAM", "session_id and text are required")}

  defp screenshot(%{"session_id" => sid} = args) do
    full_page = Map.get(args, "full_page", false)

    case driver().screenshot(sid, full_page: full_page) do
      {:ok, png} -> {:ok, %{"png_base64" => Base.encode64(png), "bytes" => byte_size(png)}}
      {:error, reason} -> {:error, error("SCREENSHOT_FAILED", inspect(reason))}
    end
  end

  defp screenshot(_), do: {:error, error("MISSING_PARAM", "session_id is required")}

  defp snapshot(%{"session_id" => sid}) do
    case driver().snapshot(sid) do
      {:ok, snap} -> {:ok, %{"snapshot" => snapshot_to_map(snap)}}
      {:error, reason} -> {:error, error("SNAPSHOT_FAILED", inspect(reason))}
    end
  end

  defp snapshot(_), do: {:error, error("MISSING_PARAM", "session_id is required")}

  defp drain_events(%{"session_id" => sid}) do
    case driver().drain_events(sid) do
      {:ok, events} -> {:ok, %{"events" => events}}
      {:error, reason} -> {:error, error("DRAIN_FAILED", inspect(reason))}
    end
  end

  defp drain_events(_), do: {:error, error("MISSING_PARAM", "session_id is required")}

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp driver do
    Application.get_env(:prismatic_mcp, :browser_driver, @default_driver)
  end

  defp put_if(opts, _key, nil), do: opts
  defp put_if(opts, key, value), do: [{key, value} | opts]

  defp put_viewport(opts, args) do
    w = Map.get(args, "viewport_width")
    h = Map.get(args, "viewport_height")

    if is_integer(w) and is_integer(h),
      do: [{:viewport, %{width: w, height: h}} | opts],
      else: opts
  end

  defp target_from_args(%{"strategy" => s, "value" => v} = args) do
    {:ok,
     %{
       strategy: s,
       value: v,
       role_name: Map.get(args, "role_name")
     }}
  end

  defp target_from_args(_), do: {:error, "strategy and value are required"}

  defp snapshot_to_map(%{__struct__: _} = snap), do: Map.from_struct(snap) |> stringify_keys()
  defp snapshot_to_map(snap) when is_map(snap), do: stringify_keys(snap)
  defp snapshot_to_map(other), do: %{"value" => inspect(other)}

  defp stringify_keys(%{} = m),
    do: Enum.into(m, %{}, fn {k, v} -> {to_string(k), serialize(v)} end)

  defp serialize(%DateTime{} = d), do: DateTime.to_iso8601(d)
  defp serialize(v) when is_atom(v) and not is_boolean(v) and not is_nil(v), do: to_string(v)
  defp serialize(v), do: v

  defp error(code, message), do: %{"code" => code, "message" => message}

  defp wrap({:ok, data}, tool_name, duration_ms) do
    {:ok,
     %{
       "success" => true,
       "tool" => tool_name,
       "data" => data,
       "metadata" => %{
         "duration_ms" => Float.round(duration_ms, 3),
         "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
         "driver" => inspect(driver())
       }
     }}
  end

  defp wrap({:error, %{} = err}, tool_name, duration_ms) do
    {:error,
     %{
       "success" => false,
       "tool" => tool_name,
       "error" => err,
       "metadata" => %{
         "duration_ms" => Float.round(duration_ms, 3),
         "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
       }
     }}
  end
end
