# ⚡ ChatGPT Quick Start - 2 Minutes to Productive

## 🚀 Start Coding (Copy/Paste These Commands)

```bash
# 1. Start server
cd /Users/korczis/dev/prismatic-platform
iex -S mix phx.server
```

**Wait for**: `[info] Running PrismaticWeb.Endpoint` message

```bash
# 2. In IEx console (inside the running server):
PrismaticWeb.Accounts.register_user(%{email: "dev@test.com", password: "DevPassword123!"})
```

## ✅ Verify It Works

1. Open: **http://localhost:4000/login**
2. Login: `dev@test.com` / `DevPassword123!`
3. Should redirect to dashboard

## 📁 Key Files You'll Edit Most

```
apps/prismatic_web/lib/prismatic_web/
├── live/              # LiveView pages (most UI work here)
├── controllers/       # HTTP controllers
├── components/        # Reusable UI components
└── accounts.ex        # User management functions

apps/prismatic/lib/prismatic/
├── llm/              # LLM integration
├── agents/           # Agent system
├── osint/            # OSINT features
└── [domain folders]  # Other business logic
```

## 🛠️ Most Used Commands

```bash
# Format code before committing
mix format

# Run tests
mix test

# Database reset (if needed)
mix ecto.drop && mix ecto.create && mix ecto.migrate

# Check what changed
git status
git diff
```

## 📚 When You Need More Info

1. **Project overview**: Read `/CLAUDE.md`
2. **All documentation**: See `.claude/KNOWLEDGE_INDEX.md`
3. **MCP coordination**: See `.claude/mcp/MCP-USAGE-GUIDE.md`

## ⚠️ Current Gotchas

- **Warnings during compile**: Ignore them (non-breaking)
- **TimescaleDB not installed**: OK (it's optional)
- **Uncommitted changes**: Commit them first (see CHATGPT_HANDOFF.md)

## 🎯 Your First Task Suggestions

**Easy Wins**:
1. Add a new field to User model
2. Create a simple LiveView page
3. Fix one compilation warning
4. Write a test for existing code

**Read First**:
- `/CLAUDE.md` - 10 min read, worth it
- `/CHATGPT_HANDOFF.md` - Full handoff details

---

**You're ready! Go build something. 🚀**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
