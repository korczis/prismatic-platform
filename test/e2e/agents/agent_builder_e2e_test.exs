defmodule PrismaticWeb.E2E.AgentBuilderTest do
  @moduledoc """
  Comprehensive E2E tests for Agent Builder LiveView.

  Tests cover:
  - Agent creation wizard
  - Capability configuration
  - Model selection
  - Prompt template editing
  - Agent testing interface
  - Save and publish flows
  - Validation and error handling

  ## Test Categories
  - **Wizard Flow**: Step-by-step agent creation
  - **Configuration**: Capabilities, models, prompts
  - **Testing**: Preview, test conversations
  - **Validation**: Form validation, error display
  - **Publishing**: Draft, publish, versioning
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :agents
  @moduletag :builder

  describe "Agent Builder - Navigation" do
    @tag :authenticated
    test "can access agent builder from agent registry", %{session: session} do
      session
      |> visit("/agent-registry")
      |> click(css(".create-agent-button"))
      |> assert_path("/agent-builder")
      |> assert_has(css("h1", text: "Create Agent"))
    end

    @tag :authenticated
    test "agent builder shows wizard steps", %{session: session} do
      session
      |> visit("/agent-builder")
      |> assert_has(css(".wizard-steps"))
      |> assert_has(css(".step", count: 4))
      |> assert_has(css(".step.active", text: "Basic Info"))
    end

    @tag :authenticated
    test "can navigate between steps via breadcrumbs", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "Test Agent")
      |> click(css(".step[data-step='capabilities']"))
      |> assert_has(css(".step.active", text: "Capabilities"))
    end
  end

  describe "Agent Builder - Step 1: Basic Info" do
    @tag :authenticated
    test "displays basic info form fields", %{session: session} do
      session
      |> visit("/agent-builder")
      |> assert_has(css("#agent-name"))
      |> assert_has(css("#agent-description"))
      |> assert_has(css("#agent-category"))
      |> assert_has(css("#agent-icon"))
    end

    @tag :authenticated
    test "validates required fields", %{session: session} do
      session
      |> visit("/agent-builder")
      |> click(css(".next-step-button"))
      |> assert_has(css(".error-message", text: "Name is required"))
    end

    @tag :authenticated
    test "validates agent name uniqueness", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "Existing Agent")
      |> click(css(".next-step-button"))
      |> assert_has(css(".error-message", text: "already exists"))
    end

    @tag :authenticated
    test "shows icon preview on selection", %{session: session} do
      session
      |> visit("/agent-builder")
      |> click(css("#agent-icon"))
      |> click(css(".icon-option[data-icon='brain']"))
      |> assert_has(css(".icon-preview .icon-brain"))
    end

    @tag :authenticated
    test "category selection updates form", %{session: session} do
      session
      |> visit("/agent-builder")
      |> click(css("#agent-category"))
      |> click(css("option[value='research']"))
      |> assert_has(css("#agent-category[value='research']"))
    end

    @tag :authenticated
    test "can proceed to next step with valid data", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "New Test Agent")
      |> fill_in(css("#agent-description"), with: "Test description")
      |> click(css("#agent-category"))
      |> click(css("option[value='utility']"))
      |> click(css(".next-step-button"))
      |> assert_has(css(".step.active", text: "Capabilities"))
    end
  end

  describe "Agent Builder - Step 2: Capabilities" do
    @tag :authenticated
    test "displays capability checkboxes", %{session: session} do
      session
      |> visit("/agent-builder?step=capabilities")
      |> assert_has(css(".capability-checkbox", count: :any))
      |> assert_has(css(".capability-group"))
    end

    @tag :authenticated
    test "can select multiple capabilities", %{session: session} do
      session
      |> visit("/agent-builder?step=capabilities")
      |> click(css(".capability-checkbox[data-capability='text-analysis']"))
      |> click(css(".capability-checkbox[data-capability='web-search']"))
      |> assert_has(css(".capability-checkbox.selected", count: 2))
    end

    @tag :authenticated
    test "shows capability descriptions on hover", %{session: session} do
      session
      |> visit("/agent-builder?step=capabilities")
      |> hover(css(".capability-checkbox[data-capability='text-analysis']"))
      |> assert_has(css(".capability-tooltip"))
    end

    @tag :authenticated
    test "capability groups can be expanded/collapsed", %{session: session} do
      session
      |> visit("/agent-builder?step=capabilities")
      |> click(css(".capability-group-header[data-group='osint']"))
      |> assert_has(css(".capability-group.collapsed[data-group='osint']"))
      |> click(css(".capability-group-header[data-group='osint']"))
      |> assert_has(css(".capability-group.expanded[data-group='osint']"))
    end

    @tag :authenticated
    test "required capabilities are pre-selected", %{session: session} do
      session
      |> visit("/agent-builder?step=capabilities&category=osint")
      |> assert_has(css(".capability-checkbox.selected[data-capability='data-collection']"))
    end

    @tag :authenticated
    test "validates at least one capability selected", %{session: session} do
      session
      |> visit("/agent-builder?step=capabilities")
      |> click(css(".next-step-button"))
      |> assert_has(css(".error-message", text: "Select at least one capability"))
    end
  end

  describe "Agent Builder - Step 3: Model & Prompts" do
    @tag :authenticated
    test "displays model selection dropdown", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> assert_has(css("#model-select"))
      |> assert_has(css(".model-option", count: :any))
    end

    @tag :authenticated
    test "model selection shows model details", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> click(css("#model-select"))
      |> click(css(".model-option[data-model='claude-opus-4-5-20251101']"))
      |> assert_has(css(".model-details"))
      |> assert_has(css(".model-details", text: "200K tokens"))
    end

    @tag :authenticated
    test "system prompt editor is visible", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> assert_has(css(".prompt-editor"))
      |> assert_has(css("#system-prompt"))
    end

    @tag :authenticated
    test "prompt templates can be loaded", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> click(css(".load-template-button"))
      |> assert_has(css(".template-modal"))
      |> click(css(".template-option[data-template='analyst']"))
      |> assert_has(css("#system-prompt", text: "You are an analyst"))
    end

    @tag :authenticated
    test "prompt editor has syntax highlighting", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> assert_has(css(".prompt-editor .cm-editor"))
    end

    @tag :authenticated
    test "can add prompt variables", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> click(css(".add-variable-button"))
      |> fill_in(css("#variable-name"), with: "user_context")
      |> fill_in(css("#variable-default"), with: "general")
      |> click(css(".save-variable-button"))
      |> assert_has(css(".variable-tag", text: "user_context"))
    end

    @tag :authenticated
    test "temperature slider updates value", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> execute_script("document.querySelector('#temperature').value = 0.8")
      |> execute_script("document.querySelector('#temperature').dispatchEvent(new Event('input'))")
      |> assert_has(css(".temperature-value", text: "0.8"))
    end
  end

  describe "Agent Builder - Step 4: Testing" do
    @tag :authenticated
    test "test chat interface is available", %{session: session} do
      session
      |> visit("/agent-builder?step=test")
      |> assert_has(css(".test-chat-container"))
      |> assert_has(css(".test-input"))
      |> assert_has(css(".test-send-button"))
    end

    @tag :authenticated
    @tag timeout: 30_000
    test "can send test message and receive response", %{session: session} do
      session
      |> visit("/agent-builder?step=test")
      |> fill_in(css(".test-input"), with: "Hello, test agent!")
      |> click(css(".test-send-button"))
      |> wait_for(css(".agent-response"), timeout: 20_000)
      |> assert_has(css(".agent-response"))
    end

    @tag :authenticated
    test "test results show token usage", %{session: session} do
      session
      |> visit("/agent-builder?step=test")
      |> fill_in(css(".test-input"), with: "Test query")
      |> click(css(".test-send-button"))
      |> wait_for(css(".token-usage"), timeout: 20_000)
      |> assert_has(css(".token-usage"))
    end

    @tag :authenticated
    test "can clear test conversation", %{session: session} do
      session
      |> visit("/agent-builder?step=test")
      |> fill_in(css(".test-input"), with: "Test message")
      |> click(css(".test-send-button"))
      |> wait_for(css(".test-message"), timeout: 10_000)
      |> click(css(".clear-test-button"))
      |> assert_element_not_present(css(".test-message"))
    end

    @tag :authenticated
    test "test logs show API calls", %{session: session} do
      session
      |> visit("/agent-builder?step=test")
      |> click(css(".show-logs-toggle"))
      |> assert_has(css(".test-logs"))
    end
  end

  describe "Agent Builder - Save & Publish" do
    @tag :authenticated
    test "can save agent as draft", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "Draft Agent")
      |> fill_in(css("#agent-description"), with: "Draft description")
      |> click(css(".save-draft-button"))
      |> assert_has(css(".alert-success", text: "Draft saved"))
    end

    @tag :authenticated
    test "can publish agent", %{session: session} do
      session
      |> visit("/agent-builder?agent_id=draft-123")
      |> click(css(".publish-button"))
      |> assert_has(css(".publish-modal"))
      |> click(css(".confirm-publish-button"))
      |> assert_has(css(".alert-success", text: "Agent published"))
    end

    @tag :authenticated
    test "published agent appears in registry", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "Published Agent")
      |> fill_in(css("#agent-description"), with: "Published description")
      |> click(css("#agent-category"))
      |> click(css("option[value='utility']"))
      |> click(css(".next-step-button"))
      |> click(css(".capability-checkbox[data-capability='text-analysis']"))
      |> click(css(".next-step-button"))
      |> click(css(".next-step-button"))
      |> click(css(".publish-button"))
      |> click(css(".confirm-publish-button"))
      |> visit("/agent-registry")
      |> assert_has(css(".agent-card", text: "Published Agent"))
    end

    @tag :authenticated
    test "unsaved changes prompt on navigation", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "Unsaved Agent")
      |> click(css("a[href='/dashboard']"))
      |> assert_has(css(".unsaved-changes-modal"))
    end
  end

  describe "Agent Builder - Validation" do
    @tag :authenticated
    test "shows inline validation errors", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "A")
      |> click(css("#agent-description"))
      |> assert_has(css(".field-error", text: "at least 3 characters"))
    end

    @tag :authenticated
    test "validates description length", %{session: session} do
      long_description = String.duplicate("a", 1001)

      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-description"), with: long_description)
      |> assert_has(css(".field-error", text: "maximum 1000 characters"))
    end

    @tag :authenticated
    test "shows validation summary before publish", %{session: session} do
      session
      |> visit("/agent-builder?step=test")
      |> click(css(".publish-button"))
      |> assert_has(css(".validation-summary"))
      |> assert_has(css(".validation-error", count: :any))
    end
  end

  describe "Agent Builder - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "wizard steps are keyboard navigable", %{session: session} do
      session
      |> visit("/agent-builder")
      |> send_keys([:tab, :tab, :tab])
      |> assert_has(css(".step:focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "form fields have associated labels", %{session: session} do
      session
      |> visit("/agent-builder")
      |> assert_has(css("label[for='agent-name']"))
      |> assert_has(css("label[for='agent-description']"))
    end

    @tag :authenticated
    @tag :a11y
    test "error messages are announced", %{session: session} do
      session
      |> visit("/agent-builder")
      |> click(css(".next-step-button"))
      |> assert_has(css(".error-message[role='alert']"))
    end

    @tag :authenticated
    @tag :a11y
    test "wizard progress is announced", %{session: session} do
      session
      |> visit("/agent-builder")
      |> assert_has(css(".wizard-steps[aria-label]"))
      |> assert_has(css(".step[aria-current='step']"))
    end
  end
end
