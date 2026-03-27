# TACH:EXEMPT - test adapter used by other module tests, not production code
defmodule PrismaticBrowser.Adapters.Test do
  @moduledoc """
  Deterministic test adapter for browser orchestration.

  Simulates browser behavior without a real browser. Responses can be
  pre-programmed via `setup_responses/1` for scripting test scenarios.

  ## Usage in tests

      setup do
        PrismaticBrowser.Adapters.Test.reset()
        PrismaticBrowser.Adapters.Test.setup_responses([
          {:goto, {:ok, snapshot("https://example.com", "Example")}},
          {:click, {:ok, snapshot("https://example.com/page2", "Page 2")}},
          {:extract, {:ok, %{text: "extracted data"}}}
        ])
        :ok
      end
  """

  @behaviour PrismaticBrowser.Adapter

  alias PrismaticBrowser.Types.Snapshot

  @agent_name __MODULE__.ResponseAgent

  @doc """
  Reset the test adapter state.
  """
  @spec reset() :: :ok
  def reset do
    case Process.whereis(@agent_name) do
      nil -> start_agent()
      _pid -> Agent.update(@agent_name, fn _ -> %{responses: :queue.new(), calls: []} end)
    end

    :ok
  end

  @doc """
  Pre-program a queue of responses. Each call to the adapter pops the next response.

  If the queue is empty, a default success snapshot is returned.
  """
  @spec setup_responses([{atom(), term()}]) :: :ok
  def setup_responses(responses) when is_list(responses) do
    ensure_agent()
    queue = :queue.from_list(responses)
    Agent.update(@agent_name, fn state -> %{state | responses: queue} end)
    :ok
  end

  @doc """
  Get the list of calls made to this adapter (for assertions).
  """
  @spec calls() :: [{atom(), list()}]
  def calls do
    ensure_agent()
    Agent.get(@agent_name, fn %{calls: calls} -> Enum.reverse(calls) end)
  end

  # Adapter callbacks

  @impl true
  def new_session(opts) do
    record_call(:new_session, [opts])
    {:ok, make_ref()}
  end

  @impl true
  def close_session(session) do
    record_call(:close_session, [session])
    :ok
  end

  @impl true
  def goto(session, url) do
    record_call(:goto, [session, url])
    pop_response(:goto, default_snapshot(url, "Page at #{URI.parse(url).host || "unknown"}"))
  end

  @impl true
  def snapshot(session) do
    record_call(:snapshot, [session])
    pop_response(:snapshot, default_snapshot("about:blank", "Snapshot"))
  end

  @impl true
  def click(session, target) do
    record_call(:click, [session, target])
    pop_response(:click, default_snapshot("about:blank", "After click"))
  end

  @impl true
  def type_text(session, target, text) do
    record_call(:type_text, [session, target, text])
    pop_response(:type_text, default_snapshot("about:blank", "After type"))
  end

  @impl true
  def press(session, key) do
    record_call(:press, [session, key])
    pop_response(:press, default_snapshot("about:blank", "After press"))
  end

  @impl true
  def select(session, target, value) do
    record_call(:select, [session, target, value])
    pop_response(:select, default_snapshot("about:blank", "After select"))
  end

  @impl true
  def scroll(session, direction, amount) do
    record_call(:scroll, [session, direction, amount])
    pop_response(:scroll, default_snapshot("about:blank", "After scroll"))
  end

  @impl true
  def wait_for(session, target, timeout_ms) do
    record_call(:wait_for, [session, target, timeout_ms])
    pop_response(:wait_for, default_snapshot("about:blank", "After wait"))
  end

  @impl true
  def extract(session, spec) do
    record_call(:extract, [session, spec])
    pop_response(:extract, %{text: "extracted content"})
  end

  @impl true
  def screenshot(session) do
    record_call(:screenshot, [session])
    pop_response(:screenshot, <<137, 80, 78, 71, 13, 10, 26, 10>>)
  end

  @impl true
  def current_url(session) do
    record_call(:current_url, [session])
    pop_response(:current_url, "about:blank")
  end

  @impl true
  def page_title(session) do
    record_call(:page_title, [session])
    pop_response(:page_title, "Test Page")
  end

  # Helpers

  defp ensure_agent do
    case Process.whereis(@agent_name) do
      nil -> start_agent()
      _pid -> :ok
    end
  end

  defp start_agent do
    Agent.start_link(fn -> %{responses: :queue.new(), calls: []} end, name: @agent_name)
    :ok
  end

  defp record_call(function, args) do
    ensure_agent()
    Agent.update(@agent_name, fn %{calls: calls} = state ->
      %{state | calls: [{function, args} | calls]}
    end)
  end

  defp pop_response(expected_type, default) do
    ensure_agent()

    Agent.get_and_update(@agent_name, fn %{responses: queue} = state ->
      case :queue.out(queue) do
        {{:value, {^expected_type, response}}, rest} ->
          {response, %{state | responses: rest}}

        {{:value, {_other_type, response}}, rest} ->
          {response, %{state | responses: rest}}

        {:empty, _queue} ->
          {{:ok, default}, state}
      end
    end)
  end

  defp default_snapshot(url, title) do
    %Snapshot{
      url: url,
      title: title,
      timestamp: DateTime.utc_now(),
      visible_text_summary: "Test page content"
    }
  end
end
