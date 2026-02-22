# E2E Tests Quick Start Guide

## 🚀 Quick Start (5 Minutes)

### 1. Install ChromeDriver

```bash
# macOS
brew install chromedriver

# Verify installation
chromedriver --version
```

### 2. Setup Database

```bash
# From project root
MIX_ENV=test mix ecto.create
MIX_ENV=test mix ecto.migrate
```

### 3. Install Dependencies

```bash
# From project root
mix deps.get
```

### 4. Run Tests

```bash
# Run all dashboard E2E tests
mix test test/prismatic_web/e2e/dashboard_e2e_test.exs

# Run with visible browser (see it in action!)
WALLABY_HEADLESS=false mix test test/prismatic_web/e2e/dashboard_e2e_test.exs

# Run and save screenshots on failure
WALLABY_SCREENSHOT_ON_FAILURE=true mix test test/prismatic_web/e2e/dashboard_e2e_test.exs
```

## 📊 Test Coverage

**51 comprehensive E2E tests** covering:

- ✅ Dashboard navigation and layout
- ✅ Real-time data updates (WebSocket)
- ✅ Adapter management workflows
- ✅ Interactive elements (buttons, links, modals)
- ✅ Chart rendering and updates
- ✅ Error handling and edge cases
- ✅ System metrics display
- ✅ Responsive design
- ✅ Performance benchmarks

## 🎯 Common Commands

```bash
# Run all E2E tests
mix test --only e2e

# Run specific test line
mix test test/prismatic_web/e2e/dashboard_e2e_test.exs:123

# Run with trace (verbose output)
mix test test/prismatic_web/e2e/dashboard_e2e_test.exs --trace

# Run in visible browser (non-headless)
WALLABY_HEADLESS=false mix test --only e2e
```

## 🐛 Troubleshooting

### ChromeDriver not found
```bash
brew install chromedriver
xattr -d com.apple.quarantine $(which chromedriver)
```

### Port 4002 in use
```bash
lsof -ti:4002 | xargs kill -9
```

### Database connection failed
```bash
brew services start postgresql
MIX_ENV=test mix ecto.create
```

## 📚 Full Documentation

- **Comprehensive Guide:** `README.md`
- **Implementation Details:** `IMPLEMENTATION_SUMMARY.md`
- **Test File:** `dashboard_e2e_test.exs`

## 🎨 Test Structure Example

```elixir
feature "user views dashboard", %{session: session} do
  session
  |> visit("/dashboard")
  |> assert_has(css("h1", text: "Dashboard"))
  |> click(button("Refresh"))
  |> assert_has(css("[role='alert']", text: "Success"))
end
```

## ✅ Verification Checklist

Before running tests, ensure:

- [ ] ChromeDriver installed and in PATH
- [ ] PostgreSQL running
- [ ] Test database created and migrated
- [ ] Dependencies installed (`mix deps.get`)
- [ ] Assets compiled (`mix assets.build`)

## 🔧 Quick Fixes

### Reset Test Environment
```bash
MIX_ENV=test mix ecto.reset
mix clean
mix deps.get
mix compile
```

### Clear Screenshots
```bash
rm -rf tmp/wallaby_screenshots/*
```

### Rebuild Assets
```bash
cd apps/prismatic_web
mix assets.build
```

## 📈 Expected Output

```
Finished in 4.5 minutes (120 seconds)
51 features, 0 failures

Randomized with seed 123456
```

## 🎉 Success!

If all tests pass, you have successfully verified:
- Dashboard page loads correctly
- Real-time updates work
- User interactions function properly
- Charts render correctly
- Error handling is robust
- Performance is acceptable

---

**Need Help?** See `README.md` for detailed documentation or `IMPLEMENTATION_SUMMARY.md` for technical details.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
