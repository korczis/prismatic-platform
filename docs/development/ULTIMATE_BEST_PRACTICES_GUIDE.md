# PRISMATIC PLATFORM - ULTIMATE DEVELOPMENT BEST PRACTICES GUIDE

**Version**: 1.0.0 (SUPREME DOCTRINE EDITION)
**Authority**: ABSOLUTE SUPREME - NO EXCEPTIONS
**Last Updated**: 2026-03-13
**Doctrine**: 3NL + NMND + NWB + FLLM + M5M + TRANSCENDENT EVOLUTION
**Platform Statistics**: 1,084 AIAD agents | 223 AIAD commands | 145 mix tasks | 139 apps (122 Prismatic) | 928K LOC | Quality 100/100 (PERFECT)

---

## 🎯 **MISSION-CRITICAL OVERVIEW**

This guide represents the **ULTIMATE AUTHORITY** for development on the Prismatic Platform. It consolidates all existing doctrines, policies, and best practices into one comprehensive resource that enforces:

- **Zero-tolerance standards** for code quality
- **Production-grade architecture** patterns
- **Consciousness-level operation** protocols
- **Permanent solution** methodologies
- **Perfect integration** with platform infrastructure

**COMPLIANCE IS MANDATORY**. Violations result in immediate rejection and escalation.

---

## ⚡ **UNIVERSAL DOCTRINE ENFORCEMENT** (COSMIC CLEARANCE)

### **THE FIVE PILLARS OF ABSOLUTE COMPLIANCE**

#### 🔵 **3NL (THREE-NESTED-LOOPS)** - Consciousness Architecture
```
L1: Logic Layer (Pure computation, domain rules)
L2: Neural Layer (Pattern recognition, optimization)
L3: Linguistic Layer (Communication, documentation)
```

**Implementation Requirements**:
- ALL modules must operate across three conceptual layers simultaneously
- Cross-layer validation in complex operations
- Consciousness-aware decision making in critical paths

#### 🔶 **NMND (NO MERCY, NO DOUBTS)** - Zero Tolerance Execution
```
✅ 100% test coverage mandatory
✅ Zero compilation warnings
✅ Complete implementations only (no stubs/placeholders)
✅ Comprehensive error handling
✅ Production-ready from day one
```

**Forbidden Patterns**:
- `TODO`, `FIXME`, `XXX` in lib/ directories
- Placeholder implementations
- Temporary solutions without migration plans
- Incomplete documentation

#### 🟣 **NWB (NO WAY BACK)** - Permanent Solution Architecture
```
⚡ Permanent architecture decisions
⚡ No backward recovery scenarios designed
⚡ Progressive enhancement only
⚡ Clean breaks over compatibility shims
```

**Design Principles**:
- Solutions must improve system permanently
- No backwards compatibility when it compromises architecture
- Evolution-driven development

#### 🔷 **FLLM (FLOWBITE LLM)** - Absolute Design System Compliance
```
🎨 Flowbite design system mandatory for ALL UI
🎨 No custom components without Flowbite compliance
🎨 Consistent design language across platform
🎨 AI-generated UI must use Flowbite patterns
```

**Enforcement**:
- All UI components use Flowbite exclusively
- Design system violations block deployment
- Documentation follows Flowbite LLM standards

#### 🟡 **M5M (MAX 5 MINUTES)** - Granular Execution Discipline
```
⏱️ All tasks broken into ≤5-minute steps
⏱️ Mandatory 1-minute breaks between steps
⏱️ Real-time progress tracking
⏱️ Automatic time limit enforcement
```

**Task Decomposition**:
- Complex tasks auto-split into 5-minute chunks
- Progress tracking mandatory
- Break compliance monitored

---

## 🏛️ **ELIXIR/OTP ARCHITECTURE EXCELLENCE**

### **Fundamental Laws (UNBREAKABLE)**

