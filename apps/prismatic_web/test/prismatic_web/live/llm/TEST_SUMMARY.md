# IRC-Style LLM UI - Test Strategy Summary

## Overview

Comprehensive test suite for IRC-style LLM user interface with **≥90% coverage target**.

## Test Structure

### LiveView Tests (apps/prismatic_web/test/prismatic_web/live/llm/)

#### 1. llm_hub_live_test.exs
**Coverage Target: ≥90%**

- **Mount & Render**:
  - Hub renders without errors
  - All 4 providers displayed
  - Empty state when no provider selected
  - Recent activity section visible

- **Provider Switching**:
  - Clicking provider updates state
  - Selected provider has aria-current
  - Society list appears on selection
  - Provider capabilities displayed

- **Navigation**:
  - Society selection navigates to room
  - Breadcrumb links functional

- **Accessibility**:
  - Keyboard navigation support
  - Screen reader labels present
  - Skip to content link

- **Loading States**:
  - Skeleton loader while fetching

- **Error Handling**:
  - Provider unavailable state

#### 2. llm_room_live_test.exs
**Coverage Target: ≥90%**

- **Mount & Context**:
  - Room renders without errors
  - Provider/society/channel displayed in header
  - Message list loads existing messages
  - Autoscroll hook element present

- **Message Sending**:
  - User message appears in stream
  - Assistant response follows
  - Input clears after sending
  - Send button disabled when empty
  - Multiline messages supported

- **Slash Commands**:
  - `/help` - displays help message
  - `/model` - switches active model
  - `/agents` - lists available agents
  - `/join` - creates new channel
  - `/nick` - changes display name
  - Invalid commands show error

- **Autocomplete**:
  - Shows on `/` character
  - Lists all commands
  - Filters on typing
  - Selecting inserts command

- **Message Rendering**:
  - User: right-aligned, blue
  - Assistant: left-aligned, gray
  - System: centered, yellow
  - Timestamps formatted
  - Copy button present

- **Channel Sidebar**:
  - Displays channels for society
  - Active channel highlighted
  - Unread indicators shown
  - Click navigates

- **Accessibility**:
  - Message list has ARIA role
  - Form has proper labels
  - Keyboard shortcuts documented

- **Performance**:
  - Handles large message history
  - Streaming doesn't block UI

### Component Tests (apps/prismatic_web/test/components/llm/)

#### 3. provider_switcher_test.exs
**Coverage Target: ≥85%**

- Renders all 4 providers
- Selected provider has aria-current
- Click event triggers provider change
- Provider icons displayed
- Flowbite button styling
- Accessible labels

#### 4. message_item_test.exs
**Coverage Target: ≥85%**

- **User Messages**: right-aligned, blue, user avatar
- **Assistant Messages**: left-aligned, gray, AI avatar
- **System Messages**: centered, yellow, info icon
- **Timestamp**: formatted correctly, relative time
- **Copy Button**: present, accessible, click handler
- **Content Rendering**: plain text, multiline, HTML escaping
- **Streaming**: indicator, partial content
- **Metadata**: model name, token count
- **Accessibility**: ARIA role, time element

#### 5. input_bar_test.exs
**Coverage Target: ≥85%**

- **Render**: textarea, send button, multiline support
- **Character Count**: displays current/max, warning near limit, error at limit
- **Autocomplete**: appears on `/`, lists commands, filters, click inserts
- **Send Button**: disabled when empty, enabled with content, loading spinner
- **Keyboard Shortcuts**: Enter sends, Shift+Enter newline, Ctrl+K focus
- **Accessibility**: textarea label, button label, combobox ARIA, live region
- **Mobile**: responsive height, touch-friendly targets
- **Flowbite**: form classes, button classes

### Behaviour Tests (apps/prismatic/test/prismatic/llm/)

#### 6. stub_client_test.exs
**Coverage Target: 100%**

- **list_providers/0**: returns 4 providers (OpenAI, Anthropic, Google, Mistral)
- **capabilities/1**: returns features per provider, model lists, error for unknown
- **send/4**: assistant response, varies by provider, includes model/tokens, long messages, network delay simulation
- **stream_send/4**: returns chunks, concatenates to full response, realistic delays
- **suggestions/2**: contextual for channel, different per provider, relevant prompts
- **Slash Commands**: /help, /model, /agents, /join, /nick, invalid command error
- **Edge Cases**: empty content, unicode, code blocks

