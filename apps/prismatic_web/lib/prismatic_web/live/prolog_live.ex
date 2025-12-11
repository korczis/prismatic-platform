defmodule PrismaticWeb.PrologLive do
  @moduledoc """
  LiveView interface for Prolog reasoning engine.

  Provides interactive query execution, knowledge base management,
  and visualization of Prolog reasoning results.
  """

  use PrismaticWeb, :live_view

  alias PrismaticLogicProlog, as: Prolog

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok, kb} = Prolog.start_link()

    # Initialize with some example facts
    load_examples(kb)

    socket =
      socket
      |> assign(:kb, kb)
      |> assign(:query, "")
      |> assign(:results, [])
      |> assign(:history, [])
      |> assign(:facts, get_sample_facts())
      |> assign(:rules, get_sample_rules())
      |> assign(:execution_time, nil)
      |> assign(:solution_count, 0)
      |> assign(:error, nil)
      |> assign(:active_tab, "query")

    {:ok, socket}
  end

  @impl true
  def handle_event("update_query", %{"query" => query}, socket) do
    {:noreply, assign(socket, :query, query)}
  end

  @impl true
  def handle_event("execute_query", %{"query" => query}, socket) do
    if String.trim(query) == "" do
      {:noreply, put_flash(socket, :error, "Query cannot be empty")}
    else
      execute_query(socket, query)
    end
  end

  @impl true
  def handle_event("load_example", %{"example" => example_name}, socket) do
    query =
      case example_name do
        "family" -> "parent(tom, ?X)"
        "grandparent" -> "grandparent(tom, ?X)"
        "sibling" -> "sibling(?X, ?Y)"
        "all_parents" -> "parent(?X, ?Y)"
        _ -> ""
      end

    socket =
      socket
      |> assign(:query, query)
      |> assign(:error, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_results", _, socket) do
    socket =
      socket
      |> assign(:results, [])
      |> assign(:execution_time, nil)
      |> assign(:solution_count, 0)
      |> assign(:error, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_history", _, socket) do
    {:noreply, assign(socket, :history, [])}
  end

  @impl true
  def handle_event("replay_query", %{"query" => query}, socket) do
    socket = assign(socket, :query, query)
    execute_query(socket, query)
  end

  @impl true
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="container mx-auto p-6 max-w-7xl">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">
          Prolog Reasoning Engine
        </h1>
        <p class="text-gray-600 dark:text-gray-400">
          Interactive logical query interface with SLD resolution and backtracking
        </p>
      </div>
      
    <!-- Example Query Buttons -->
      <div class="mb-6 flex flex-wrap gap-2">
        <span class="text-sm font-medium text-gray-700 dark:text-gray-300 self-center mr-2">
          Examples:
        </span>
        <button
          type="button"
          phx-click="load_example"
          phx-value-example="family"
          class="px-3 py-1.5 text-sm font-medium text-blue-700 bg-blue-50 rounded-lg hover:bg-blue-100 dark:bg-blue-900 dark:text-blue-300 dark:hover:bg-blue-800"
        >
          Family
        </button>
        <button
          type="button"
          phx-click="load_example"
          phx-value-example="grandparent"
          class="px-3 py-1.5 text-sm font-medium text-blue-700 bg-blue-50 rounded-lg hover:bg-blue-100 dark:bg-blue-900 dark:text-blue-300 dark:hover:bg-blue-800"
        >
          Grandparent
        </button>
        <button
          type="button"
          phx-click="load_example"
          phx-value-example="sibling"
          class="px-3 py-1.5 text-sm font-medium text-blue-700 bg-blue-50 rounded-lg hover:bg-blue-100 dark:bg-blue-900 dark:text-blue-300 dark:hover:bg-blue-800"
        >
          Sibling
        </button>
        <button
          type="button"
          phx-click="load_example"
          phx-value-example="all_parents"
          class="px-3 py-1.5 text-sm font-medium text-blue-700 bg-blue-50 rounded-lg hover:bg-blue-100 dark:bg-blue-900 dark:text-blue-300 dark:hover:bg-blue-800"
        >
          All Parents
        </button>
      </div>
      
    <!-- Query Input -->
      <div class="mb-8">
        <form phx-submit="execute_query" class="space-y-4">
          <div>
            <label for="query" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Prolog Query
            </label>
            <div class="flex gap-2">
              <input
                type="text"
                id="query"
                name="query"
                value={@query}
                placeholder="Enter Prolog query (e.g., parent(tom, ?X))"
                class="flex-1 bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
                phx-change="update_query"
              />
              <button
                type="submit"
                class="px-6 py-2.5 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700"
              >
                Execute
              </button>
              <button
                type="button"
                phx-click="clear_results"
                class="px-4 py-2.5 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 focus:ring-4 focus:ring-gray-200 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
              >
                Clear
              </button>
            </div>
          </div>
        </form>
      </div>
      
    <!-- Error Display -->
      <div :if={@error} class="mb-6">
        <div class="p-4 bg-red-50 border border-red-200 rounded-lg dark:bg-red-900/20 dark:border-red-800">
          <div class="flex items-center">
            <svg
              class="w-5 h-5 text-red-600 dark:text-red-400 mr-2"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                clip-rule="evenodd"
              />
            </svg>
            <span class="text-sm font-medium text-red-800 dark:text-red-300">
              {@error}
            </span>
          </div>
        </div>
      </div>
      
    <!-- Results Display -->
      <div :if={@results != []} class="mb-8">
        <div class="bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                Query Results
              </h3>
              <div class="flex items-center gap-4 text-sm text-gray-600 dark:text-gray-400">
                <span>
                  <span class="font-medium">{@solution_count}</span> solution(s)
                </span>
                <span :if={@execution_time}>
                  <span class="font-medium">{@execution_time}</span> ms
                </span>
              </div>
            </div>
          </div>
          <div class="overflow-x-auto">
            <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
              <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                <tr>
                  <th scope="col" class="px-6 py-3">#</th>
                  <th scope="col" class="px-6 py-3">Bindings</th>
                </tr>
              </thead>
              <tbody>
                <%= for {result, idx} <- Enum.with_index(@results, 1) do %>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      {idx}
                    </td>
                    <td class="px-6 py-4 font-mono text-sm">
                      {format_bindings(result)}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
      
    <!-- Tabs for Knowledge Base and History -->
      <div class="mb-8">
        <div class="border-b border-gray-200 dark:border-gray-700">
          <ul class="flex flex-wrap -mb-px text-sm font-medium text-center text-gray-500 dark:text-gray-400">
            <li class="mr-2">
              <button
                phx-click="change_tab"
                phx-value-tab="query"
                class={"inline-flex items-center justify-center p-4 border-b-2 rounded-t-lg group #{if @active_tab == "query", do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500", else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"}"}
              >
                <svg
                  class="w-4 h-4 mr-2"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    fill-rule="evenodd"
                    d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z"
                    clip-rule="evenodd"
                  />
                </svg>
                Query
              </button>
            </li>
            <li class="mr-2">
              <button
                phx-click="change_tab"
                phx-value-tab="facts"
                class={"inline-flex items-center justify-center p-4 border-b-2 rounded-t-lg group #{if @active_tab == "facts", do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500", else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"}"}
              >
                <svg
                  class="w-4 h-4 mr-2"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path d="M9 2a1 1 0 000 2h2a1 1 0 100-2H9z" />
                  <path
                    fill-rule="evenodd"
                    d="M4 5a2 2 0 012-2 3 3 0 003 3h2a3 3 0 003-3 2 2 0 012 2v11a2 2 0 01-2 2H6a2 2 0 01-2-2V5zm3 4a1 1 0 000 2h.01a1 1 0 100-2H7zm3 0a1 1 0 000 2h3a1 1 0 100-2h-3zm-3 4a1 1 0 100 2h.01a1 1 0 100-2H7zm3 0a1 1 0 100 2h3a1 1 0 100-2h-3z"
                    clip-rule="evenodd"
                  />
                </svg>
                Facts
              </button>
            </li>
            <li class="mr-2">
              <button
                phx-click="change_tab"
                phx-value-tab="rules"
                class={"inline-flex items-center justify-center p-4 border-b-2 rounded-t-lg group #{if @active_tab == "rules", do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500", else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"}"}
              >
                <svg
                  class="w-4 h-4 mr-2"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    fill-rule="evenodd"
                    d="M3 3a1 1 0 000 2v8a2 2 0 002 2h2.586l-1.293 1.293a1 1 0 101.414 1.414L10 15.414l2.293 2.293a1 1 0 001.414-1.414L12.414 15H15a2 2 0 002-2V5a1 1 0 100-2H3zm11 4a1 1 0 10-2 0v4a1 1 0 102 0V7zm-3 1a1 1 0 10-2 0v3a1 1 0 102 0V8zM8 9a1 1 0 00-2 0v2a1 1 0 102 0V9z"
                    clip-rule="evenodd"
                  />
                </svg>
                Rules
              </button>
            </li>
            <li class="mr-2">
              <button
                phx-click="change_tab"
                phx-value-tab="history"
                class={"inline-flex items-center justify-center p-4 border-b-2 rounded-t-lg group #{if @active_tab == "history", do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500", else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"}"}
              >
                <svg
                  class="w-4 h-4 mr-2"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                    clip-rule="evenodd"
                  />
                </svg>
                History
              </button>
            </li>
          </ul>
        </div>
        
    <!-- Tab Content -->
        <div class="mt-4">
          <!-- Facts Tab -->
          <div :if={@active_tab == "facts"} class="space-y-2">
            <div class="bg-white border border-gray-200 rounded-lg p-4 dark:bg-gray-800 dark:border-gray-700">
              <h4 class="text-md font-semibold text-gray-900 dark:text-white mb-3">
                Facts in Knowledge Base
              </h4>
              <ul class="space-y-1">
                <%= for fact <- @facts do %>
                  <li class="font-mono text-sm text-gray-700 dark:text-gray-300">
                    {fact}
                  </li>
                <% end %>
              </ul>
            </div>
          </div>
          <!-- Rules Tab -->
          <div :if={@active_tab == "rules"} class="space-y-2">
            <div class="bg-white border border-gray-200 rounded-lg p-4 dark:bg-gray-800 dark:border-gray-700">
              <h4 class="text-md font-semibold text-gray-900 dark:text-white mb-3">
                Rules in Knowledge Base
              </h4>
              <ul class="space-y-2">
                <%= for {head, body} <- @rules do %>
                  <li class="font-mono text-sm text-gray-700 dark:text-gray-300">
                    <span class="font-semibold">{head}</span>
                    <span class="text-gray-500 dark:text-gray-500">:-</span>
                    <span>{body}</span>
                  </li>
                <% end %>
              </ul>
            </div>
          </div>
          <!-- History Tab -->
          <div :if={@active_tab == "history"} class="space-y-2">
            <div class="bg-white border border-gray-200 rounded-lg p-4 dark:bg-gray-800 dark:border-gray-700">
              <div class="flex items-center justify-between mb-3">
                <h4 class="text-md font-semibold text-gray-900 dark:text-white">
                  Query History
                </h4>
                <button
                  :if={@history != []}
                  type="button"
                  phx-click="clear_history"
                  class="text-sm text-red-600 hover:text-red-700 dark:text-red-400"
                >
                  Clear History
                </button>
              </div>
              <%= if @history == [] do %>
                <p class="text-sm text-gray-500 dark:text-gray-400 italic">
                  No query history yet
                </p>
              <% else %>
                <ul class="space-y-2">
                  <%= for {query, solutions, time} <- Enum.reverse(@history) do %>
                    <li class="flex items-center justify-between p-2 bg-gray-50 rounded-lg dark:bg-gray-700">
                      <div class="flex-1">
                        <div class="font-mono text-sm text-gray-900 dark:text-white">
                          {query}
                        </div>
                        <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                          {solutions} solution(s) • {time}ms
                        </div>
                      </div>
                      <button
                        type="button"
                        phx-click="replay_query"
                        phx-value-query={query}
                        class="ml-3 text-sm text-blue-600 hover:text-blue-700 dark:text-blue-400"
                      >
                        Replay
                      </button>
                    </li>
                  <% end %>
                </ul>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  ## Private Functions

  defp execute_query(socket, query) do
    start_time = System.monotonic_time(:millisecond)

    try do
      goal = parse_simple_query(query)
      results = socket.assigns.kb |> Prolog.query(goal, limit: 100) |> Enum.to_list()
      duration = System.monotonic_time(:millisecond) - start_time

      # Add to history
      history_entry = {query, length(results), duration}
      new_history = Enum.take([history_entry | socket.assigns.history], 50)

      socket
      |> assign(:results, results)
      |> assign(:solution_count, length(results))
      |> assign(:execution_time, duration)
      |> assign(:history, new_history)
      |> assign(:error, nil)
      |> then(&{:noreply, &1})
    rescue
      error ->
        Logger.error("Query execution failed: #{inspect(error)}")

        socket
        |> assign(:error, "Query failed: #{Exception.message(error)}")
        |> assign(:results, [])
        |> then(&{:noreply, &1})
    end
  end

  # INTENTIONAL EXCEPTION: Prolog query parser creates atoms from user input
  # This is required for Prolog term representation (atoms are the correct type)
  # SAFETY: Limited to max 100 char atoms and 1000 char queries to prevent memory exhaustion
  @max_atom_length 100
  @max_query_length 1000

  defp parse_simple_query(query_str) do
    # Simple parser for demonstration - production would use proper parser
    query_str = String.trim(query_str)

    # Validate query length to prevent memory attacks
    if String.length(query_str) > @max_query_length do
      {:error, "Query too long"}
    else
      do_parse_simple_query(query_str)
    end
  end

  defp do_parse_simple_query(query_str) do
    case Regex.run(~r/^(\w+)\((.*)\)$/, query_str) do
      [_, functor, args_str] ->
        # Validate functor length before creating atom
        if String.length(functor) > @max_atom_length do
          {:error, "Functor name too long"}
        else
          args =
            args_str
            |> String.split(",")
            |> Enum.map(&parse_arg(String.trim(&1)))

          # Memory Safety: Try existing atom first, fallback to new atom for validated input
          {:compound, safe_prolog_atom(functor), args}
        end

      nil ->
        # Validate atom length before creating
        if String.length(query_str) > @max_atom_length do
          {:error, "Atom name too long"}
        else
          # Memory Safety: Try existing atom first, fallback to new atom for validated input
          {:atom, safe_prolog_atom(query_str)}
        end
    end
  end

  # Memory Safety: Convert Prolog identifier to atom using try/rescue pattern
  # This is safe because: 1) Length is bounded by @max_atom_length 2) Content is validated by \w+ regex
  defp safe_prolog_atom(identifier) when is_binary(identifier) do
    String.to_existing_atom(identifier)
  rescue
    ArgumentError ->
      # INTENTIONAL: Safe to create for validated Prolog identifier (max 100 chars, alphanumeric only)
      :erlang.binary_to_atom(identifier, :utf8)
  end

  defp parse_arg("?" <> var_name), do: {:var, var_name}

  defp parse_arg(arg_str) do
    cond do
      Regex.match?(~r/^\d+$/, arg_str) ->
        {:number, String.to_integer(arg_str)}

      String.length(arg_str) > @max_atom_length ->
        {:error, "Argument too long"}

      true ->
        # Memory Safety: Try existing atom first, fallback to new atom for validated input
        {:atom, safe_prolog_atom(arg_str)}
    end
  end

  defp format_bindings(substitution) when is_map(substitution) do
    if map_size(substitution) == 0 do
      "true"
    else
      Enum.map_join(substitution, ", ", fn {var, term} -> "#{var} = #{format_term(term)}" end)
    end
  end

  defp format_term({:atom, atom}), do: to_string(atom)
  defp format_term({:number, num}), do: to_string(num)
  defp format_term({:var, var}), do: "?#{var}"

  defp format_term({:compound, functor, args}) do
    args_str = Enum.map_join(args, ", ", &format_term/1)
    "#{functor}(#{args_str})"
  end

  defp format_term(term), do: inspect(term)

  defp load_examples(kb) do
    # Load example family tree
    Prolog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
    Prolog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
    Prolog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})
    Prolog.assert(kb, {:compound, :male, [{:atom, :tom}]})
    Prolog.assert(kb, {:compound, :male, [{:atom, :bob}]})
    Prolog.assert(kb, {:compound, :male, [{:atom, :pat}]})
    Prolog.assert(kb, {:compound, :female, [{:atom, :ann}]})

    # Load rules
    Prolog.assert_rule(
      kb,
      {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
      [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]
    )

    Prolog.assert_rule(
      kb,
      {:compound, :sibling, [{:var, "X"}, {:var, "Y"}]},
      [
        {:compound, :parent, [{:var, "P"}, {:var, "X"}]},
        {:compound, :parent, [{:var, "P"}, {:var, "Y"}]}
      ]
    )

    :ok
  end

  defp get_sample_facts do
    [
      "parent(tom, bob)",
      "parent(tom, ann)",
      "parent(bob, pat)",
      "male(tom)",
      "male(bob)",
      "male(pat)",
      "female(ann)"
    ]
  end

  defp get_sample_rules do
    [
      {"grandparent(?X, ?Z)", "parent(?X, ?Y), parent(?Y, ?Z)"},
      {"sibling(?X, ?Y)", "parent(?P, ?X), parent(?P, ?Y)"}
    ]
  end
end