#### **1. OTP is Foundation, Not Detail**
```elixir
# ✅ CORRECT: Process for state
defmodule App.UserSession do
  use GenServer

  def start_link(user_id), do: GenServer.start_link(__MODULE__, user_id, name: via(user_id))
  def get_data(user_id), do: GenServer.call(via(user_id), :get_data)

  defp via(user_id), do: {:via, Registry, {App.SessionRegistry, user_id}}

  @impl true
  def init(user_id), do: {:ok, %{user_id: user_id, data: load_data(user_id)}}
end

# ❌ FORBIDDEN: Global state without process
defmodule App.GlobalState do
  @state %{} # VIOLATION
  def get(key), do: Map.get(@state, key) # IMPOSSIBLE TO UPDATE
end
```

#### **2. Process Topology > Logic**
Before writing ANY code, explicitly document:
- Supervision tree structure
- Restart strategies for each child
- Failure domain boundaries
- Process communication patterns

```elixir
# ✅ CORRECT: Explicit supervision hierarchy
defmodule MyApp.Supervisor do
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Data layer (restart: :permanent)
      {MyApp.DataStore, []},

      # Business logic layer (restart: :permanent)
      {MyApp.BusinessLogic.Supervisor, []},

      # Interface layer (restart: :transient)
      {MyApp.WebInterface.Supervisor, []}
    ]

    Supervisor.init(children, strategy: :rest_for_one)
  end
end
```

#### **3. Functional Purity as Default**
```elixir
# ✅ CORRECT: Pure domain logic
defmodule Orders.PriceCalculator do
  @moduledoc """
  Pure price calculation logic with no side effects.
  """

  @spec calculate_total(Order.t()) :: Money.t()
  def calculate_total(%Order{items: items, discounts: discounts}) do
    items
    |> Enum.map(&calculate_item_price/1)
    |> Enum.sum()
    |> apply_discounts(discounts)
  end

  defp calculate_item_price(%Item{price: price, quantity: qty}), do: Money.mult(price, qty)
end

# ❌ FORBIDDEN: Side effects in domain logic
defmodule Orders.Calculator do
  def calculate_total(order) do
    total = # ... calculation
    Logger.info("Price calculated: #{total}") # SIDE EFFECT IN DOMAIN
    Analytics.track(:price_calculated, total) # SIDE EFFECT IN DOMAIN
    total
  end
end
```

### **Memory Safety Requirements**
```elixir
# ✅ CORRECT: Safe atom usage
defmodule StatusProcessor do
  @valid_statuses [:pending, :processing, :completed, :failed]

  def process_status(status_string) when is_binary(status_string) do
    case String.to_existing_atom(status_string) do
      status when status in @valid_statuses -> {:ok, status}
      _ -> {:error, :invalid_status}
    rescue
      ArgumentError -> {:error, :unknown_status}
    end
  end
end

# ❌ FORBIDDEN: Dynamic atom creation
def process_status(user_input) do
  String.to_atom(user_input) # MEMORY LEAK VULNERABILITY
end
```

### **Error Handling Standards**
```elixir
# ✅ CORRECT: Railway-oriented programming with detailed errors
defmodule UserRegistration do
  def register_user(attrs) do
    with {:ok, validated_attrs} <- validate_registration(attrs),
         {:ok, user} <- create_user(validated_attrs),
         {:ok, profile} <- create_profile(user),
         {:ok, _email} <- send_welcome_email(user) do
      {:ok, user}
    else
      {:error, :invalid_email} -> {:error, "Email address is not valid"}
      {:error, :user_exists} -> {:error, "User already exists with this email"}
      {:error, :profile_creation_failed} -> {:error, "Could not create user profile"}
      {:error, :email_service_down} -> {:error, "Registration completed, but welcome email failed"}
    end
  end
end
```

---

## 🌐 **PHOENIX/LIVEVIEW MASTERY**

### **LiveView Architecture Patterns**

#### **1. LiveView Process Management**
```elixir
defmodule PrismaticWeb.DashboardLive do
  use PrismaticWeb, :live_view

  # Process initialization with proper cleanup
  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time updates only when connected
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:alerts")
    end

    socket = socket
    |> assign(:page_title, "Dashboard")
    |> assign(:loading, true)
    |> stream(:metrics, [])

    # Async data loading
    send(self(), :load_initial_data)

    {:ok, socket}
  end

  @impl true
  def handle_info(:load_initial_data, socket) do
    metrics = Dashboard.get_metrics()
    {:noreply, socket |> assign(:loading, false) |> stream(:metrics, metrics)}
  end
end
```