#### 7. stub_chat_log_test.exs
**Coverage Target: 100%**

- **fetch/4**: empty for new channel, chronological order, respects limit, isolates by provider/society/channel, pagination
- **append/4**: stores all fields, generates ID, preserves custom ID, concurrent appends, validation
- **count/3**: accurate count, isolated by context
- **delete/4**: removes specific message, error for non-existent
- **clear/3**: clears channel, only specified channel
- **search/4**: finds by content, case-insensitive, filters by role, date range

#### 8. stub_society_dir_test.exs
**Coverage Target: 100%**

- **list_societies/1**: returns societies per provider, required fields, general/research included
- **list_channels/2**: returns channels for society, main/random included, unread flags, metadata
- **create_channel/3**: creates new, default metadata, error for duplicate/invalid
- **mark_read/3**: marks as read, clears count
- **mark_unread/4**: sets unread, increments count
- **get_society/2**: returns details, nil for unknown
- **get_channel/3**: returns details, nil for unknown
- **update_channel_activity/3**: updates timestamp
- **Search**: societies by name, channels by name/unread

### Integration Tests

#### 9. integration_test.exs
**Coverage Target: ≥90%**

- **Full User Flow**: hub → provider → channel → message → response
- **Provider Switching**: independent state preservation
- **Channel Navigation**: within same provider
- **Slash Commands**: /help → /model → /agents sequence, /join creates channel
- **Real-time Updates**: streaming responses, multi-user (simulated)
- **Breadcrumbs**: links work, shows current location
- **Message Actions**: copy, delete (if implemented)
- **Error Handling**: network error, invalid channel, unknown provider
- **Accessibility**: keyboard navigation, screen reader labels
- **Performance**: 100 messages, virtual scrolling
- **Mobile**: responsive layout, touch-friendly

### Test Helpers

#### 10. llm_test_helpers.ex

**Navigation**:
- `visit_llm_hub/1` - navigate to hub
- `visit_llm_room/4` - navigate to specific room
- `select_provider/2` - select provider in hub
- `click_channel/2` - click channel in sidebar
- `click_society/2` - click society in list

**Message Actions**:
- `send_message/2` - submit message
- `send_command/2` - send slash command
- `type_message/2` - type without submitting
- `press_key/2` - keyboard event
- `copy_message/2` - copy message

**Assertions**:
- `assert_message_exists/2` - message with role/content
- `assert_user_message/2` - user message
- `assert_assistant_message/2` - assistant message
- `assert_system_message/2` - system message
- `assert_provider_selected/2` - provider active
- `assert_channel_active/2` - channel active
- `assert_autocomplete_visible/1` - autocomplete shown
- `assert_send_disabled/1` - send button state
- `assert_eventually/3` - element appears within timeout

**Utilities**:
- `test_message/1` - create test message
- `create_test_messages/2` - multiple messages
- `count_messages/2` - count by role
- `wait_for_element/3` - polling wait
- `assert_element_count/3` - count assertion
- `assert_has_class/3` - CSS class assertion
- `assert_aria_attribute/4` - ARIA assertion

## CSS Selector Patterns

### Robust Selectors (NOT brittle)

```elixir
# Role-based
"[data-role=user]"
"[data-role=assistant]"
"[data-role=system]"

# Component identifiers
"[data-testid=llm-hub-container]"
"[data-testid=llm-room]"
"[data-testid=message-list]"
"[data-testid=message-item]"
"[data-testid=message-form]"
"[data-testid=command-autocomplete]"

# Provider/Society/Channel
"[data-provider=openai]"
"[data-society=general]"
"[data-channel=main]"

# State indicators
"[aria-current=page]"
"[data-streaming=true]"
"[data-selected=true]"

# Actions
"button[data-action=copy]"
"button[data-action=delete]"
"button[type=submit]"

# Form elements
"textarea[name=message]"
"[data-testid=send-button]"
"[data-testid=char-count]"

# Navigation
"nav[aria-label='LLM Navigation']"
"nav[aria-label=Breadcrumb]"

# Accessibility
"[role=log]"
"[role=combobox]"
"label[for=message-input]"
```

### What NOT to test

❌ **AVOID**:
- Free text comparison (brittle)
- Exact HTML structure
- Specific class names (except Flowbite expectations)
- Inline styles
- Element order (unless semantically important)

✅ **TEST**:
- Element presence (`has_element?/2`)
- Data attributes
- ARIA attributes
- Semantic structure
- User interactions
- State changes

