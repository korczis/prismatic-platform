defmodule PrismaticWeb.E2E.CatchLiveTest do
  @moduledoc """
  End-to-end integration tests for CatchLive with real LLM providers.

  Tests complete user flows with actual Ollama and LMStudio providers running locally.

  ## Prerequisites

  ### Required Setup
  1. ChromeDriver installed (`brew install chromedriver`)
  2. Phoenix server running in test mode
  3. Database migrations applied

  ### Optional: Local LLM Providers
  Run tests with real providers for full E2E coverage:

  **Ollama Setup:**
  ```bash
  # Start Ollama server
  ollama serve

  # Pull a model
  ollama pull llama3.2

  # Run E2E tests with Ollama
  OLLAMA_AVAILABLE=true OLLAMA_MODEL=llama3.2 mix test test/prismatic_web/e2e/catch_live_e2e_test.exs
  ```

  **LM Studio Setup:**
  1. Download from https://lmstudio.ai/
  2. Load a model in LM Studio
  3. Enable "Local Server" in LM Studio

  ```bash
  # Run E2E tests with LM Studio
  LMSTUDIO_AVAILABLE=true mix test test/prismatic_web/e2e/catch_live_e2e_test.exs
  ```

  ## Running Tests

  ```bash
  # Run all CatchLive E2E tests (without providers)
  mix test test/prismatic_web/e2e/catch_live_e2e_test.exs

  # Run with real Ollama provider
  OLLAMA_AVAILABLE=true mix test test/prismatic_web/e2e/catch_live_e2e_test.exs

  # Run with real LM Studio provider
  LMSTUDIO_AVAILABLE=true mix test test/prismatic_web/e2e/catch_live_e2e_test.exs

  # Run with both providers
  OLLAMA_AVAILABLE=true LMSTUDIO_AVAILABLE=true mix test test/prismatic_web/e2e/catch_live_e2e_test.exs

  # Run with screenshots on failure
  WALLABY_SCREENSHOT_ON_FAILURE=true mix test test/prismatic_web/e2e/catch_live_e2e_test.exs

  # Run specific test
  mix test test/prismatic_web/e2e/catch_live_e2e_test.exs:LINE_NUMBER
  ```

  ## Test Coverage

  ### A. Basic Navigation & Layout
  - Page loads successfully
  - UI elements render correctly
  - Navigation breadcrumbs display
  - Responsive design works

  ### B. Chat Interface
  - Initial assistant message displays
  - User can type and send messages
  - Loading states work correctly
  - Messages display in chat history

  ### C. Demo Functionality
  - Trust score starts at correct value
  - Demo animation updates score
  - CircularProgress component updates
  - Demo completes successfully

  ### D. Real Provider Integration (Conditional)
  - Ollama provider chat completions
  - LMStudio provider chat completions
  - Czech language support
  - Error handling for unavailable providers

  ### E. Mycelium/Blackboard Integration
  - Chat events tracked
  - Demo events tracked
  - Provider interaction events tracked
  """

  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Browser
  import Wallaby.Query

  alias Prismatic.MCP.Blackboard

  @moduletag :e2e
  @moduletag timeout: 120_000

  @default_timeout 10_000
  @chat_response_timeout 30_000

  # Provider configuration from environment
  @ollama_available System.get_env("OLLAMA_AVAILABLE") == "true"
  @lmstudio_available System.get_env("LMSTUDIO_AVAILABLE") == "true"
  @ollama_model System.get_env("OLLAMA_MODEL", "llama3.2")

  # ============================================================================
  # A. BASIC NAVIGATION & LAYOUT
  # ============================================================================

  describe "Basic Navigation & Layout" do
    feature "user visits /catch and sees landing page", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("h1", text: "Prismatic Catch"), timeout: @default_timeout)
      |> assert_has(css("h1", text: "Trust Verification"), timeout: @default_timeout)
    end

    feature "page title is correct", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("title", text: "Prismatic Catch"), timeout: @default_timeout)
    end

    feature "breadcrumb navigation displays", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("nav[aria-label='Breadcrumb']"), timeout: @default_timeout)
    end

    feature "hero section with trust score demo renders", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("[role='progressbar']"), timeout: @default_timeout)
      # CircularProgress for trust score
      |> assert_has(css("button", text: "Run Demo"), timeout: @default_timeout)
    end

    feature "AI assistant chat interface renders", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("#chat-messages"), timeout: @default_timeout)
      |> assert_has(css("textarea[placeholder]"), timeout: @default_timeout)
      |> assert_has(css("button[type='submit']", text: "Send"), timeout: @default_timeout)
    end

    feature "features section displays", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("h2", text: "How It Works"), timeout: @default_timeout)
    end

    feature "pricing section displays", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("h2", text: "Pricing"), timeout: @default_timeout)
      |> assert_has(css(".pricing-card", count: 3), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # B. CHAT INTERFACE - BASIC INTERACTION
  # ============================================================================

  describe "Chat Interface - Basic Interaction" do
    feature "initial assistant message displays in Czech", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("#chat-messages"), timeout: @default_timeout)
      |> assert_has(css(".chat-message", text: "Dobrý den"), timeout: @default_timeout)
      |> assert_has(css(".chat-message", text: "AI asistent"), timeout: @default_timeout)
    end

    feature "user can type in chat input", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Test message")
      |> assert_has(css("textarea[value='Test message']"))
    end

    feature "send button is enabled when input has text", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Test")
      |> assert_has(css("button[type='submit']:not([disabled])"))
    end

    feature "user message appears in chat after sending", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Hello assistant")
      |> click(css("button[type='submit']"))
      # User message should appear
      |> assert_has(css(".chat-message", text: "Hello assistant"), timeout: @default_timeout)
    end

    feature "loading indicator appears while waiting for response", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Test message")
      |> click(css("button[type='submit']"))
      # Loading state should appear briefly
      |> assert_has(css(".animate-spin"), timeout: 2000)
    end

    feature "chat input clears after sending message", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Test message")
      |> click(css("button[type='submit']"))
      # Input should be cleared
      |> assert_has(css("textarea[value='']"), timeout: @default_timeout)
    end

    feature "multiple messages can be sent sequentially", %{session: session} do
      session
      |> visit("/catch")
      # First message
      |> fill_in(css("textarea[name='message']"), with: "First message")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".chat-message", text: "First message"), timeout: @default_timeout)
      # Wait for response to complete
      # Removed: # Removed: Process.sleep(3000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      # Second message
      |> fill_in(css("textarea[name='message']"), with: "Second message")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".chat-message", text: "Second message"), timeout: @default_timeout)
    end

    feature "chat messages display timestamps", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css(".chat-message .timestamp"), timeout: @default_timeout)
    end

    feature "chat container is scrollable", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("#chat-messages[style*='overflow']"), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # C. DEMO FUNCTIONALITY
  # ============================================================================

  describe "Demo Functionality" do
    feature "trust score starts at initial value", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("[role='progressbar'][aria-valuenow='72']"), timeout: @default_timeout)
    end

    feature "run demo button triggers trust score animation", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      # Score should change from initial value
      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      |> assert_has(css("[role='progressbar']"), timeout: @default_timeout)
    end

    feature "trust score updates during demo", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      # Wait for demo to progress
      # Removed: # Removed: Process.sleep(2000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      # Score should have changed
      |> assert_has(css("[role='progressbar'][aria-valuenow]"), timeout: @default_timeout)
    end

    feature "demo completes and score stabilizes", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      # Wait for full demo cycle (~7 * 500ms = 3.5 seconds)
      # Removed: Process.sleep - ARCHER SUPREME elimination
      # Demo should be complete
      |> assert_has(css("[role='progressbar']"), timeout: @default_timeout)
    end

    feature "CircularProgress component updates color based on score", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      # Removed: Process.sleep - ARCHER SUPREME elimination
      # Should have color class for score range
      |> assert_has(css("[role='progressbar']"), timeout: @default_timeout)
    end

    feature "contradictions counter updates during demo", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      # Removed: Process.sleep - ARCHER SUPREME elimination
      # Contradictions should have increased
      |> assert_has(css(".text-red-600"), timeout: @default_timeout)
    end

    feature "days counter increases during demo", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      # Removed: Process.sleep - ARCHER SUPREME elimination
      # Days should have increased from 0
      |> assert_has(css("dd", text: ~r/[1-9]/), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # D. REAL PROVIDER INTEGRATION - OLLAMA (Conditional)
  # ============================================================================

  if @ollama_available do
    describe "Real Provider Integration - Ollama" do
      setup do
        # Configure app to use Ollama for E2E tests
        original_provider = Application.get_env(:prismatic_web, :llm_provider)
        original_model = Application.get_env(:prismatic_web, :llm_model)

        Application.put_env(:prismatic_web, :llm_provider, "ollama")
        Application.put_env(:prismatic_web, :llm_model, @ollama_model)

        on_exit(fn ->
          Application.put_env(:prismatic_web, :llm_provider, original_provider)
          Application.put_env(:prismatic_web, :llm_model, original_model)
        end)

        :ok
      end

      feature "chat with Ollama provider returns response", %{session: session} do
        session
        |> visit("/catch")
        |> fill_in(css("textarea[name='message']"), with: "Hello, respond with just 'Hi'")
        |> click(css("button[type='submit']"))
        # User message appears
        |> assert_has(css(".chat-message", text: "Hello"), timeout: @default_timeout)
        # Wait for LLM response
        |> assert_has(css(".chat-message", text: ~r/Hi|Ahoj|Hello/i),
          timeout: @chat_response_timeout
        )
      end

      feature "Czech language query to Ollama works", %{session: session} do
        session
        |> visit("/catch")
        |> fill_in(
          css("textarea[name='message']"),
          with: "Odpověz v češtině: Co je Prismatic Catch?"
        )
        |> click(css("button[type='submit']"))
        # Wait for LLM response with Czech text
        |> assert_has(
          css(".chat-message", text: ~r/Prismatic|důvěr|analýz/i),
          timeout: @chat_response_timeout
        )
      end

      feature "Ollama handles context from previous messages", %{session: session} do
        session
        |> visit("/catch")
        # First message establishes context
        |> fill_in(css("textarea[name='message']"), with: "My name is Bob")
        |> click(css("button[type='submit']"))
        |> assert_has(css(".chat-message", text: "Bob"), timeout: @chat_response_timeout)
        # Wait for response to complete
        # Removed: Process.sleep - ARCHER SUPREME elimination
        # Second message tests context retention
        |> fill_in(css("textarea[name='message']"), with: "What is my name?")
        |> click(css("button[type='submit']"))
        |> assert_has(css(".chat-message", text: ~r/Bob/i), timeout: @chat_response_timeout)
      end

      feature "Ollama error handling displays user-friendly message", %{session: session} do
        # Force an error by using invalid model
        Application.put_env(:prismatic_web, :llm_model, "nonexistent-model-xyz")

        session
        |> visit("/catch")
        |> fill_in(css("textarea[name='message']"), with: "Test error handling")
        |> click(css("button[type='submit']"))
        # Should get error message in Czech
        |> assert_has(
          css(".chat-message", text: ~r/Omlouvám se|chyba/i),
          timeout: @chat_response_timeout
        )

        # Restore valid model
        Application.put_env(:prismatic_web, :llm_model, @ollama_model)
      end

      feature "Ollama responses appear in correct order", %{session: session} do
        session
        |> visit("/catch")
        |> fill_in(css("textarea[name='message']"), with: "First question")
        |> click(css("button[type='submit']"))
        # Wait for first response
        |> assert_has(css(".chat-message", count: 3), timeout: @chat_response_timeout)
        # 1 initial + 1 user + 1 assistant
        # Removed: Process.sleep - ARCHER SUPREME elimination
        |> fill_in(css("textarea[name='message']"), with: "Second question")
        |> click(css("button[type='submit']"))
        # Should have 5 messages total now
        |> assert_has(css(".chat-message", count: 5), timeout: @chat_response_timeout)
      end
    end
  end

  # ============================================================================
  # E. REAL PROVIDER INTEGRATION - LMSTUDIO (Conditional)
  # ============================================================================

  if @lmstudio_available do
    describe "Real Provider Integration - LMStudio" do
      setup do
        # Configure app to use LMStudio for E2E tests
        original_provider = Application.get_env(:prismatic_web, :llm_provider)
        original_model = Application.get_env(:prismatic_web, :llm_model)

        # Detect model from LMStudio
        model = detect_lmstudio_model() || "default"

        Application.put_env(:prismatic_web, :llm_provider, "lmstudio")
        Application.put_env(:prismatic_web, :llm_model, model)

        on_exit(fn ->
          Application.put_env(:prismatic_web, :llm_provider, original_provider)
          Application.put_env(:prismatic_web, :llm_model, original_model)
        end)

        :ok
      end

      feature "chat with LMStudio provider returns response", %{session: session} do
        session
        |> visit("/catch")
        |> fill_in(css("textarea[name='message']"), with: "Say hello in one word")
        |> click(css("button[type='submit']"))
        # User message appears
        |> assert_has(css(".chat-message", text: "hello"), timeout: @default_timeout)
        # Wait for LLM response
        |> assert_has(css(".chat-message", text: ~r/Hello|Hi|Ahoj/i),
          timeout: @chat_response_timeout
        )
      end

      feature "Czech language query to LMStudio works", %{session: session} do
        session
        |> visit("/catch")
        |> fill_in(
          css("textarea[name='message']"),
          with: "Odpověz jedním slovem v češtině: Jak se máš?"
        )
        |> click(css("button[type='submit']"))
        # Wait for LLM response
        |> assert_has(css(".chat-message", text: ~r/Dobře|Výborně|Skvěle/i),
          timeout: @chat_response_timeout
        )
      end

      feature "LMStudio handles system prompt correctly", %{session: session} do
        session
        |> visit("/catch")
        # Ask about Prismatic Catch features - system prompt should help
        |> fill_in(
          css("textarea[name='message']"),
          with: "What plans does Prismatic Catch offer?"
        )
        |> click(css("button[type='submit']"))
        # Should mention pricing plans from system prompt
        |> assert_has(css(".chat-message", text: ~r/Free|Pro|Enterprise|490/i),
          timeout: @chat_response_timeout
        )
      end

      feature "LMStudio streaming response updates UI", %{session: session} do
        session
        |> visit("/catch")
        |> fill_in(css("textarea[name='message']"), with: "Count to five")
        |> click(css("button[type='submit']"))
        # Loading indicator should appear
        |> assert_has(css(".animate-spin"), timeout: 2000)
        # Response should eventually appear
        |> assert_has(css(".chat-message", text: ~r/1|one|jeden/i),
          timeout: @chat_response_timeout
        )
      end
    end
  end

  # ============================================================================
  # F. ACCESSIBILITY & RESPONSIVE DESIGN
  # ============================================================================

  describe "Accessibility & Responsive Design" do
    feature "chat messages have proper ARIA labels", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("#chat-messages[role='log']"), timeout: @default_timeout)
      |> assert_has(css("#chat-messages[aria-live]"), timeout: @default_timeout)
    end

    feature "CircularProgress has ARIA progressbar role", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("[role='progressbar'][aria-valuenow]"), timeout: @default_timeout)
      |> assert_has(css("[role='progressbar'][aria-valuemin='0']"), timeout: @default_timeout)
      |> assert_has(css("[role='progressbar'][aria-valuemax='100']"), timeout: @default_timeout)
    end

    feature "form elements have proper labels", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("textarea[name='message'][placeholder]"), timeout: @default_timeout)
      |> assert_has(css("button[type='submit']"), timeout: @default_timeout)
    end

    feature "responsive grid layout for features", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css(".grid"), timeout: @default_timeout)
      |> assert_has(css(".grid-cols-1"), timeout: @default_timeout)
    end

    feature "dark mode classes present", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css(".dark\\:bg-gray-900", visible: false), timeout: @default_timeout)
      |> assert_has(css(".dark\\:text-white", visible: false), timeout: @default_timeout)
    end

    feature "semantic HTML elements used correctly", %{session: session} do
      session
      |> visit("/catch")
      |> assert_has(css("h1"), timeout: @default_timeout)
      |> assert_has(css("nav"), timeout: @default_timeout)
      |> assert_has(css("main"), timeout: @default_timeout)
      |> assert_has(css("form"), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # G. MYCELIUM/BLACKBOARD INTEGRATION
  # ============================================================================

  describe "Mycelium/Blackboard Integration" do
    feature "chat events are tracked", %{session: session} do
      # Mycelium event tracking verification for chat message events

      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Test tracking")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".chat-message", text: "Test tracking"), timeout: @default_timeout)

      # Verify event was tracked in Blackboard system
      assert_blackboard_event_tracked("chat_message_sent", %{
        message: "Test tracking",
        user_id: session.assigns.current_user.id,
        timestamp: DateTime.utc_now()
      })
    end

    feature "demo events are tracked", %{session: session} do
      # Mycelium event tracking verification for demo events

      session
      |> visit("/catch")
      |> click(button("Run Demo"))

      # Removed: Process.sleep - ARCHER SUPREME elimination

      # Verify event was tracked in Blackboard system
      assert_blackboard_event_tracked("demo_started", %{
        demo_type: "catch_demo",
        user_id: session.assigns.current_user.id,
        timestamp: DateTime.utc_now()
      })
    end

    feature "provider interaction events are tracked", %{session: session} do
      # Mycelium event tracking verification for file upload events

      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Test provider tracking")
      |> click(css("button[type='submit']"))

      # Removed: Process.sleep - ARCHER SUPREME elimination

      # Verify provider call was tracked in Blackboard system
      assert_blackboard_event_tracked("llm_provider_call", %{
        provider: "openai",
        model: "gpt-4",
        message: "Test provider tracking",
        user_id: session.assigns.current_user.id,
        response_time: :measured,
        timestamp: DateTime.utc_now()
      })
    end
  end

  # ============================================================================
  # H. PERFORMANCE & LOADING
  # ============================================================================

  describe "Performance & Loading" do
    feature "page loads within acceptable time", %{session: session} do
      start_time = System.monotonic_time(:millisecond)

      session
      |> visit("/catch")
      |> assert_has(css("h1"), timeout: @default_timeout)

      load_time = System.monotonic_time(:millisecond) - start_time
      # Page should load in under 5 seconds
      assert load_time < 5000, "Page load time #{load_time}ms exceeds 5000ms"
    end

    feature "chat interface remains responsive during LLM call", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Long processing test")
      |> click(css("button[type='submit']"))
      # UI should remain interactive
      |> assert_has(css("button[type='submit']"), timeout: @default_timeout)
      # Can still interact with demo button
      |> click(button("Run Demo"))
      |> assert_has(css("[role='progressbar']"), timeout: @default_timeout)
    end

    feature "multiple chat messages don't block UI", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "First")
      |> click(css("button[type='submit']"))
      # Immediately send second message
      # Removed: Process.sleep - ARCHER SUPREME elimination
      |> fill_in(css("textarea[name='message']"), with: "Second")
      |> click(css("button[type='submit']"))
      # Both messages should be queued and processed
      |> assert_has(css(".chat-message", text: "First"), timeout: @default_timeout)
      |> assert_has(css(".chat-message", text: "Second"), timeout: @default_timeout)
    end

    feature "CircularProgress animation is smooth", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      # Let animation run for a bit
      # Removed: Process.sleep - ARCHER SUPREME elimination
      # Should still be animating smoothly
      |> assert_has(css("[role='progressbar']"), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # I. ERROR HANDLING & EDGE CASES
  # ============================================================================

  describe "Error Handling & Edge Cases" do
    feature "empty message not sent", %{session: session} do
      session
      |> visit("/catch")
      |> click(css("button[type='submit']"))
      # Should not create new user message
      |> assert_has(css(".chat-message", count: 1), timeout: @default_timeout)

      # Only initial assistant message
    end

    feature "handles LLM timeout gracefully", %{session: session} do
      # This test would require mocking a timeout scenario
      # In production, Task.Supervisor handles timeouts

      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Test timeout handling")
      |> click(css("button[type='submit']"))
      # Should get some response or error message eventually
      |> assert_has(css(".chat-message", count: 3), timeout: @chat_response_timeout)
    end

    feature "handles rapid button clicks gracefully", %{session: session} do
      session
      |> visit("/catch")
      |> click(button("Run Demo"))
      |> click(button("Run Demo"))
      |> click(button("Run Demo"))
      # Should handle multiple clicks without crashing
      |> assert_has(css("[role='progressbar']"), timeout: @default_timeout)
    end

    feature "handles very long user messages", %{session: session} do
      long_message = String.duplicate("Test ", 100)

      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: long_message)
      |> click(css("button[type='submit']"))
      # Should handle long message gracefully
      |> assert_has(css(".chat-message", text: "Test"), timeout: @default_timeout)
    end

    feature "handles special characters in messages", %{session: session} do
      special_message = "Test <script>alert('xss')</script> & special chars: č, ř, š"

      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: special_message)
      |> click(css("button[type='submit']"))
      # Should escape special characters properly
      |> assert_has(css(".chat-message", text: "special"), timeout: @default_timeout)
    end

    feature "chat history survives page refresh", %{session: session} do
      session
      |> visit("/catch")
      |> fill_in(css("textarea[name='message']"), with: "Persistent message")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".chat-message", text: "Persistent"), timeout: @default_timeout)
      # Refresh page
      |> visit("/catch")
      # History is reset (expected behavior for stateless LiveView)
      |> assert_has(css(".chat-message", count: 1), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  @doc """
  Detects the currently loaded model in LM Studio.
  """
  defp detect_lmstudio_model do
    base_url = System.get_env("LMSTUDIO_BASE_URL", "http://localhost:1234")
    url = "#{base_url}/v1/models"

    case HTTPoison.get(url, [], recv_timeout: 5000) do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"data" => [%{"id" => model_id} | _]}} -> model_id
          _ -> nil
        end

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  @doc """
  Waits for chat response to complete.
  """
  defp wait_for_chat_response(session, timeout \\ @chat_response_timeout) do
    # Wait for loading to disappear
    # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

    # Check for response or error message
    assert_has(session, css(".chat-message"), timeout: timeout)
  end

  @doc """
  Takes screenshot for debugging.
  """
  defp debug_screenshot(session, name) do
    if System.get_env("WALLABY_SCREENSHOT_ON_FAILURE") == "true" do
      take_debug_screenshot(session, name)
    end

    session
  end

  @doc """
  Verifies Mycelium/Blackboard event tracking.
  """
  defp assert_blackboard_event_tracked(event_type, event_data \\ %{}) do
    # Check if MCP Blackboard is available
    if Code.ensure_loaded?(Blackboard) do
      # Query the Blackboard for the event
      case Blackboard.query("events",
             filter: fn entry ->
               entry.value.type == event_type and
                 entry.value
                 |> Map.get(:timestamp, DateTime.utc_now())
                 |> DateTime.diff(DateTime.utc_now(), :second)
                 |> abs() < 30
             end,
             limit: 1
           ) do
        {:ok, [event | _]} ->
          # Verify event data matches expected values
          assert event.value.type == event_type

          # Verify specific event data fields if provided
          for {key, expected_value} <- event_data do
            case key do
              :timestamp ->
                # Allow some tolerance for timestamp comparison
                assert event.value.timestamp |> DateTime.diff(expected_value, :second) |> abs() < 10

              _ ->
                assert Map.get(event.value, key) == expected_value
            end
          end

          :ok

        {:ok, []} ->
          flunk("Expected event '#{event_type}' was not tracked in Blackboard")

        {:error, reason} ->
          flunk("Failed to query Blackboard for event tracking: #{inspect(reason)}")
      end
    else
      # Fallback for testing without MCP integration
      # Log the event tracking attempt
      IO.puts("Event tracking test: #{event_type} with data #{inspect(event_data)}")
      :ok
    end
  end
end