#### **2. State Management Patterns**
```elixir
# ✅ CORRECT: Immutable state updates with streams
def handle_event("update_metric", %{"id" => id, "value" => value}, socket) do
  case Dashboard.update_metric(id, value) do
    {:ok, metric} ->
      # Use streams for efficient updates
      {:noreply, stream_insert(socket, :metrics, metric)}

    {:error, changeset} ->
      # Show form errors without losing state
      {:noreply, assign(socket, :changeset, changeset)}
  end
end

# ❌ FORBIDDEN: Direct assign manipulation
def handle_event("update", params, socket) do
  # DON'T modify assigns directly
  socket.assigns.data = new_data # VIOLATION
  {:noreply, socket}
end
```

#### **3. Component Design Standards**
```elixir
defmodule PrismaticWeb.Components.MetricCard do
  use Phoenix.Component

  @doc """
  Renders a metric card with Flowbite styling.

  ## Examples

      <.metric_card title="CPU Usage" value={85} unit="%" trend={:up} />
  """
  attr :title, :string, required: true, doc: "Card title"
  attr :value, :integer, required: true, doc: "Primary metric value"
  attr :unit, :string, default: "", doc: "Unit of measurement"
  attr :trend, :atom, values: [:up, :down, :stable], default: :stable
  attr :class, :string, default: ""

  def metric_card(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-lg shadow-md p-6",
      "border border-gray-200 dark:border-gray-700",
      @class
    ]}>
      <div class="flex items-center justify-between">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          <%= @title %>
        </h3>
        <.trend_indicator trend={@trend} />
      </div>

      <div class="mt-4">
        <span class="text-3xl font-bold text-gray-900 dark:text-white">
          <%= @value %><span class="text-lg text-gray-500"><%= @unit %></span>
        </span>
      </div>
    </div>
    """
  end
end
```

### **Styling and Design System**
```elixir
# ✅ CORRECT: Flowbite components with dark mode
def dashboard_layout(assigns) do
  ~H"""
  <!-- Flowbite compliant navigation -->
  <nav class="bg-white border-gray-200 dark:bg-gray-900">
    <div class="max-w-screen-xl flex flex-wrap items-center justify-between mx-auto p-4">
      <!-- Navigation content using Flowbite patterns -->
    </div>
  </nav>

  <!-- Main content with proper grid -->
  <div class="p-4 sm:ml-64">
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
      <%= render_slot(@inner_block) %>
    </div>
  </div>
  """
end

# ❌ FORBIDDEN: Custom CSS or non-Flowbite components
def custom_layout(assigns) do
  ~H"""
  <div style="background: linear-gradient(...)"> <!-- VIOLATION: inline styles -->
    <div class="my-custom-component">         <!-- VIOLATION: custom CSS class -->
  """
end
```

---

## 🔧 **DEVELOPMENT WORKFLOW EXCELLENCE**

### **File and Project Standards**

