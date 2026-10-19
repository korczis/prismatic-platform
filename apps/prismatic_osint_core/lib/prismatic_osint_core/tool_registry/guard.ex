defmodule PrismaticOsintCore.ToolRegistry.Guard do
  @moduledoc """
  Caller-side guard for reads from `PrismaticOsintCore.ToolRegistry`.

  `prismatic_osint_core` starts its children only when `:auto_start` is enabled,
  so the registry is dormant in dev and test (GitLab #1964). Its read API is a set
  of plain `GenServer.call/3`s: against a registry that is not running, or one
  that stops while answering, the call exits and takes the caller with it (a
  LiveView answers 500, a GenServer fails its `init/1`). A `Process.whereis/1`
  check alone is not enough, because the check and the call are not atomic.

  Every function here returns the registry's own `{:ok, value}` answer, or
  `{:error, reason}` naming why the catalogue could not be read:

    * `:tool_registry_not_running` - no process is registered under the name.
    * `{:tool_registry_exited, reason}` - the call exited (the registry stopped
      while answering, or did not answer within the call timeout).
    * `{:unexpected_reply, reply}` - the registry answered something other than
      `{:ok, value}`.

  An error is never an empty catalogue. Callers render or report an explicit
  "tool catalogue unavailable" state for it, and must not turn it into `[]` or
  `0`, which would read as "the registry has no tools".

  ## Decision (GitLab #2114)

  `ToolRegistry`'s own read API keeps its `{:ok, value}` contract and is not
  changed to return `{:error, :not_running}`. That change would touch every
  `ToolRegistry` call site in the umbrella. Callers that must survive a dormant registry
  read through this guard instead, as `PrismaticWeb.SitemapController` first did
  for GitLab #2009.

  ## Usage

      case PrismaticOsintCore.ToolRegistry.Guard.list_tools() do
        {:ok, tools} -> assign(socket, tool_catalogue: {:ok, tools})
        {:error, reason} -> assign(socket, tool_catalogue: {:unavailable, reason})
      end
  """

  alias PrismaticOsintCore.ToolRegistry

  @typedoc "Why the tool catalogue could not be read."
  @type reason ::
          :tool_registry_not_running
          | {:tool_registry_exited, term()}
          | {:unexpected_reply, term()}

  @typedoc "The registry's answer, or why it could not be read."
  @type result(value) :: {:ok, value} | {:error, reason()}

  @doc """
  Returns whether a process is registered as `PrismaticOsintCore.ToolRegistry`.

  A `true` answer does not promise that the next call succeeds; use `call/1`.
  """
  @spec running?() :: boolean()
  def running?, do: GenServer.whereis(ToolRegistry) != nil

  @doc """
  Runs `fun`, a zero-arity read from the registry, and returns its `{:ok, value}`
  answer, or `{:error, reason}` when the registry is not running, exits during
  the call, or answers in another shape.
  """
  @spec call((-> term())) :: result(term())
  def call(fun) when is_function(fun, 0) do
    if running?() do
      try do
        fun.()
      catch
        # ZERO:CATCH_EXIT_OK - a registry that stops between whereis/1 and the call
        # (or times out) is reported as unavailable instead of exiting the caller.
        :exit, reason -> {:error, {:tool_registry_exited, reason}}
      else
        {:ok, _value} = answer -> answer
        other -> {:error, {:unexpected_reply, other}}
      end
    else
      {:error, :tool_registry_not_running}
    end
  end

  @doc "Guarded `PrismaticOsintCore.ToolRegistry.list_tools/1`."
  @spec list_tools(map()) :: result([{module(), map()}])
  def list_tools(opts \\ %{}) when is_map(opts) do
    call(fn -> ToolRegistry.list_tools(opts) end)
  end

  @doc "Guarded `PrismaticOsintCore.ToolRegistry.get_categories/0`."
  @spec get_categories() :: result([atom()])
  def get_categories, do: call(&ToolRegistry.get_categories/0)

  @doc "Guarded `PrismaticOsintCore.ToolRegistry.get_statistics/0`."
  @spec get_statistics() :: result(map())
  def get_statistics, do: call(&ToolRegistry.get_statistics/0)

  @doc """
  Describes an unavailability reason in one sentence for a person reading a page.

  ## Examples

      iex> PrismaticOsintCore.ToolRegistry.Guard.describe(:tool_registry_not_running)
      "The OSINT tool registry is not running."
  """
  @spec describe(reason()) :: String.t()
  def describe(:tool_registry_not_running), do: "The OSINT tool registry is not running."

  # A GenServer.call timeout exits with {:timeout, {GenServer, :call, args}}: the
  # registry may still be running, so it is not described as stopped.
  def describe({:tool_registry_exited, {:timeout, _call}}),
    do: "The OSINT tool registry did not answer in time."

  def describe({:tool_registry_exited, _reason}),
    do: "The OSINT tool registry stopped while answering."

  def describe({:unexpected_reply, _reply}),
    do: "The OSINT tool registry gave an answer that could not be read."
end
