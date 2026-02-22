# Prismatic Platform - Login Instructions

## Quick Start

**Access the application at**: http://localhost:4000/login

## Default Admin Credentials

```
Email:    admin@prismatic.local
Password: AdminPassword123!
```

## Login Process

1. **Navigate to Login Page**
   - Open your browser to http://localhost:4000/login
   - You will see the "Sign in to your account" page

2. **Enter Credentials**
   - Email: admin@prismatic.local
   - Password: AdminPassword123!

3. **Click "Sign in"**
   - You will be redirected to /dashboard upon successful authentication

4. **Access Protected Routes**
   - Once logged in, you have full access to all platform features:
     - Dashboard: http://localhost:4000/dashboard
     - System Health: http://localhost:4000/system/health
     - Analytics: http://localhost:4000/analytics
     - LLM Hub: http://localhost:4000/llm-hub
     - OSINT Tools: http://localhost:4000/osint
     - Investigations: http://localhost:4000/investigations
     - MCP Dashboard: http://localhost:4000/mcp
     - Kernel Diagnostics: http://localhost:4000/kernel

## Authentication System

### Technology Stack
- **Framework**: Phoenix LiveView with session-based authentication
- **Password Hashing**: Bcrypt (industry-standard)
- **Session Management**: Phoenix encrypted cookies
- **Authorization**: Role-based access control (RBAC)

### User Roles
- **admin**: Full system access (the test user has this role)
- **analyst**: Read and write reports
- **viewer**: Read-only access
- **agent**: Agent management access

### Security Features
1. **Password Requirements**:
   - Minimum 12 characters
   - At least one lowercase letter
   - At least one uppercase letter
   - At least one digit or punctuation character

2. **Session Security**:
   - Encrypted session tokens
   - Automatic session expiration
   - CSRF protection enabled
   - Secure cookie flags (HttpOnly, Secure)

3. **Authentication Flow**:
   ```
   User enters credentials → Bcrypt verification → Session token generation
   → Encrypted token stored in cookie → User redirected to dashboard
   ```

## Creating Additional Users

### Method 1: Using Mix Task
```bash
# Create a new admin user
mix run -e '
  alias PrismaticWeb.Accounts
  {:ok, user} = Accounts.register_user(%{
    email: "your.email@example.com",
    password: "YourSecurePassword123!"
  })
  admin_role = PrismaticWeb.Repo.get_by!(PrismaticWeb.Accounts.Role, name: :admin)
  {:ok, _} = Accounts.assign_role(user, admin_role)
  IO.puts("Created user: #{user.email}")
'
```

### Method 2: Using Elixir Script
Create a file `create_user.exs`:
```elixir
alias PrismaticWeb.Accounts
alias PrismaticWeb.Accounts.Role
alias PrismaticWeb.Repo

# User details
email = "newuser@example.com"
password = "SecurePassword123!"

# Create user
{:ok, user} = Accounts.register_user(%{
  email: email,
  password: password
})

# Assign role (admin, analyst, viewer, or agent)
role = Repo.get_by!(Role, name: :analyst)
{:ok, _binding} = Accounts.assign_role(user, role)

IO.puts("Created user: #{email} with role: #{role.name}")
```

Run with: `mix run create_user.exs`

## Troubleshooting

### Issue: "Invalid email or password"
**Solution**: Verify credentials are exactly:
- Email: `admin@prismatic.local` (lowercase, no typos)
- Password: `AdminPassword123!` (case-sensitive, include exclamation)

### Issue: Login page not loading
**Solution**: Ensure Phoenix server is running:
```bash
# Check if server is running
lsof -i :4000

# Start server if not running
mix phx.server
```

### Issue: Redirected to login after authentication
**Possible Causes**:
1. Session token not properly stored
2. Browser cookies disabled
3. RequireAuthenticatedUser plug misconfiguration

**Solution**:
```bash
# Check browser console for errors
# Enable cookies in browser settings
# Verify router.ex has correct authentication configuration
```

### Issue: Database connection errors
**Solution**:
```bash
# Verify database is running
mix ecto.migrate

# Reset database if needed
mix ecto.drop && mix ecto.create && mix ecto.migrate
```