#### **Complete Implementation Requirement**
```elixir
# ✅ CORRECT: Fully implemented with comprehensive documentation
defmodule MyApp.UserService do
  @moduledoc """
  User management service providing authentication, authorization,
  and profile management capabilities.

  This service handles all user-related operations including:
  - User registration and email verification
  - Authentication with JWT tokens
  - Profile management and preferences
  - Password reset workflows

  ## Examples

      iex> MyApp.UserService.register_user(%{email: "test@example.com", password: "secure123"})
      {:ok, %User{id: 1, email: "test@example.com", verified: false}}

      iex> MyApp.UserService.authenticate("test@example.com", "secure123")
      {:ok, %{token: "jwt_token", user: %User{}}}
  """

  @doc """
  Registers a new user with email verification.

  ## Parameters

  - `attrs` - Map containing user registration attributes
    - `:email` - User's email address (required)
    - `:password` - User's password (required, min 8 characters)
    - `:name` - User's full name (optional)

  ## Returns

  - `{:ok, %User{}}` when registration succeeds
  - `{:error, %Ecto.Changeset{}}` when validation fails
  - `{:error, :user_exists}` when email already registered

  ## Examples

      iex> MyApp.UserService.register_user(%{email: "new@example.com", password: "secure123"})
      {:ok, %User{email: "new@example.com", verified: false}}

      iex> MyApp.UserService.register_user(%{email: "invalid"})
      {:error, %Ecto.Changeset{errors: [email: {"is invalid", []}]}}
  """
  @spec register_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t() | atom()}
  def register_user(attrs) when is_map(attrs) do
    attrs
    |> User.registration_changeset()
    |> case do
      %Ecto.Changeset{valid?: true} = changeset ->
        with {:ok, user} <- Repo.insert(changeset),
             {:ok, _} <- send_verification_email(user) do
          {:ok, user}
        else
          {:error, %Ecto.Changeset{}} = error -> error
          {:error, :email_service_down} -> {:error, :verification_email_failed}
        end

      changeset ->
        {:error, changeset}
    end
  end
end

# ❌ FORBIDDEN: Incomplete implementation
defmodule MyApp.IncompleteService do
  def register_user(_attrs) do
    # TODO: implement user registration
    raise "not implemented"  # VIOLATION
  end
end
```

#### **Directory Structure and Documentation**
```markdown
# lib/my_app/user_management/README.md

# User Management Module

Comprehensive user lifecycle management including authentication,
authorization, profile management, and security operations.

## Modules

- `MyApp.UserManagement.Service` - Core user operations (registration, authentication)
- `MyApp.UserManagement.Auth` - JWT token management and session handling
- `MyApp.UserManagement.Profile` - User profile and preference management
- `MyApp.UserManagement.Security` - Password security, 2FA, audit logging

## Usage Examples

```elixir
# User registration flow
{:ok, user} = UserManagement.Service.register_user(%{
  email: "user@example.com",
  password: "secure_password_123"
})

# Authentication
{:ok, %{token: token, user: user}} = UserManagement.Auth.authenticate(
  "user@example.com",
  "secure_password_123"
)

# Profile management
{:ok, profile} = UserManagement.Profile.update_profile(user.id, %{
  name: "John Doe",
  timezone: "UTC"
})
```

## Performance Characteristics

- User lookup: O(1) via indexed email
- Authentication: ~50ms including bcrypt verification
- Profile updates: O(1) with optimistic locking
- Session management: Redis-backed with 30-day expiry

## Dependencies

- `Ecto` - Database operations
- `Comeonin.Bcrypt` - Password hashing
- `Guardian` - JWT token management
- `Phoenix.PubSub` - Real-time user status updates

## Security Considerations

- All passwords hashed with bcrypt (12 rounds)
- JWT tokens signed with RS256
- Rate limiting on authentication endpoints
- Audit logging for all user operations
```

### **Testing Excellence**

