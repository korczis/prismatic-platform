# E2E Testing Framework - Architecture Diagram

## 📊 Framework Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                       PRISMATIC PLATFORM E2E FRAMEWORK                  │
└─────────────────────────────────────────────────────────────────────────┘
                                     │
                                     │
      ┌──────────────────────────────┼──────────────────────────────┐
      │                              │                              │
      ▼                              ▼                              ▼
┌──────────────┐            ┌─────────────────┐          ┌──────────────────┐
│   Mix Tasks  │            │  Test Support   │          │  Configuration   │
│              │            │                 │          │                  │
│ test.e2e     │            │ e2e_case.ex     │          │ config/test.exs  │
│ test.e2e     │            │ - 23 helpers    │          │ - Wallaby config │
│  .smoke      │            │ - Auth (3)      │          │ - Ecto sandbox   │
│ test.e2e     │            │ - Nav (4)       │          │ - Screenshots    │
│  .slow       │            │ - Forms (3)     │          │                  │
│ test.e2e     │            │ - Assert (4)    │          │ .gitlab-ci.yml   │
│  .watch      │            │ - Screen (2)    │          │ - test:e2e       │
│              │            │ - Perf (2)      │          │ - test:e2e:smoke │
└──────┬───────┘            └────────┬────────┘          └────────┬─────────┘
       │                             │                            │
       │                             │                            │
       └─────────────────┬───────────┴────────────┬──────────────┘
                         │                        │
                         ▼                        ▼
              ┌─────────────────────┐   ┌──────────────────────┐
              │  Test Execution     │   │  Browser Automation  │
              │                     │   │                      │
              │  ExUnit + Wallaby   │◄──┤  ChromeDriver        │
              │  - Database sandbox │   │  - Headless mode     │
              │  - Multi-repo       │   │  - Screenshots       │
              │  - Async: false     │   │  - Selenium          │
              └──────────┬──────────┘   └──────────┬───────────┘
                         │                         │
                         │                         │
                         ▼                         ▼
              ┌─────────────────────┐   ┌──────────────────────┐
              │  Test Suites        │   │  Phoenix Server      │
              │                     │   │                      │
              │  sample_dashboard/  │   │  PrismaticWeb        │
              │  investigations/    │   │  - LiveView          │
              │  osint/             │   │  - Static routes     │
              │  llm/               │   │  - REST API          │
              │  dashboard/         │   │  - WebSocket         │
              │  workflows/         │   │                      │
              └─────────────────────┘   └──────────────────────┘
```

---

## 🔄 Test Execution Flow

```
┌──────────────┐
│ Developer    │
│ runs:        │
│ mix test.e2e │
└──────┬───────┘
       │
       ▼
┌────────────────────────────────────────────────────────┐
│ 1. Setup Phase                                         │
│    ┌─────────────────────────────────────────────┐    │
│    │ - Start PostgreSQL (Ecto.Adapters.SQL)     │    │
│    │ - Start Phoenix Server (port 4002)          │    │
│    │ - Start ChromeDriver                        │    │
│    │ - Setup Ecto Sandbox (Prismatic.Repo)       │    │
│    │ - Setup Ecto Sandbox (PrismaticWeb.Repo)    │    │
│    └─────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────────┘
       │
       ▼
┌────────────────────────────────────────────────────────┐
│ 2. Test Execution                                      │
│    ┌─────────────────────────────────────────────┐    │
│    │ For each test:                              │    │
│    │   1. Start Wallaby session                  │    │
│    │   2. Create test user (if @tag :auth)       │    │
│    │   3. Authenticate session                   │    │
│    │   4. Run test steps                         │    │
│    │      - visit(session, path)                 │    │
│    │      - fill_form(session, selector, data)   │    │
│    │      - click_button(session, text)          │    │
│    │      - assert_has(session, css(...))        │    │
│    │   5. Take screenshot (if failure)           │    │
│    │   6. End Wallaby session                    │    │
│    │   7. Rollback database (automatic)          │    │
│    └─────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────────┘
       │
       ▼