## Implementation Details

### File Locations
- **Login LiveView**: `apps/prismatic_web/lib/prismatic_web/live/auth/login_live.ex`
- **Accounts Context**: `apps/prismatic_web/lib/prismatic_web/accounts.ex`
- **User Schema**: `apps/prismatic_web/lib/prismatic_web/accounts/user.ex`
- **Auth Plug**: `apps/prismatic_web/lib/prismatic_web/plugs/require_authenticated_user.ex`
- **Router Config**: `apps/prismatic_web/lib/prismatic_web/router.ex`

### Authentication Flow (Technical)
```elixir
# 1. User submits login form
LoginLive.handle_event("login", %{"email" => email, "password" => password}, socket)

# 2. Verify credentials
Accounts.get_user_by_email_and_password(email, password)
# -> Bcrypt.verify_pass(password, hashed_password)

# 3. Generate session token
token = Accounts.generate_user_session_token(user)
# -> {token, user_token} = UserToken.build_session_token(user)

# 4. Store in LiveView session
socket = Phoenix.LiveView.put_session(socket, :user_token, token)

# 5. Redirect to dashboard
push_navigate(socket, to: "/dashboard")
```

### Protected Routes
Routes require authentication via `:secure_authenticated_browser` pipeline:
- All routes under `/dashboard/*`
- All routes under `/ops/*`
- All routes under `/investigations/*`
- System health dashboards
- Analytics pages
- MCP management interfaces

### Public Routes
Available without authentication:
- `/login` - Login page
- `/` - Landing page (redirects if authenticated)

## Database Schema

### Users Table
```sql
CREATE TABLE users (
  id UUID PRIMARY KEY,
  email VARCHAR(160) UNIQUE NOT NULL,
  hashed_password VARCHAR(255) NOT NULL,
  password_reset_required BOOLEAN DEFAULT false,
  confirmed_at TIMESTAMP,
  inserted_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);
```

### Roles Table
```sql
CREATE TABLE roles (
  id UUID PRIMARY KEY,
  name VARCHAR(50) UNIQUE NOT NULL,
  description TEXT,
  inserted_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);
```

### Role Bindings Table
```sql
CREATE TABLE role_bindings (
  id UUID PRIMARY KEY,
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  role_id UUID REFERENCES roles(id) ON DELETE CASCADE,
  inserted_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL,
  UNIQUE(user_id, role_id)
);
```

## Session Management

### Session Token Storage
- **Location**: Encrypted Phoenix session cookie
- **Name**: `_prismatic_web_key`
- **Lifetime**: Browser session (default)
- **Security**: HttpOnly, Secure (in production), SameSite=Lax

### Token Verification
```elixir
# On each protected request
token = get_session(conn, :user_token)
user = Accounts.get_user_by_session_token(token)

# Uses ETS caching for performance
# Cache hit: ~0.05ms, Cache miss: ~1.5ms (with DB query)
```

### Logout
To logout:
1. Send DELETE request to `/logout`
2. Or clear session cookie manually
3. Redirects to login page

## Password Reset (Future Feature)

Currently not implemented, but the infrastructure exists:
- `UserToken.build_email_token/2` for reset tokens
- `Accounts.reset_user_password/2` for password updates
- Email notification support via `UserNotifier`

## Security Best Practices

1. **Never commit passwords** to version control
2. **Use environment variables** for production credentials
3. **Enable HTTPS** in production (SSL/TLS)
4. **Implement rate limiting** for login attempts
5. **Monitor authentication logs** for suspicious activity
6. **Rotate session secrets** periodically
7. **Use strong passwords** (12+ characters, mixed case, numbers, symbols)

## Additional Resources

- **Phoenix Authentication Guide**: https://hexdocs.pm/phoenix/authentication.html
- **Bcrypt Documentation**: https://hexdocs.pm/bcrypt_elixir/
- **Phoenix LiveView Security**: https://hexdocs.pm/phoenix_live_view/security-model.html

---

**Last Updated**: 2025-10-11
**Test User Created**: admin@prismatic.local
**Status**: ✅ Working and tested

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
