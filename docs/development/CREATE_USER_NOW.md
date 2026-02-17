# ⚡ Create Test User RIGHT NOW

## Step 1: Start Server (if not running)

```bash
cd /Users/korczis/dev/prismatic-platform
iex -S mix phx.server
```

## Step 2: In IEx Console (copy/paste this entire block)

```elixir
PrismaticWeb.Accounts.register_user(%{
  email: "test@example.com",
  password: "TestPassword123!"
})
```

**Expected output**: `{:ok, %PrismaticWeb.Accounts.User{email: "test@example.com", ...}}`

## Step 3: Test Login

1. Open browser: **http://localhost:4000/login**
2. Email: `test@example.com`
3. Password: `TestPassword123!`
4. Click "Sign in to your account"

**Expected**: Redirects to dashboard

---

## If You Get "already taken" Error

User already exists! Just try logging in with the credentials above.

## If You Get Other Errors

Check that:
1. Server is running (`mix phx.server`)
2. Database is migrated (`mix ecto.migrate`)
3. PostgreSQL is running (`brew services list | grep postgresql`)

---

**That's it! You're done. 🎉**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../ghl/README.md)