┌────────────────────────────────────────────────────────┐
│ 3. Cleanup Phase                                       │
│    ┌─────────────────────────────────────────────┐    │
│    │ - Stop Wallaby sessions                     │    │
│    │ - Rollback all database transactions        │    │
│    │ - Stop Phoenix Server                       │    │
│    │ - Stop ChromeDriver                         │    │
│    │ - Collect screenshots (if failures)         │    │
│    └─────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────────┘
       │
       ▼
┌────────────────────────────────────────────────────────┐
│ 4. Results                                             │
│    ┌─────────────────────────────────────────────┐    │
│    │ ✅ Tests passed: N                          │    │
│    │ ❌ Tests failed: M                          │    │
│    │ 📸 Screenshots: tmp/wallaby_screenshots/   │    │
│    │ 📊 Coverage: X%                             │    │
│    └─────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────────┘
```

---

## 🏗️ Helper Function Categories

```
PrismaticPlatform.E2ECase
│
├── 🔐 Authentication (3 helpers)
│   ├── create_test_user/1
│   ├── authenticate_session/2
│   └── logout/1
│
├── 🧭 Navigation (4 helpers)
│   ├── wait_for/3
│   ├── wait_for_text/3
│   ├── wait_for_disappear/3
│   └── assert_path/2
│
├── 📝 Form Interaction (3 helpers)
│   ├── fill_form/3
│   ├── click_button/2
│   └── select_dropdown/3
│
├── ✅ Assertions (4 helpers)
│   ├── assert_element_present/2
│   ├── assert_element_not_present/2
│   ├── assert_text_visible/2
│   └── assert_flash/3
│
├── 📸 Screenshots (2 helpers)
│   ├── take_screenshot/2
│   └── debug_screenshot/1
│
└── ⚡ Performance (2 helpers)
    ├── measure_time/2
    └── assert_load_time/3

Total: 23 helper functions
```

---

## 🌐 Browser Automation Stack

```
┌─────────────────────────────────────────────────────────┐
│                    Test Code                            │
│  (Elixir with Wallaby DSL)                             │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│                   Wallaby                               │
│  (Elixir library for browser automation)               │
│  - Session management                                   │
│  - Element queries                                      │
│  - Screenshots                                          │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│              WebDriver Protocol                         │
│  (W3C standard for browser control)                    │
│  - Navigate, click, type, screenshot                   │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│                ChromeDriver                             │
│  (Browser-specific implementation)                     │
│  - Chrome 120+                                         │
│  - Headless mode                                       │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│            Chrome/Chromium Browser                      │
│  - Renders actual UI                                   │
│  - Executes JavaScript                                 │
│  - Captures screenshots                                │
└─────────────────────────────────────────────────────────┘
```

---

## 🗂️ Test Directory Structure

```
test/
│
├── support/
│   └── e2e_case.ex                # ⭐ Unified E2E framework
│
└── e2e/
    │
    ├── README-E2E.md              # 📖 Complete documentation
    ├── E2E-FRAMEWORK-DIAGRAM.md   # 📊 This diagram
    │
    ├── sample_dashboard_e2e_test.exs  # 🧪 Demo test (21 tests)
    │
    ├── investigations/             # 🔍 Target: 80 tests
    │   ├── case_creation_e2e_test.exs
    │   ├── run_progress_e2e_test.exs
    │   └── report_export_e2e_test.exs
    │
    ├── osint/                      # 🕵️ Target: 60 tests
    │   ├── email_investigation_e2e_test.exs
    │   └── czech_legal_search_e2e_test.exs
    │
    ├── llm/                        # 🤖 Target: 70 tests
    │   ├── chat_session_e2e_test.exs
    │   └── memory_management_e2e_test.exs
    │
    ├── dashboard/                  # 📊 Target: 50 tests
    │   ├── metrics_dashboard_e2e_test.exs
    │   └── system_health_e2e_test.exs
    │
    └── workflows/                  # 🔄 Target: 70 tests
        └── complete_investigation_workflow_e2e_test.exs

