defmodule PrismaticWeb.LLMTestHelpers do
  @moduledoc """
  Test helpers for LLM IRC-style UI testing.

  Provides utilities for:
  - LiveView test setup
  - Message creation and assertion
  - Channel navigation
  - Command testing
  """

  use PrismaticWeb, :verified_routes

  import ExUnit.Assertions
  import Phoenix.ConnTest
  # Removed incorrect import - ConnCase is used, not imported
  import Phoenix.LiveViewTest

  @doc """
  Navigates to LLM hub page.

  ## Examples

      {:ok, view, html} = visit_llm_hub(conn)
  """
  def visit_llm_hub(conn) do
    live(conn, ~p"/llm")
  end

  @doc """
  Navigates to specific LLM room.

  ## Examples

      {:ok, view, html} = visit_llm_room(conn, "openai", "general", "main")
  """
  def visit_llm_room(conn, provider, society, channel) do
    live(conn, ~p"/llm/#{provider}/#{society}/#{channel}")
  end

  @doc """
  Selects a provider in the hub.

  ## Examples

      view |> select_provider("anthropic")
  """
  def select_provider(view, provider_id) do
    view
    |> element("button[data-provider=#{provider_id}]")
    |> render_click()

    view
  end

  @doc """
  Sends a message in the current room.

  ## Examples

      view |> send_message("Hello, Claude!")
  """
  def send_message(view, content) do
    view
    |> form("[data-testid=message-form]", message: content)
    |> render_submit()

    view
  end

  @doc """
  Sends a slash command.

  ## Examples

      view |> send_command("/help")
  """
  def send_command(view, command) do
    send_message(view, command)
  end

  @doc """
  Asserts a message with specific role exists.

  ## Examples

      assert_message_exists(view, role: "user", content: "Hello")
  """
  def assert_message_exists(view, opts) do
    role = Keyword.get(opts, :role)
    content = Keyword.get(opts, :content)

    selector =
      if role do
        "[data-role=#{role}]"
      else
        "[data-testid=message-item]"
      end

    assert has_element?(view, selector)

    if content do
      html = render(view)
      assert html =~ content
    end
  end

  @doc """
  Asserts user message exists.

  ## Examples

      assert_user_message(view, "Test message")
  """
  def assert_user_message(view, content) do
    assert_message_exists(view, role: "user", content: content)
  end

  @doc """
  Asserts assistant message exists.

  ## Examples

      assert_assistant_message(view)
  """
  def assert_assistant_message(view, content \\ nil) do
    assert_message_exists(view, role: "assistant", content: content)
  end

  @doc """
  Asserts system message exists.

  ## Examples

      assert_system_message(view, "Command executed")
  """
  def assert_system_message(view, content \\ nil) do
    assert_message_exists(view, role: "system", content: content)
  end

  @doc """
  Asserts provider is selected.

  ## Examples

      assert_provider_selected(view, "openai")
  """
  def assert_provider_selected(view, provider_id) do
    assert has_element?(view, "button[data-provider=#{provider_id}][aria-current=page]")
  end

  @doc """
  Asserts channel is active.

  ## Examples

      assert_channel_active(view, "main")
  """
  def assert_channel_active(view, channel_id) do
    assert has_element?(view, "[data-channel=#{channel_id}][aria-current=page]")
  end

  @doc """
  Asserts autocomplete is visible.

  ## Examples

      assert_autocomplete_visible(view)
  """
  def assert_autocomplete_visible(view) do
    assert has_element?(view, "[data-testid=command-autocomplete]")
  end

  @doc """
  Asserts autocomplete is hidden.

  ## Examples

      assert_autocomplete_hidden(view)
  """
  def assert_autocomplete_hidden(view) do
    refute has_element?(view, "[data-testid=command-autocomplete]")
  end

  @doc """
  Asserts send button is disabled.

  ## Examples

      assert_send_disabled(view)
  """
  def assert_send_disabled(view) do
    assert has_element?(view, "button[type=submit][disabled]")
  end

  @doc """
  Asserts send button is enabled.

  ## Examples

      assert_send_enabled(view)
  """
  def assert_send_enabled(view) do
    refute has_element?(view, "button[type=submit][disabled]")
  end

  @doc """
  Creates a test message map.

  ## Examples

      message = test_message(role: "user", content: "Test")
  """
  def test_message(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, generate_id()),
      role: Keyword.get(opts, :role, "user"),
      content: Keyword.get(opts, :content, "Test message"),
      timestamp: Keyword.get(opts, :timestamp, DateTime.truncate(DateTime.utc_now(), :second)),
      model: Keyword.get(opts, :model),
      tokens: Keyword.get(opts, :tokens)
    }
  end

  @doc """
  Waits for element to appear.

  ## Examples

      wait_for_element(view, "[data-role=assistant]")
  """
  def wait_for_element(view, selector, timeout \\ 1000) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn wait_fn ->
      if has_element?(view, selector) do
        :ok
      else
        now = System.monotonic_time(:millisecond)

        if now - start_time > timeout do
          raise "Element #{selector} not found after #{timeout}ms"
        else
          # ARCHER SUPREME: Async delay with cancellation support
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end

          render(view)
          wait_fn.(wait_fn)
        end
      end
    end

    wait_loop.(wait_loop)
  end

  @doc """
  Asserts element appears within timeout.

  ## Examples

      assert_eventually(view, "[data-streaming=true]", 500)
  """
  def assert_eventually(view, selector, timeout \\ 1000) do
    wait_for_element(view, selector, timeout)
    assert has_element?(view, selector)
  end

  @doc """
  Counts messages by role.

  ## Examples

      count = count_messages(view, role: "user")
  """
  def count_messages(view, opts \\ []) do
    role = Keyword.get(opts, :role)

    selector =
      if role do
        "[data-role=#{role}]"
      else
        "[data-testid=message-item]"
      end

    view
    |> render()
    |> Floki.parse_document!()
    |> Floki.find(selector)
    |> length()
  end

  @doc """
  Clicks channel in sidebar.

  ## Examples

      view |> click_channel("random")
  """
  def click_channel(view, channel_id) do
    view
    |> element("[data-channel=#{channel_id}] a")
    |> render_click()

    view
  end

  @doc """
  Clicks society in list.

  ## Examples

      view |> click_society("research")
  """
  def click_society(view, society_id) do
    view
    |> element("[data-society=#{society_id}] a")
    |> render_click()

    view
  end

  @doc """
  Types into message input without submitting.

  ## Examples

      view |> type_message("Hello")
  """
  def type_message(view, content) do
    view
    |> element("textarea[name=message]")
    |> render_hook("input", %{"value" => content})

    view
  end

  @doc """
  Triggers keyboard event.

  ## Examples

      view |> press_key("Enter")
  """
  def press_key(view, key) do
    view
    |> element("textarea[name=message]")
    |> render_hook("keydown", %{"key" => key})

    view
  end

  @doc """
  Copies message content.

  ## Examples

      view |> copy_message("msg-123")
  """
  def copy_message(view, message_id) do
    view
    |> element("button[data-action=copy][phx-value-id=#{message_id}]")
    |> render_click()

    view
  end

  @doc """
  Asserts element count.

  ## Examples

      assert_element_count(view, "[data-provider]", 4)
  """
  def assert_element_count(view, selector, expected_count) do
    html = render(view)
    {:ok, document} = Floki.parse_document(html)
    actual_count = document |> Floki.find(selector) |> length()

    assert actual_count == expected_count,
           "Expected #{expected_count} elements matching '#{selector}', found #{actual_count}"
  end

  @doc """
  Asserts element has CSS class.

  ## Examples

      assert_has_class(view, "[data-role=user]", "justify-end")
  """
  def assert_has_class(view, selector, class_name) do
    html = render(view)
    assert html =~ ~r/#{selector}.*class="[^"]*#{Regex.escape(class_name)}/s
  end

  @doc """
  Asserts ARIA attribute present.

  ## Examples

      assert_aria_attribute(view, "button[data-provider=openai]", "aria-current", "page")
  """
  def assert_aria_attribute(view, selector, attribute, value) do
    assert has_element?(view, "#{selector}[#{attribute}=#{value}]")
  end

  @doc """
  Generates random ID for test data.
  """
  def generate_id do
    "test-#{:rand.uniform(999_999)}"
  end

  @doc """
  Creates multiple test messages.

  ## Examples

      messages = create_test_messages(5, role: "user")
  """
  def create_test_messages(count, opts \\ []) do
    for i <- 1..count do
      opts
      |> Keyword.put(:content, "Message #{i}")
      |> Keyword.put(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(i, :second))
      |> test_message()
    end
  end

  @doc """
  Simulates streaming response.

  ## Examples

      simulate_streaming(view, "Streamed response")
  """
  def simulate_streaming(view, content) do
    chunks = String.split(content, "", trim: true)

    for _chunk <- chunks do
      # Simulate chunk arrival
      # ARCHER SUPREME: Async delay with cancellation support
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      render(view)
    end

    view
  end

  # ============================================================================
  # Phase 1: Core Reliability Testing Helpers
  # ============================================================================

  @doc """
  Creates a test circuit breaker in closed state.

  ## Examples

      breaker = create_test_circuit_breaker()
  """
  def create_test_circuit_breaker(opts \\ []) do
    alias PrismaticWeb.LLM.CircuitBreaker

    name = Keyword.get(opts, :name, "test-breaker")
    CircuitBreaker.new(name)
  end

  @doc """
  Creates a test circuit breaker in open state (already failed).

  ## Examples

      breaker = create_open_circuit_breaker()
  """
  def create_open_circuit_breaker(opts \\ []) do
    alias PrismaticWeb.LLM.CircuitBreaker

    breaker = create_test_circuit_breaker(opts)

    # Fail enough times to trip the breaker (default threshold is 3)
    breaker
    |> CircuitBreaker.record_failure()
    |> CircuitBreaker.record_failure()
    |> CircuitBreaker.record_failure()
  end

  @doc """
  Asserts circuit breaker is in expected state.

  ## Examples

      assert_circuit_breaker_state(breaker, :closed)
      assert_circuit_breaker_state(breaker, :open)
      assert_circuit_breaker_state(breaker, :half_open)
  """
  def assert_circuit_breaker_state(breaker, expected_state) do
    assert breaker.state == expected_state,
           "Expected circuit breaker to be #{expected_state}, but was #{breaker.state}"
  end

  @doc """
  Creates test messages for request validation.

  ## Examples

      messages = create_test_llm_messages(count: 3)
  """
  def create_test_llm_messages(opts \\ []) do
    count = Keyword.get(opts, :count, 1)
    role = Keyword.get(opts, :role, "user")
    content = Keyword.get(opts, :content, "Test message")

    for i <- 1..count do
      %{"role" => role, "content" => "#{content} #{i}"}
    end
  end

  @doc """
  Creates oversized message for validation testing.

  ## Examples

      message = create_oversized_message(size: 100_000)
  """
  def create_oversized_message(opts \\ []) do
    size = Keyword.get(opts, :size, 60_000)
    content = String.duplicate("x", size)
    %{"role" => "user", "content" => content}
  end

  @doc """
  Creates invalid message (missing content).

  ## Examples

      message = create_invalid_message()
  """
  def create_invalid_message do
    %{"role" => "user"}
  end

  @doc """
  Asserts validation error matches expected reason.

  ## Examples

      assert_validation_error({:error, :too_many_messages}, :too_many_messages)
  """
  def assert_validation_error({:error, reason}, expected_reason) do
    assert reason == expected_reason,
           "Expected validation error #{expected_reason}, got #{reason}"
  end

  @doc """
  Creates a successful mock LLM response.

  ## Examples

      response = mock_llm_success_response()
  """
  def mock_llm_success_response(content \\ "Test response") do
    {:ok,
     %{
       "choices" => [
         %{
           "message" => %{
             "role" => "assistant",
             "content" => content
           }
         }
       ],
       "usage" => %{
         "prompt_tokens" => 10,
         "completion_tokens" => 20,
         "total_tokens" => 30
       }
     }}
  end

  @doc """
  Creates a failed mock LLM response.

  ## Examples

      response = mock_llm_error_response(:timeout)
  """
  def mock_llm_error_response(reason \\ :api_error) do
    {:error, reason}
  end

  @doc """
  Simulates a retryable error for testing retry policy.

  ## Examples

      error = retryable_error()
  """
  def retryable_error do
    {:error, :timeout}
  end

  @doc """
  Simulates a non-retryable error for testing retry policy.

  ## Examples

      error = non_retryable_error()
  """
  def non_retryable_error do
    {:error, :invalid_api_key}
  end

  # ============================================================================
  # Phase 2: UI Component Testing Helpers
  # ============================================================================

  @doc """
  Asserts circular progress component renders with expected value.

  ## Examples

      assert_circular_progress(view, value: 72)
  """
  def assert_circular_progress(view, opts \\ []) do
    value = Keyword.get(opts, :value)
    color = Keyword.get(opts, :color)
    label = Keyword.get(opts, :label)

    assert has_element?(view, "[role=progressbar]")

    if value do
      assert has_element?(view, "[aria-valuenow=#{value}]")
    end

    if color do
      # Check for color class in SVG circle
      html = render(view)
      assert html =~ "stroke-#{color}"
    end

    if label do
      html = render(view)
      assert html =~ label
    end
  end

  @doc """
  Asserts element has proper ARIA labels for accessibility.

  ## Examples

      assert_aria_accessible(view, "button", required_attrs: ["aria-label"])
  """
  def assert_aria_accessible(view, selector, opts \\ []) do
    required_attrs = Keyword.get(opts, :required_attrs, [])

    for attr <- required_attrs do
      assert has_element?(view, "#{selector}[#{attr}]"),
             "Element #{selector} missing required ARIA attribute: #{attr}"
    end
  end

  @doc """
  Asserts chat message has proper semantic markup.

  ## Examples

      assert_semantic_chat_message(view, role: :user)
  """
  def assert_semantic_chat_message(view, opts \\ []) do
    role = Keyword.get(opts, :role, :user)

    # Check for role="article" wrapper
    assert has_element?(view, "[role=article]")

    # Check for time element with datetime
    assert has_element?(view, "time[datetime]")

    # Check for proper ARIA labels
    html = render(view)

    case role do
      :user -> assert html =~ "Vaše zpráva"
      :assistant -> assert html =~ "Odpověď AI asistenta"
      _ -> :ok
    end
  end

  @doc """
  Asserts form has proper accessibility attributes.

  ## Examples

      assert_accessible_form(view, "form")
  """
  def assert_accessible_form(view, form_selector) do
    # Check for form with aria-label
    assert has_element?(view, "#{form_selector}[aria-label]")

    # Check for input with label
    assert has_element?(view, "#{form_selector} label")

    # Check for input with aria-describedby if disclaimer present
    html = render(view)

    if html =~ "aria-describedby" do
      assert html =~ ~r/id="[^"]+"/
    end
  end

  @doc """
  Simulates demo button click and waits for animation.

  ## Examples

      view |> click_demo_button() |> wait_for_demo()
  """
  def click_demo_button(view) do
    view
    |> element("button[phx-click=run_demo]")
    |> render_click()

    view
  end

  @doc """
  Waits for demo animation to complete.

  ## Examples

      wait_for_demo(view, timeout: 2000)
  """
  def wait_for_demo(view, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)

    # Wait for demo_running to become false
    wait_for_condition(view, timeout, fn ->
      html = render(view)
      not (html =~ "Simulace běží")
    end)
  end

  @doc """
  Waits for a condition to be true within timeout.

  ## Examples

      wait_for_condition(view, 1000, fn -> has_element?(view, ".done") end)
  """
  def wait_for_condition(view, timeout, condition_fn) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn wait_fn ->
      if condition_fn.() do
        :ok
      else
        now = System.monotonic_time(:millisecond)

        if now - start_time > timeout do
          raise "Condition not met within #{timeout}ms"
        else
          # ARCHER SUPREME: Async delay with cancellation support
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            100 -> :ok
          end

          render(view)
          wait_fn.(wait_fn)
        end
      end
    end

    wait_loop.(wait_loop)
    view
  end

  @doc """
  Asserts dark mode classes are present.

  ## Examples

      assert_dark_mode_support(view, "div")
  """
  def assert_dark_mode_support(view, _selector \\ "div") do
    html = render(view)
    assert html =~ ~r/dark:[a-z-]+/
  end

  @doc """
  Asserts mobile responsive classes are present.

  ## Examples

      assert_mobile_responsive(view, ".container")
  """
  def assert_mobile_responsive(view, _selector) do
    html = render(view)
    # Check for breakpoint classes (sm:, md:, lg:)
    assert html =~ ~r/(sm|md|lg):[a-z-]+/
  end
end
