# CLAUDE.md - Prismatic Browser

## Overview

`prismatic_browser` provides browser automation capabilities using headless browsers for web scraping, testing, and OSINT data collection.

## Purpose

- **Web Scraping** - Extract data from dynamic websites
- **Browser Automation** - Simulate user interactions
- **Screenshot Capture** - Visual documentation
- **PDF Generation** - Convert pages to PDF
- **OSINT Collection** - Automated intelligence gathering

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticBrowser` | Main API |
| `PrismaticBrowser.Session` | Browser session management |
| `PrismaticBrowser.Page` | Page interaction |
| `PrismaticBrowser.Pool` | Connection pooling |

## Usage

```elixir
# Start browser session
{:ok, session} = PrismaticBrowser.start_session()

# Navigate and extract
{:ok, page} = PrismaticBrowser.navigate(session, "https://example.com")
{:ok, html} = PrismaticBrowser.get_html(page)
{:ok, text} = PrismaticBrowser.get_text(page, "h1")

# Screenshot
{:ok, png} = PrismaticBrowser.screenshot(page)

# Fill forms
:ok = PrismaticBrowser.fill(page, "#email", "test@example.com")
:ok = PrismaticBrowser.click(page, "#submit")

# Close session
:ok = PrismaticBrowser.close_session(session)
```

## Supported Browsers

- Chromium (default)
- Firefox
- WebKit

## Dependencies

- `playwright` or `wallaby` - Browser automation
- `prismatic_core` - Core utilities

## Testing

```bash
cd apps/prismatic_browser
mix test
```

## Configuration

```elixir
config :prismatic_browser,
  browser: :chromium,
  headless: true,
  pool_size: 5,
  timeout: 30_000
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
