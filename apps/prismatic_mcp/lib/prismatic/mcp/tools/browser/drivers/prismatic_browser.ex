# TACH:EXEMPT - Driver shim; full integration requires Chromium + Node.js.
# The runtime resolution path is exercised indirectly by Browser.execute_tool
# happy-path tests in browser_test.exs (via StubDriver). Live integration is
# verified by `mix prismatic.e2e.browser`.
defmodule Prismatic.MCP.Tools.Browser.Drivers.PrismaticBrowser do
  @moduledoc """
  Default `Prismatic.MCP.Tools.Browser.Driver` implementation.

  Delegates to the `PrismaticBrowser.Adapters.Playwright` GenServer that
  ships with the umbrella's `prismatic_browser` application. The adapter
  is started lazily on first use; subsequent calls reuse the same Node.js
  bridge process.

  This shim avoids a compile-time dependency from `prismatic_mcp` to
  `prismatic_browser`: every reference to the adapter goes through
  runtime module resolution. If `prismatic_browser` is not loaded into
  the running release, calls return `{:error, :driver_unavailable}`.
  """

  @behaviour Prismatic.MCP.Tools.Browser.Driver

  @adapter_module PrismaticBrowser.Adapters.Playwright
  @target_module PrismaticBrowser.Types.Target

  @impl true
  def open_session(opts) do
    with :ok <- ensure_adapter_started(opts) do
      apply(@adapter_module, :new_session, [opts])
    end
  end

  @impl true
  def close_session(session_id) do
    with :ok <- ensure_adapter_started([]) do
      apply(@adapter_module, :close_session, [session_id])
    end
  end

  @impl true
  def navigate(session_id, url) do
    with :ok <- ensure_adapter_started([]) do
      apply(@adapter_module, :goto, [session_id, url])
    end
  end

  @impl true
  def click(session_id, target) do
    with :ok <- ensure_adapter_started([]),
         {:ok, t} <- build_target(target) do
      apply(@adapter_module, :click, [session_id, t])
    end
  end

  @impl true
  def fill(session_id, target, text) do
    with :ok <- ensure_adapter_started([]),
         {:ok, t} <- build_target(target) do
      apply(@adapter_module, :type_text, [session_id, t, text])
    end
  end

  @impl true
  def screenshot(session_id, opts) do
    with :ok <- ensure_adapter_started([]) do
      if function_exported?(@adapter_module, :screenshot, 2) do
        apply(@adapter_module, :screenshot, [session_id, opts])
      else
        apply(@adapter_module, :screenshot, [session_id])
      end
    end
  end

  @impl true
  def snapshot(session_id) do
    with :ok <- ensure_adapter_started([]) do
      apply(@adapter_module, :snapshot, [session_id])
    end
  end

  @impl true
  def drain_events(session_id) do
    with :ok <- ensure_adapter_started([]) do
      if function_exported?(@adapter_module, :drain_events, 1) do
        apply(@adapter_module, :drain_events, [session_id])
      else
        {:ok,
         %{
           "console" => [],
           "page_errors" => [],
           "failed_responses" => [],
           "request_failures" => []
         }}
      end
    end
  end

  defp ensure_adapter_started(opts) do
    cond do
      not Code.ensure_loaded?(@adapter_module) ->
        {:error, :driver_unavailable}

      Process.whereis(@adapter_module) != nil ->
        :ok

      true ->
        case apply(@adapter_module, :start_link, [opts]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _}} -> :ok
          {:error, reason} -> {:error, {:driver_start_failed, reason}}
        end
    end
  end

  defp build_target(%{} = target) do
    if Code.ensure_loaded?(@target_module) do
      attrs = %{
        strategy: atomize(target["strategy"] || target[:strategy]),
        value: target["value"] || target[:value],
        role_name: target["role_name"] || target[:role_name]
      }

      apply(@target_module, :new, [attrs])
    else
      {:error, :driver_unavailable}
    end
  end

  defp atomize(s) when is_binary(s), do: String.to_existing_atom(s)
  defp atomize(a) when is_atom(a), do: a
end