## Coverage Targets by Module

| Module                  | Type        | Target | Key Metrics                        |
|------------------------|-------------|--------|------------------------------------|
| LLMHubLive             | LiveView    | ≥90%   | mount, events, render              |
| LLMRoomLive            | LiveView    | ≥90%   | mount, events, streaming           |
| ProviderSwitcher       | Component   | ≥85%   | render, state                      |
| SocietyList            | Component   | ≥85%   | render, filter                     |
| ChannelList            | Component   | ≥85%   | render, unread                     |
| MessageItem            | Component   | ≥85%   | render, roles, actions             |
| InputBar               | Component   | ≥85%   | render, autocomplete, validation   |
| EmptyState             | Component   | ≥85%   | render, CTA                        |
| StubClient             | Behaviour   | 100%   | all contract functions             |
| StubChatLog            | Behaviour   | 100%   | CRUD, search                       |
| StubSocietyDir         | Behaviour   | 100%   | societies, channels                |
| Integration            | Flow        | ≥90%   | end-to-end scenarios               |

## Test Execution

### Run Full Suite
```bash
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/
MIX_ENV=test mix test apps/prismatic/test/prismatic/llm/
```

### Run Specific Test File
```bash
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_room_live_test.exs
```

### Run with Coverage
```bash
MIX_ENV=test mix test --cover
```

### Watch Mode (TDD)
```bash
mix test.watch apps/prismatic_web/test/prismatic_web/live/llm/
```

### Run by Tag
```bash
# Only LLM UI tests
MIX_ENV=test mix test --only llm_ui

# Only integration tests
MIX_ENV=test mix test --only integration

# Only backend tests
MIX_ENV=test mix test --only llm_backend
```

### Parallel Execution
```bash
# Default: max_cases = System.schedulers_online() * 2
MIX_ENV=test mix test --max-cases 8
```

## Coverage Reporting

### Generate HTML Report
```bash
MIX_ENV=test mix test --cover
open cover/excoveralls.html
```

### Coverage by File
```bash
MIX_ENV=test mix coveralls.detail
```

### CI Coverage
```bash
MIX_ENV=test mix coveralls.github
```

## Test Organization Best Practices

### 1. Isolation
- Each test is independent
- Use `setup` for common state
- Clean up after tests (if using ETS/persistent state)

### 2. Clarity
- Descriptive test names
- Given-When-Then structure
- Single assertion focus (when possible)

### 3. Speed
- Unit tests < 100ms
- Integration tests < 2s
- Mock external services

### 4. Maintainability
- Use test helpers
- DRY with shared fixtures
- Document complex test scenarios

## CI/CD Integration

### GitHub Actions Workflow
```yaml
- name: Run LLM UI Tests
  run: |
    mix test apps/prismatic_web/test/prismatic_web/live/llm/ \
      --color --cover --warnings-as-errors

- name: Upload Coverage
  uses: codecov/codecov-action@v3
  with:
    files: ./cover/excoveralls.json
```

### Pre-commit Hook
```bash
#!/bin/sh
# .git/hooks/pre-commit

mix test apps/prismatic_web/test/prismatic_web/live/llm/ --failed || exit 1
```

## Next Steps

1. **Implement LiveView Components**:
   - LLMHubLive
   - LLMRoomLive
   - All function components

2. **Implement Stub Behaviours**:
   - StubClient
   - StubChatLog
   - StubSocietyDir

3. **Run Tests**:
   ```bash
   mix test apps/prismatic_web/test/prismatic_web/live/llm/
   ```

4. **Fix Failures**:
   - Address any test failures
   - Refine selectors if brittle
   - Add missing data-testid attributes

5. **Achieve Coverage**:
   - Aim for ≥90% overall
   - 100% for behaviour contracts
   - ≥85% for components

6. **Document**:
   - Add inline test docs
   - Update this summary
   - Create coverage reports

## Success Criteria

✅ **Test suite passes** with 0 failures
✅ **Coverage ≥90%** overall
✅ **Behaviour contracts 100%** coverage
✅ **Components ≥85%** coverage
✅ **Integration flows** complete
✅ **Accessibility** verified
✅ **No brittle selectors** (data-testid based)
✅ **CI/CD integrated**

---

**Total Test Files**: 10
**Estimated Test Count**: 300+
**Coverage Target**: ≥90%
**Test Execution Time**: < 30s (parallel)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