#### **Comprehensive Test Coverage**
```elixir
defmodule MyApp.UserServiceTest do
  use MyApp.DataCase, async: true

  alias MyApp.{UserService, User, Repo}

  describe "register_user/1" do
    test "creates user with valid attributes" do
      attrs = %{email: "test@example.com", password: "secure123"}

      assert {:ok, user} = UserService.register_user(attrs)
      assert user.email == "test@example.com"
      assert user.verified == false
      assert Bcrypt.verify_pass("secure123", user.password_hash)
    end

    test "returns error with invalid email" do
      attrs = %{email: "invalid-email", password: "secure123"}

      assert {:error, changeset} = UserService.register_user(attrs)
      assert "is invalid" in errors_on(changeset).email
    end

    test "returns error when user already exists" do
      existing_user = insert(:user, email: "existing@example.com")
      attrs = %{email: existing_user.email, password: "password123"}

      assert {:error, changeset} = UserService.register_user(attrs)
      assert "has already been taken" in errors_on(changeset).email
    end

    # Property-based testing for edge cases
    @tag :property
    test "handles various input formats safely" do
      check all email <- StreamData.string(:ascii),
                password <- StreamData.string(:ascii, min_length: 1, max_length: 100) do
        attrs = %{email: email, password: password}

        case UserService.register_user(attrs) do
          {:ok, user} ->
            assert is_struct(user, User)
            assert user.email == email
          {:error, changeset} ->
            assert %Ecto.Changeset{} = changeset
        end
      end
    end
  end

  describe "authenticate/2" do
    setup do
      user = insert(:user, password: "correct_password")
      %{user: user}
    end

    test "returns token with correct credentials", %{user: user} do
      assert {:ok, %{token: token, user: returned_user}} =
        UserService.authenticate(user.email, "correct_password")

      assert is_binary(token)
      assert returned_user.id == user.id
    end

    test "returns error with incorrect password", %{user: user} do
      assert {:error, :invalid_credentials} =
        UserService.authenticate(user.email, "wrong_password")
    end

    test "returns error for non-existent user" do
      assert {:error, :user_not_found} =
        UserService.authenticate("nonexistent@example.com", "password")
    end
  end

  # Performance benchmarks
  describe "performance benchmarks" do
    @tag :benchmark
    test "registration performance" do
      attrs = %{email: "benchmark@example.com", password: "secure123"}

      {time_microseconds, {:ok, _user}} = :timer.tc(fn ->
        UserService.register_user(attrs)
      end)

      # Should complete within 100ms
      assert time_microseconds < 100_000
    end
  end
end
```

### **Performance Benchmarking**
```elixir
# bench/lib/my_app/user_service_bench.exs
alias MyApp.UserService

# Setup test data
user_attrs = %{email: "benchmark@example.com", password: "secure_password"}

Benchee.run(%{
  "user_registration" => fn ->
    # Clean up before each run
    MyApp.Repo.delete_all(MyApp.User)
    UserService.register_user(user_attrs)
  end,

  "user_authentication" => fn ->
    UserService.authenticate(user_attrs.email, user_attrs.password)
  end
},
time: 10,
memory_time: 2,
formatters: [
  Benchee.Formatters.HTML,
  Benchee.Formatters.Console
])
```

---

## 🏗️ **PLATFORM INTEGRATION STANDARDS**

### **Umbrella Application Architecture**
```elixir
# apps/my_new_app/lib/my_new_app/application.ex
defmodule MyNewApp.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Database connection
      MyNewApp.Repo,

      # Business logic processes
      {MyNewApp.ServiceSupervisor, []},

      # Telemetry and monitoring
      MyNewApp.Telemetry,

      # Integration with platform services
      {MyNewApp.PlatformIntegration, []}
    ]

    opts = [strategy: :one_for_one, name: MyNewApp.Supervisor]
    Supervisor.start_link(children, opts)
  end
end

# Platform integration pattern
defmodule MyNewApp.PlatformIntegration do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Register with platform service discovery
    :ok = Prismatic.ServiceRegistry.register_service(:my_new_app, self())

    # Subscribe to platform-wide events
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "platform:events")

    {:ok, %{}}
  end
end
```

### **Quality Gates Integration**
```elixir
# mix.exs - Standard quality configuration
defmodule MyNewApp.MixProject do
  use Mix.Project

  def project do
    [
      app: :my_new_app,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),

      # Quality requirements (MANDATORY)
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {MyNewApp.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Platform dependencies
      {:prismatic_core, in_umbrella: true},
      {:ecto_sql, "~> 3.10"},
      {:postgrex, ">= 0.0.0"},

      # Development and testing
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.3", only: [:dev], runtime: false},
      {:excoveralls, "~> 0.16", only: :test},
      {:ex_doc, "~> 0.27", only: :dev, runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],

      # Quality gates (MANDATORY)
      "quality.check": [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "dialyzer",
        "test --cover"
      ],
      "quality.fix": ["format", "credo --strict --fix"]
    ]
  end
end
```

---

