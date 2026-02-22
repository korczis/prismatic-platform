# LLM IRC UI - Test Suite Structure

## 📁 Complete File Tree

```
apps/prismatic_web/test/
├── components/llm/                          # Component Tests (≥85% coverage)
│   ├── input_bar_test.exs                   # Input + autocomplete
│   ├── message_item_test.exs                # Message rendering (user/assistant/system)
│   └── provider_switcher_test.exs           # Provider selection UI
│
├── prismatic_web/live/llm/                  # LiveView Tests (≥90% coverage)
│   ├── llm_hub_live_test.exs               # Hub page (provider selection)
│   ├── llm_room_live_test.exs              # Chat room (messaging & commands)
│   ├── integration_test.exs                # Full E2E flows
│   │
│   ├── README.md                           # 📘 Main documentation
│   ├── TEST_SUMMARY.md                     # 📊 Test strategy overview
│   ├── TESTING_PATTERNS.md                 # 🎨 Code patterns & selectors
│   ├── RUN_TESTS.md                        # 🚀 Commands & execution
│   └── STRUCTURE.md                        # 📁 This file
│
└── support/
    └── llm_test_helpers.ex                 # Shared test utilities

apps/prismatic/test/
└── prismatic/llm/                          # Backend Tests (100% coverage)
    ├── stub_client_test.exs                # LLM client behaviour
    ├── stub_chat_log_test.exs              # Message persistence
    └── stub_society_dir_test.exs           # Society/channel directory
```

## 📊 Test Statistics

| Category           | Files | Tests | Coverage |
|-------------------|-------|-------|----------|
| **LiveView**      | 3     | ~100  | ≥90%     |
| **Components**    | 3     | ~50   | ≥85%     |
| **Backend**       | 3     | ~150  | 100%     |
| **Helpers**       | 1     | N/A   | N/A      |
| **Documentation** | 5     | N/A   | N/A      |
| **TOTAL**         | **15** | **~300** | **≥90%** |

## 🗂️ File Purposes

### LiveView Tests

**llm_hub_live_test.exs** (≥90% coverage)
- Mount and render hub page
- Provider switching logic
- Society selection
- Navigation to rooms
- Accessibility compliance
- Loading states
- Error handling

**llm_room_live_test.exs** (≥90% coverage)
- Mount chat room
- Message sending/receiving
- Slash commands (/help, /model, /agents, /join, /nick)
- Autocomplete functionality
- Message rendering (user/assistant/system)
- Channel sidebar navigation
- Streaming responses
- Performance (large message lists)

**integration_test.exs** (≥90% coverage)
- Full user flows (hub → room → message → response)
- Provider switching preserves state
- Channel navigation
- Slash command sequences
- Real-time updates
- Breadcrumb navigation
- Error scenarios
- Accessibility end-to-end
- Mobile responsiveness

### Component Tests

**provider_switcher_test.exs** (≥85% coverage)
- Renders all 4 providers (OpenAI, Anthropic, Google, Mistral)
- Selected provider has aria-current
- Click triggers provider change
- Provider icons displayed
- Flowbite styling applied
- Accessible labels

**message_item_test.exs** (≥85% coverage)
- User messages: right-aligned, blue, user avatar
- Assistant messages: left-aligned, gray, AI avatar
- System messages: centered, yellow, info icon
- Timestamp formatting (absolute & relative)
- Copy button functionality
- Content rendering (plain text, multiline, HTML escaping)
- Streaming indicator
- Metadata display (model, tokens)
- Accessibility (ARIA roles, time elements)

**input_bar_test.exs** (≥85% coverage)
- Textarea rendering
- Character count (current/max)
- Send button states (disabled/enabled/loading)
- Slash command autocomplete (show/hide/filter/insert)
- Keyboard shortcuts (Enter, Shift+Enter, Ctrl+K)
- Character limit warnings
- Accessibility (labels, ARIA, live regions)
- Mobile optimization
- Flowbite styling

### Backend Tests

**stub_client_test.exs** (100% coverage)
- list_providers/0 → 4 providers
- capabilities/1 → features per provider
- send/4 → message handling
- stream_send/4 → streaming responses
- suggestions/2 → contextual prompts
- Slash command parsing
- Edge cases (empty, unicode, code blocks)

