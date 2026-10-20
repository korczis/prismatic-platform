defmodule PrismaticWeb.ToolRegistryStub do
  @moduledoc """
  Stand-ins for `PrismaticOsintCore.ToolRegistry` in LiveView tests (GitLab #2114).

  `prismatic_osint_core` does not auto-start in test, so the registry is normally
  absent. These helpers run a test with no registry, with one that exits on every
  call, or with one that answers from a fixed tool list, and restore whatever was
  registered before. Tests that use them must be `async: false`, because the
  registry name is global.

  A LiveView mounts twice (the static render, then the connected mount), so the
  exiting stand-in hands its name to a successor before it exits: every call, in
  every mount, meets a registry that stops while answering.
  """

  alias PrismaticOsintCore.ToolRegistry

  @doc "Runs `fun` with no process registered as the ToolRegistry."
  @spec without_registry((-> result)) :: result when result: term()
  def without_registry(fun), do: with_registry(nil, fun)

  @doc "Runs `fun` with a registry that exits while answering every call."
  @spec with_exiting_registry((-> result)) :: result when result: term()
  def with_exiting_registry(fun), do: with_registry(spawn(&exit_on_next_call/0), fun)

  @doc """
  Runs `fun` with a registry that answers `list_tools/1`, `get_categories/0` and
  `get_statistics/0` from `tools`, a list of `{module, config}` tuples.
  """
  @spec with_registry_listing([{module(), map()}], (-> result)) :: result when result: term()
  def with_registry_listing(tools, fun) do
    with_registry(spawn(fn -> answer_calls(tools) end), fun)
  end

  # The restore also runs from ExUnit's on_exit/1: a crashing LiveView kills the test
  # process before `after` runs, and a stand-in left holding the name would answer
  # every later test.
  defp with_registry(replacement, fun) do
    original = Process.whereis(ToolRegistry)
    ExUnit.Callbacks.on_exit(fn -> restore(original) end)
    if original, do: Process.unregister(ToolRegistry)
    if replacement, do: Process.register(replacement, ToolRegistry)

    try do
      fun.()
    after
      restore(original)
    end
  end

  # Kills whichever stand-in now holds the name (the exiting one keeps replacing
  # itself) and gives the name back to the original registry.
  defp restore(original) do
    current = Process.whereis(ToolRegistry)

    if current && current != original do
      Process.unregister(ToolRegistry)
      Process.exit(current, :kill)
    end

    if original && Process.alive?(original) && Process.whereis(ToolRegistry) == nil do
      Process.register(original, ToolRegistry)
    end
  end

  defp exit_on_next_call do
    receive do
      {:"$gen_call", _from, _request} ->
        successor = spawn(&exit_on_next_call/0)
        Process.unregister(ToolRegistry)
        Process.register(successor, ToolRegistry)
        exit(:registry_stopped)
    end
  end

  defp answer_calls(tools) do
    receive do
      {:"$gen_call", from, request} -> GenServer.reply(from, answer(request, tools))
    end

    answer_calls(tools)
  end

  defp answer({:list_tools, opts}, tools) do
    case Map.get(opts, :category) do
      nil -> {:ok, tools}
      category -> {:ok, Enum.filter(tools, fn {_mod, config} -> config.category == category end)}
    end
  end

  defp answer(:get_categories, tools) do
    {:ok, tools |> Enum.map(fn {_module, config} -> config.category end) |> Enum.uniq()}
  end

  defp answer(:get_statistics, tools), do: {:ok, %{total_tools: length(tools)}}
  defp answer(request, _tools), do: {:error, {:unsupported_stub_request, request}}
end