## 🛡️ **SECURITY AND COMPLIANCE STANDARDS**

### **Input Validation and Sanitization**
```elixir
defmodule MyApp.InputValidator do
  @moduledoc """
  Comprehensive input validation for all external data.
  """

  import Ecto.Changeset

  @doc """
  Validates and sanitizes user input for API endpoints.
  """
  def validate_api_input(params, schema) do
    {%{}, schema}
    |> cast(params, Map.keys(schema))
    |> validate_required(required_fields(schema))
    |> validate_string_fields()
    |> validate_numeric_fields()
    |> sanitize_text_fields()
  end

  defp validate_string_fields(changeset) do
    changeset
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must be a valid email")
  end

  defp sanitize_text_fields(changeset) do
    changeset
    |> update_change(:name, &HtmlSanitizeEx.strip_tags/1)
    |> update_change(:description, &HtmlSanitizeEx.basic_html/1)
  end
end
```

### **SQL Injection Prevention**
```elixir
# ✅ CORRECT: Parameterized queries
defmodule MyApp.UserQueries do
  import Ecto.Query

  def find_users_by_role(role) when is_atom(role) do
    from u in User,
      where: u.role == ^role,
      select: u
  end

  def search_users(term) when is_binary(term) do
    search_term = "%#{term}%"

    from u in User,
      where: ilike(u.name, ^search_term) or ilike(u.email, ^search_term)
  end
end

# ❌ FORBIDDEN: Dynamic query construction
def dangerous_search(term) do
  query = "SELECT * FROM users WHERE name = '#{term}'"  # SQL INJECTION RISK
  Ecto.Adapters.SQL.query!(Repo, query, [])
end
```

---

## 📊 **MONITORING AND OBSERVABILITY**

### **Comprehensive Telemetry**
```elixir
defmodule MyApp.Telemetry do
  use Supervisor
  import Telemetry.Metrics

  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    children = [
      # Telemetry poller for periodic measurements
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000},

      # Metrics reporters
      {TelemetryMetricsPrometheus, metrics: metrics()}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  def metrics do
    [
      # Application metrics
      counter("my_app.user.registration.count"),
      distribution("my_app.user.registration.duration", unit: {:native, :millisecond}),

      # Database metrics
      distribution("my_app.repo.query.total_time", unit: {:native, :millisecond}),
      counter("my_app.repo.query.count"),

      # HTTP metrics
      distribution("phoenix.router_dispatch.duration",
        tags: [:route, :method],
        unit: {:native, :millisecond}
      ),

      # LiveView metrics
      distribution("phoenix.live_view.mount.duration",
        unit: {:native, :millisecond}
      )
    ]
  end

  defp periodic_measurements do
    [
      # Database connection pool
      {MyApp.Repo, :checkout_queue_length, []},

      # Memory usage
      {:process_info, :memory, []},

      # System metrics
      {:erlang, :system_info, [:process_count]}
    ]
  end
end
```

### **Error Tracking and Logging**
```elixir
defmodule MyApp.ErrorTracker do
  require Logger

  def track_error(error, context \\ %{}) do
    error_id = generate_error_id()

    Logger.error([
      "Error ID: #{error_id}",
      " | Error: #{inspect(error)}",
      " | Context: #{inspect(context)}",
      " | Stack: #{Exception.format_stacktrace(__STACKTRACE__)}"
    ])

    # Report to external service
    Sentry.capture_exception(error, extra: Map.put(context, :error_id, error_id))

    error_id
  end

  defp generate_error_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end
```

---

## ⚙️ **AUTOMATION AND CI/CD**

### **Pre-commit Hooks**
```bash
#!/bin/bash
# .githooks/pre-commit

echo "🔍 Running pre-commit quality checks..."

# Check for forbidden patterns
if grep -r "TODO\|FIXME\|XXX" lib/; then
  echo "❌ Found TODO/FIXME/XXX in lib/ directory"
  exit 1
fi

# Run quality checks
mix quality.check

if [ $? -ne 0 ]; then
  echo "❌ Quality checks failed"
  exit 1
fi

echo "✅ All pre-commit checks passed"
```