**stub_chat_log_test.exs** (100% coverage)
- fetch/4 → pagination, chronological order, filtering
- append/4 → message storage with validation
- count/3 → accurate counts
- delete/4 → message deletion
- clear/3 → channel clearing
- search/4 → content search (text, role, date)

**stub_society_dir_test.exs** (100% coverage)
- list_societies/1 → societies per provider
- list_channels/2 → channels with unread flags
- create_channel/3 → new channel creation
- mark_read/3 → clear unread status
- mark_unread/4 → set unread count
- get_society/2 → society details
- get_channel/3 → channel details
- update_channel_activity/3 → last activity timestamp
- Search functions (societies, channels)

### Test Helpers

**llm_test_helpers.ex**
- Navigation: visit_llm_hub/1, visit_llm_room/4
- Interactions: send_message/2, send_command/2, click_channel/2
- Assertions: assert_user_message/2, assert_assistant_message/2, assert_provider_selected/2
- Utilities: wait_for_element/3, count_messages/2, test_message/1
- 30+ helper functions for DRY tests

### Documentation

**README.md**
- Quick start guide
- Test structure overview
- Success criteria
- Implementation checklist

**TEST_SUMMARY.md**
- Complete test strategy
- Coverage targets per module
- Test organization
- CI/CD integration
- Best practices

**TESTING_PATTERNS.md**
- Data attribute patterns
- CSS selector examples
- Common test patterns
- Component template requirements
- Quick reference card

**RUN_TESTS.md**
- All test commands
- Coverage reporting
- Development workflow
- Debugging techniques
- CI/CD setup

**STRUCTURE.md**
- This file
- Visual file tree
- File purposes
- Coverage map

## 🎯 Coverage Map

```
┌─────────────────────────────────────────────────┐
│                 LLM IRC UI                      │
│                    ≥90%                         │
├─────────────┬──────────────┬───────────────────┤
│  LiveViews  │  Components  │     Backend       │
│    ≥90%     │     ≥85%     │      100%         │
├─────────────┼──────────────┼───────────────────┤
│ HubLive     │ ProviderSw.  │ StubClient        │
│ RoomLive    │ MessageItem  │ StubChatLog       │
│ Integration │ InputBar     │ StubSocietyDir    │
└─────────────┴──────────────┴───────────────────┘
```

## 🧪 Test Dependencies

```elixir
# mix.exs dependencies for testing
{:phoenix_live_view, "~> 0.20"},
{:floki, ">= 0.30.0", only: :test},
{:excoveralls, "~> 0.18", only: :test},
{:mix_test_watch, "~> 1.0", only: [:dev, :test], runtime: false}
```

## 🚀 Quick Commands

```bash
# Run all LLM tests
mix test.llm

# Coverage report (HTML)
mix test.llm.cover

# Watch mode (TDD)
mix test.llm.watch

# Specific category
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_hub_live_test.exs
MIX_ENV=test mix test apps/prismatic_web/test/components/llm/
MIX_ENV=test mix test apps/prismatic/test/prismatic/llm/

# By tag
mix test --only llm_ui
mix test --only integration
mix test --only llm_backend
```

## 📈 Implementation Status

**Current**: Test files created, awaiting implementation

**Next Steps**:
1. Implement stub backend behaviours
2. Implement LiveView components
3. Add data-testid attributes to templates
4. Run tests and fix failures
5. Achieve ≥90% coverage
6. Set up CI/CD integration

## 🔗 Related Files

### Implementation Files (to be created)
```
apps/prismatic/lib/prismatic/llm/
├── stub_client.ex
├── stub_chat_log.ex
└── stub_society_dir.ex

apps/prismatic_web/lib/prismatic_web/live/llm/
├── hub_live.ex
├── room_live.ex
└── components/
    ├── provider_switcher.ex
    ├── message_item.ex
    └── input_bar.ex
```

### Routes
```elixir
# apps/prismatic_web/lib/prismatic_web/router.ex
scope "/llm", PrismaticWeb.LLM do
  live "/", HubLive, :index
  live "/:provider/:society/:channel", RoomLive, :show
end
```

---

**Total Files**: 15 (10 test files, 5 documentation)
**Total Tests**: ~300
**Coverage Target**: ≥90% overall
**Test Execution**: < 30s (parallel)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