Total Target: 400+ E2E tests, 83% platform coverage
```

---

## 🎯 Coverage Roadmap

```
┌─────────────────────────────────────────────────────────────────┐
│                    E2E Test Coverage Roadmap                    │
└─────────────────────────────────────────────────────────────────┘

Foundation (Week 0):
  ✅ Framework (e2e_case.ex) - 23 helpers
  ✅ Sample tests (21 tests)
  ✅ Documentation (700 lines)
  ✅ CI/CD integration

Phase 1 (Weeks 1-2): 100 tests
  ┌─────────────────────────────────────────┐
  │ Investigations   ████████████  80 tests │
  │ OSINT           █████          20 tests │
  └─────────────────────────────────────────┘

Phase 2 (Weeks 3-4): 200 tests
  ┌─────────────────────────────────────────┐
  │ LLM             ███████████    70 tests │
  │ Agents          ██████         30 tests │
  └─────────────────────────────────────────┘

Phase 3 (Weeks 5-6): 400+ tests
  ┌─────────────────────────────────────────┐
  │ Dashboard       ██████████     50 tests │
  │ Storage         ██████         30 tests │
  │ Workflows       ███████████    70 tests │
  └─────────────────────────────────────────┘

Target Platform Coverage: 83%
```

---

## 🔧 CI/CD Pipeline Integration

```
GitLab CI Pipeline
│
├── Stage 1: Quality
│   ├── preflight:compile
│   ├── format:check
│   ├── lint:credo
│   └── dialyzer
│
├── Stage 2: Test Parallel
│   ├── test:unit (1-4)
│   ├── test:integration
│   ├── test:contract
│   ├── test:e2e:smoke        ⭐ NEW (critical paths, fast)
│   └── test:e2e              ⭐ NEW (comprehensive, selective)
│
├── Stage 3: Build
│   └── build:docker
│
├── Stage 4: Deploy
│   ├── deploy:canary
│   └── promote:production
│
└── Artifacts (on failure)
    ├── Screenshots: tmp/wallaby_screenshots/
    ├── Test results: _build/test/lib/
    └── Logs: Various

⭐ E2E tests run:
  - Smoke: Every MR + main branch
  - Full: On web changes or main branch
  - Screenshots: Captured on failure only
```

---

## 📊 Test Execution Metrics

```
Test Execution Timeline:
┌────────────────────────────────────────────────────────┐
│                                                        │
│  Setup Phase          ▓▓▓▓ (10-20s)                   │
│  - Database           ▓▓                               │
│  - Phoenix Server     ▓▓                               │
│  - ChromeDriver       ▓                                │
│                                                        │
│  Test Execution       ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓ (1-5min per test)│
│  - Browser actions    ▓▓▓▓▓▓▓▓                         │
│  - Page loads         ▓▓▓▓                             │
│  - Assertions         ▓▓▓                              │
│                                                        │
│  Cleanup Phase        ▓▓ (5-10s)                       │
│  - Screenshots        ▓                                │
│  - Database rollback  ▓                                │
│  - Session cleanup    ▓                                │
│                                                        │
└────────────────────────────────────────────────────────┘

Typical test duration: 10-30 seconds per test
Smoke tests: 1-2 minutes total
Full E2E suite: 10-15 minutes (100 tests)
Target full suite: 2-3 hours (400+ tests)
```

---

## 🎓 Best Practices Summary

```
✅ DO:
  - Use wait_for/3 instead of Process.sleep/1
  - Tag tests appropriately (@tag :e2e, :smoke, :slow)
  - Take screenshots at key user journey points
  - Assert page load times meet SLA
  - Use descriptive test names
  - Group related tests in describe blocks
  - Clean up database state (automatic via Sandbox)

❌ DON'T:
  - Use async: true (Wallaby limitation)
  - Hard-code timeouts (use constants)
  - Forget to wait for elements
  - Skip authentication when needed
  - Test implementation details
  - Write brittle CSS selectors
```

---

**Created**: 2025-11-27
**Version**: 1.0.0
**Framework**: PrismaticPlatform.E2ECase
**Coverage Target**: 400+ tests, 83% platform

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