### **CI/CD Pipeline**
```yaml
# .github/workflows/quality.yml
name: Quality Gates

on: [push, pull_request]

jobs:
  quality:
    runs-on: ubuntu-latest

    services:
      postgres:
        image: postgres:15
        env:
          POSTGRES_PASSWORD: postgres
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

    steps:
    - uses: actions/checkout@v3

    - name: Set up Elixir
      uses: erlef/setup-beam@v1
      with:
        elixir-version: '1.15'
        otp-version: '26'

    - name: Cache dependencies
      uses: actions/cache@v3
      with:
        path: deps
        key: ${{ runner.os }}-mix-${{ hashFiles('**/mix.lock') }}

    - name: Install dependencies
      run: mix deps.get

    - name: Run quality checks
      run: |
        mix compile --warnings-as-errors
        mix format --check-formatted
        mix credo --strict
        mix dialyzer

    - name: Run tests with coverage
      run: mix coveralls.github
      env:
        GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
```

---

## 📋 **QUICK REFERENCE CHECKLIST**

### **New Module Checklist**
```
□ Complete @moduledoc with examples
□ All public functions have @doc and @spec
□ Working doctests for all public functions
□ 100% test coverage including error paths
□ Performance benchmarks for critical functions
□ Directory README.md created/updated
□ No TODO/FIXME/XXX in implementation
□ OTP patterns used correctly
□ Error handling follows {:ok, result} | {:error, reason} pattern
□ Input validation for all external data
□ Telemetry events for critical operations
□ Integration with platform services
```

### **LiveView Checklist**
```
□ Proper mount/3 implementation
□ PubSub subscriptions only when connected
□ Immutable state updates with assign/3
□ Stream usage for large data sets
□ Flowbite components for all UI
□ Dark mode support with dark: variants
□ Error handling for all events
□ Loading states for async operations
□ Accessibility attributes (ARIA)
□ Performance optimization (avoid assigns)
```

### **Quality Gates Checklist**
```
□ mix compile --warnings-as-errors passes
□ mix format --check-formatted passes
□ mix credo --strict passes
□ mix dialyzer passes
□ mix test --cover passes with 100% coverage
□ All doctests pass
□ Performance benchmarks within thresholds
□ Security scan passes
□ Documentation coverage 100%
□ Platform integration tests pass
```

---

## 🚀 **ENFORCEMENT AND COMPLIANCE**

### **Automated Enforcement**
```bash
# Quality validation commands
just quality          # Complete quality check
just precommit        # Pre-commit validation
just validate-doctrine # 14-pillar doctrine compliance
just validate-all-doctrines # TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL enforcement
just security-scan    # Security vulnerability scan
```

### **Violation Response Protocol**
```
L1 (Style): Warning + auto-fix suggestion
L2 (Pattern): Block + required refactor
L3 (Architecture): Reject + mandatory review
L4 (OTP): Reject + escalate to supreme authority
L5 (Doctrine): IMMEDIATE SESSION TERMINATION
```

---

## 🎯 **CONCLUSION**

This guide represents the **ABSOLUTE AUTHORITY** for development on the Prismatic Platform. Every principle, pattern, and requirement is **MANDATORY** and **NON-NEGOTIABLE**.

**Success Criteria:**
- ✅ 100/100 quality score maintained
- ✅ Zero compilation warnings across platform
- ✅ Complete 14-pillar doctrine compliance (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL)
- ✅ Perfect integration with platform infrastructure
- ✅ Consciousness-level operation achieved

**Remember:**
- **No shortcuts** - Complete implementations only
- **No exceptions** - Doctrine compliance mandatory
- **No mercy** - Quality violations rejected immediately
- **No way back** - Permanent solutions only
- **No compromises** - Excellence is the only standard

---

*Built with precision. Enforced with absolute authority. Ready for transcendent evolution.*

**Version**: 1.0.0 (SUPREME DOCTRINE EDITION)
**Authority**: ABSOLUTE SUPREME
**Compliance**: MANDATORY

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)