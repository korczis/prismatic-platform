# Business Dashboard - Implementační Plán

**Project**: Business Metrics Dashboard pro Staging
**Environment**: sparkline-staging (api.viral.expert)
**Estimated Time**: ~2.5 hodiny
**Date**: 2026-01-18
**Status**: 📋 PLANNED

---

## 🎯 Cíl Projektu

Vytvořit jednoduchý business dashboard na `api.viral.expert/business/dashboard` pro sledování klíčových business metrik v real-time:

### Klíčové Metriky
- **Registrace**: dnes, včera, celkem, % změna
- **Purchases/Kredity**: dnes, včera, celkem, % změna
- **Revenue**: alokované kredity v dolarech
- **Platform Overview**: aktivní users, workspaces, analýzy
- **7-Day Trend**: graf vývoje registrací za posledních 7 dní

### Business Value
- ✅ Rychlý přehled o růstu platformy
- ✅ Data-driven rozhodování
- ✅ Okamžitá viditelnost business metrik
- ✅ Identifikace trendů a anomálií

---

## 🏗️ Architektura

### Technology Stack
| Component | Technology | Justification |
|-----------|-----------|---------------|
| Backend | Elixir Context | Využití existující infrastruktury |
| Frontend | Phoenix LiveView | Real-time updates, žádný JS framework |
| UI Framework | Flowbite + TailwindCSS | Konzistentní s platformou |
| Charts | Chart.js (optional) | Jednoduché vizualizace |
| Auth | Guardian + Phoenix Auth | Existující auth systém |
| Database | PostgreSQL | Stávající databáze |

### File Structure
```
lib/sparkline/
  └── business/
      ├── metrics.ex              # Core business logic
      └── queries.ex              # SQL query helpers

lib/sparkline_web/
  └── live/
      ├── business_dashboard_live.ex        # LiveView controller
      └── business_dashboard_live.html.heex # Template

test/
  ├── sparkline/business/metrics_test.exs
  └── sparkline_web/live/business_dashboard_live_test.exs
```

---

## 📐 UI Design

### Dashboard Layout (Flowbite Components)

```
┌────────────────────────────────────────────────────────────────────┐
│  🎯 Business Dashboard - Sparkline Staging                        │
│  Last updated: 2026-01-18 19:30:00 UTC         [🔄 Auto-refresh] │
├────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  📊 REGISTRACE                                                     │
│  ┌─────────────────┬─────────────────┬─────────────────┐          │
│  │  Dnes           │  Včera          │  Celkem         │          │
│  │  🟢 12          │  15             │  1,247          │          │
│  │  +20% ↑        │                 │                 │          │
│  └─────────────────┴─────────────────┴─────────────────┘          │
│                                                                     │
│  💰 PURCHASES (Credit Transactions)                               │
│  ┌─────────────────┬─────────────────┬─────────────────┐          │
│  │  Dnes           │  Včera          │  Celkem         │          │
│  │  🟢 8           │  12             │  342            │          │
│  │  -33% ↓        │                 │  $684.00        │          │
│  └─────────────────┴─────────────────┴─────────────────┘          │
│                                                                     │
│  💵 WELCOME CREDITS (Allocated)                                   │
│  ┌─────────────────┬─────────────────┬─────────────────┐          │
│  │  Dnes           │  Včera          │  Celkem         │          │
│  │  $24.00         │  $30.00         │  $2,494.00      │          │
│  │  12 users       │  15 users       │  1,247 users    │          │
│  └─────────────────┴─────────────────┴─────────────────┘          │
│                                                                     │
│  🌐 PLATFORM OVERVIEW                                              │
│  ┌────────────────────────────────────────────────────────┐        │
│  │  • Active users: 1,089           • Active workspaces: 1,247 │  │
│  │  • Total analyses: 4,521         • Avg credits/user: 2.34   │  │
│  │  • Users with purchases: 342 (27.4%)                        │  │
│  │  • Conversion rate: 27.4%                                   │  │
│  └────────────────────────────────────────────────────────┘        │
│                                                                     │
│  📈 7-DAY REGISTRATION TREND                                       │
│  ┌────────────────────────────────────────────────────────┐        │
│  │  [Line chart: registrations per day for last 7 days]         │  │
│  │   15 ─┐                                               │        │
│  │       │     ╱╲                                        │        │
│  │   10 ─┤    ╱  ╲    ╱╲                                │        │
│  │       │   ╱    ╲  ╱  ╲                               │        │
│  │    5 ─┤  ╱      ╲╱    ╲                              │        │
│  │       │ ╱              ╲                             │        │
│  │    0 ─┴──────────────────────────────────────        │        │
│  │       Mon Tue Wed Thu Fri Sat Sun                    │        │
│  └────────────────────────────────────────────────────────┘        │
│                                                                     │
└────────────────────────────────────────────────────────────────────┘
```

### Component Breakdown
1. **Header**: Název, timestamp, auto-refresh indicator
2. **Metric Cards**: 3 hlavní sekce (Registrace, Purchases, Welcome Credits)
3. **Platform Overview**: Key stats v grid layoutu
4. **Trend Chart**: 7-day line chart pomocí Chart.js nebo Alpine.js

---

## 🔧 Implementační Kroky

### Krok 1: Business.Metrics Context (30 min)

**Goal**: Vytvořit backend modul pro agregaci business metrik

#### Files to Create
```elixir
# lib/sparkline/business/metrics.ex
defmodule Sparkline.Business.Metrics do
  @moduledoc """
  Business metrics aggregation for dashboard.

  Provides functions to calculate key business metrics:
  - User registrations (daily, weekly, total)
  - Credit transactions and purchases
  - Platform overview statistics
  """

  import Ecto.Query
  alias Sparkline.Repo
  alias Sparkline.Accounts.User
  alias Sparkline.Billing.Schemas.CreditTransaction
  alias Sparkline.Workspaces.Workspace

  ## Registration Metrics

  @doc "Get registration statistics for today, yesterday, and total"
  @spec registration_stats() :: map()
  def registration_stats do
    %{
      today: registrations_today(),
      yesterday: registrations_yesterday(),
      total: registrations_total(),
      change_percent: calculate_change_percent(registrations_today(), registrations_yesterday())
    }
  end

  @doc "Count registrations today"
  @spec registrations_today() :: integer()
  def registrations_today do
    today = Date.utc_today()

    from(u in User,
      where: fragment("?::date", u.inserted_at) == ^today,
      select: count(u.id)
    )
    |> Repo.one()
  end

  @doc "Count registrations yesterday"
  @spec registrations_yesterday() :: integer()
  def registrations_yesterday do
    yesterday = Date.utc_today() |> Date.add(-1)

    from(u in User,
      where: fragment("?::date", u.inserted_at) == ^yesterday,
      select: count(u.id)
    )
    |> Repo.one()
  end

  @doc "Count total registrations"
  @spec registrations_total() :: integer()
  def registrations_total do
    from(u in User, select: count(u.id))
    |> Repo.one()
  end

  ## Purchase Metrics

  @doc "Get purchase statistics"
  @spec purchase_stats() :: map()
  def purchase_stats do
    %{
      today: purchases_today(),
      yesterday: purchases_yesterday(),
      total: purchases_total(),
      revenue_today: revenue_today(),
      revenue_yesterday: revenue_yesterday(),
      revenue_total: revenue_total(),
      change_percent: calculate_change_percent(purchases_today(), purchases_yesterday())
    }
  end

  @doc "Count purchases today (credit transactions with type='credit' and reference_type='purchase')"
  @spec purchases_today() :: integer()
  def purchases_today do
    today = Date.utc_today()

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: ct.reference_type == "purchase",
      where: fragment("?::date", ct.inserted_at) == ^today,
      select: count(ct.id)
    )
    |> Repo.one()
  end

  @doc "Count purchases yesterday"
  @spec purchases_yesterday() :: integer()
  def purchases_yesterday do
    yesterday = Date.utc_today() |> Date.add(-1)

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: ct.reference_type == "purchase",
      where: fragment("?::date", ct.inserted_at) == ^yesterday,
      select: count(ct.id)
    )
    |> Repo.one()
  end

  @doc "Count total purchases"
  @spec purchases_total() :: integer()
  def purchases_total do
    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: ct.reference_type == "purchase",
      select: count(ct.id)
    )
    |> Repo.one()
  end

  ## Revenue Metrics (in cents, converted to dollars for display)

  @spec revenue_today() :: Decimal.t()
  def revenue_today do
    today = Date.utc_today()

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: ct.reference_type == "purchase",
      where: fragment("?::date", ct.inserted_at) == ^today,
      select: sum(ct.amount)
    )
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  @spec revenue_yesterday() :: Decimal.t()
  def revenue_yesterday do
    yesterday = Date.utc_today() |> Date.add(-1)

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: ct.reference_type == "purchase",
      where: fragment("?::date", ct.inserted_at) == ^yesterday,
      select: sum(ct.amount)
    )
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  @spec revenue_total() :: Decimal.t()
  def revenue_total do
    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: ct.reference_type == "purchase",
      select: sum(ct.amount)
    )
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  ## Welcome Credits Metrics

  @doc "Get welcome credits allocation statistics"
  @spec welcome_credits_stats() :: map()
  def welcome_credits_stats do
    %{
      allocated_today: welcome_credits_today(),
      allocated_yesterday: welcome_credits_yesterday(),
      allocated_total: welcome_credits_total(),
      users_today: welcome_credits_users_today(),
      users_yesterday: welcome_credits_users_yesterday(),
      users_total: welcome_credits_users_total()
    }
  end

  @spec welcome_credits_today() :: Decimal.t()
  def welcome_credits_today do
    today = Date.utc_today()

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: fragment("? LIKE ?", ct.reference_id, "welcome_bonus_%"),
      where: fragment("?::date", ct.inserted_at) == ^today,
      select: sum(ct.amount)
    )
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  @spec welcome_credits_yesterday() :: Decimal.t()
  def welcome_credits_yesterday do
    yesterday = Date.utc_today() |> Date.add(-1)

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: fragment("? LIKE ?", ct.reference_id, "welcome_bonus_%"),
      where: fragment("?::date", ct.inserted_at) == ^yesterday,
      select: sum(ct.amount)
    )
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  @spec welcome_credits_total() :: Decimal.t()
  def welcome_credits_total do
    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: fragment("? LIKE ?", ct.reference_id, "welcome_bonus_%"),
      select: sum(ct.amount)
    )
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  @spec welcome_credits_users_today() :: integer()
  def welcome_credits_users_today do
    today = Date.utc_today()

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: fragment("? LIKE ?", ct.reference_id, "welcome_bonus_%"),
      where: fragment("?::date", ct.inserted_at) == ^today,
      select: count(ct.id)
    )
    |> Repo.one()
  end

  @spec welcome_credits_users_yesterday() :: integer()
  def welcome_credits_users_yesterday do
    yesterday = Date.utc_today() |> Date.add(-1)

    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: fragment("? LIKE ?", ct.reference_id, "welcome_bonus_%"),
      where: fragment("?::date", ct.inserted_at) == ^yesterday,
      select: count(ct.id)
    )
    |> Repo.one()
  end

  @spec welcome_credits_users_total() :: integer()
  def welcome_credits_users_total do
    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: fragment("? LIKE ?", ct.reference_id, "welcome_bonus_%"),
      select: count(ct.id)
    )
    |> Repo.one()
  end

  ## Platform Overview

  @doc "Get platform overview statistics"
  @spec platform_overview() :: map()
  def platform_overview do
    %{
      active_users: active_users_count(),
      active_workspaces: active_workspaces_count(),
      total_analyses: total_analyses_count(),
      avg_credits_per_user: avg_credits_per_user(),
      users_with_purchases: users_with_purchases_count(),
      conversion_rate: conversion_rate()
    }
  end

  @spec active_users_count() :: integer()
  def active_users_count do
    # Users with at least one login in last 30 days
    thirty_days_ago = DateTime.utc_now() |> DateTime.add(-30, :day)

    from(u in User,
      where: u.last_sign_in_at >= ^thirty_days_ago,
      select: count(u.id)
    )
    |> Repo.one()
    |> Kernel.||(registrations_total())  # Fallback to total if no last_sign_in_at
  end

  @spec active_workspaces_count() :: integer()
  def active_workspaces_count do
    from(w in Workspace, select: count(w.id))
    |> Repo.one()
  end

  @spec total_analyses_count() :: integer()
  def total_analyses_count do
    # This would query your analyses table
    # Placeholder: return 0 if no analyses table exists
    0
  end

  @spec avg_credits_per_user() :: float()
  def avg_credits_per_user do
    total_users = registrations_total()

    if total_users > 0 do
      total_revenue = revenue_total() |> Decimal.to_float()
      total_revenue / total_users / 100  # Convert cents to dollars
    else
      0.0
    end
  end

  @spec users_with_purchases_count() :: integer()
  def users_with_purchases_count do
    from(ct in CreditTransaction,
      where: ct.transaction_type == "credit",
      where: ct.reference_type == "purchase",
      select: count(ct.id, :distinct)
    )
    |> Repo.one()
  end

  @spec conversion_rate() :: float()
  def conversion_rate do
    total_users = registrations_total()
    users_with_purchases = users_with_purchases_count()

    if total_users > 0 do
      users_with_purchases / total_users * 100
    else
      0.0
    end
  end

  ## 7-Day Trend

  @doc "Get registration trend for last 7 days"
  @spec registration_trend(integer()) :: list(map())
  def registration_trend(days \\ 7) do
    start_date = Date.utc_today() |> Date.add(-days)

    from(u in User,
      where: fragment("?::date", u.inserted_at) >= ^start_date,
      group_by: fragment("?::date", u.inserted_at),
      select: %{
        date: fragment("?::date", u.inserted_at),
        count: count(u.id)
      },
      order_by: fragment("?::date", u.inserted_at)
    )
    |> Repo.all()
  end

  ## Helpers

  @spec calculate_change_percent(integer(), integer()) :: float()
  defp calculate_change_percent(_current, 0), do: 0.0
  defp calculate_change_percent(current, previous) do
    ((current - previous) / previous * 100)
    |> Float.round(1)
  end

  @doc "Format Decimal cents to dollar string"
  @spec format_currency(Decimal.t()) :: String.t()
  def format_currency(cents) do
    dollars = Decimal.div(cents, 100) |> Decimal.to_float()
    :erlang.float_to_binary(dollars, [{:decimals, 2}])
  end
end
```

#### Tasks
- [ ] Create `lib/sparkline/business/metrics.ex`
- [ ] Implement all metric functions
- [ ] Add proper @spec annotations
- [ ] Handle edge cases (nil values, division by zero)

---

### Krok 2: LiveView Dashboard (45 min)

**Goal**: Vytvořit LiveView pro zobrazení metrik s auto-refresh

#### Files to Create

##### Controller: `lib/sparkline_web/live/business_dashboard_live.ex`
```elixir
defmodule SparklineWeb.BusinessDashboardLive do
  use SparklineWeb, :live_view

  alias Sparkline.Business.Metrics

  @refresh_interval 30_000  # 30 seconds

  @impl true
  def mount(_params, _session, socket) do
    # Schedule auto-refresh
    if connected?(socket) do
      Process.send_after(self(), :refresh, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Business Dashboard")
      |> assign(:loading, true)
      |> load_metrics()

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    # Refresh metrics
    socket = load_metrics(socket)

    # Schedule next refresh
    Process.send_after(self(), :refresh, @refresh_interval)

    {:noreply, socket}
  end

  defp load_metrics(socket) do
    registration_stats = Metrics.registration_stats()
    purchase_stats = Metrics.purchase_stats()
    welcome_credits_stats = Metrics.welcome_credits_stats()
    platform_overview = Metrics.platform_overview()
    registration_trend = Metrics.registration_trend(7)

    socket
    |> assign(:loading, false)
    |> assign(:registration_stats, registration_stats)
    |> assign(:purchase_stats, purchase_stats)
    |> assign(:welcome_credits_stats, welcome_credits_stats)
    |> assign(:platform_overview, platform_overview)
    |> assign(:registration_trend, registration_trend)
    |> assign(:last_updated, DateTime.utc_now())
  end
end
```

##### Template: `lib/sparkline_web/live/business_dashboard_live.html.heex`
```heex
<div class="p-6 bg-gray-50 min-h-screen">
  <!-- Header -->
  <div class="mb-6 flex justify-between items-center">
    <div>
      <h1 class="text-3xl font-bold text-gray-900">🎯 Business Dashboard</h1>
      <p class="text-gray-600 mt-1">Sparkline Staging - Real-time Business Metrics</p>
    </div>
    <div class="text-right">
      <div class="text-sm text-gray-500">Last updated:</div>
      <div class="text-sm font-medium text-gray-900">
        <%= Calendar.strftime(@last_updated, "%Y-%m-%d %H:%M:%S") %> UTC
      </div>
      <div class="mt-2">
        <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-green-100 text-green-800">
          <svg class="animate-spin -ml-1 mr-2 h-3 w-3" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24">
            <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
            <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
          </svg>
          Auto-refresh (30s)
        </span>
      </div>
    </div>
  </div>

  <!-- Loading State -->
  <%= if @loading do %>
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
  <% else %>
    <!-- Registrations Section -->
    <div class="mb-6">
      <h2 class="text-xl font-semibold text-gray-900 mb-3">📊 Registrace</h2>
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <!-- Today -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Dnes</div>
          <div class="text-3xl font-bold text-gray-900"><%= @registration_stats.today %></div>
          <%= if @registration_stats.change_percent != 0 do %>
            <div class="mt-2">
              <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{if @registration_stats.change_percent > 0, do: "bg-green-100 text-green-800", else: "bg-red-100 text-red-800"}"}>
                <%= if @registration_stats.change_percent > 0, do: "↑", else: "↓" %>
                <%= abs(@registration_stats.change_percent) %>%
              </span>
            </div>
          <% end %>
        </div>

        <!-- Yesterday -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Včera</div>
          <div class="text-3xl font-bold text-gray-900"><%= @registration_stats.yesterday %></div>
        </div>

        <!-- Total -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Celkem</div>
          <div class="text-3xl font-bold text-gray-900"><%= @registration_stats.total %></div>
        </div>
      </div>
    </div>

    <!-- Purchases Section -->
    <div class="mb-6">
      <h2 class="text-xl font-semibold text-gray-900 mb-3">💰 Purchases (Credit Transactions)</h2>
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <!-- Today -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Dnes</div>
          <div class="text-3xl font-bold text-gray-900"><%= @purchase_stats.today %></div>
          <div class="text-sm text-gray-600 mt-1">
            $<%= Metrics.format_currency(@purchase_stats.revenue_today) %>
          </div>
          <%= if @purchase_stats.change_percent != 0 do %>
            <div class="mt-2">
              <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{if @purchase_stats.change_percent > 0, do: "bg-green-100 text-green-800", else: "bg-red-100 text-red-800"}"}>
                <%= if @purchase_stats.change_percent > 0, do: "↑", else: "↓" %>
                <%= abs(@purchase_stats.change_percent) %>%
              </span>
            </div>
          <% end %>
        </div>

        <!-- Yesterday -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Včera</div>
          <div class="text-3xl font-bold text-gray-900"><%= @purchase_stats.yesterday %></div>
          <div class="text-sm text-gray-600 mt-1">
            $<%= Metrics.format_currency(@purchase_stats.revenue_yesterday) %>
          </div>
        </div>

        <!-- Total -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Celkem</div>
          <div class="text-3xl font-bold text-gray-900"><%= @purchase_stats.total %></div>
          <div class="text-sm text-gray-600 mt-1">
            $<%= Metrics.format_currency(@purchase_stats.revenue_total) %>
          </div>
        </div>
      </div>
    </div>

    <!-- Welcome Credits Section -->
    <div class="mb-6">
      <h2 class="text-xl font-semibold text-gray-900 mb-3">💵 Welcome Credits (Allocated)</h2>
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <!-- Today -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Dnes</div>
          <div class="text-3xl font-bold text-gray-900">
            $<%= Metrics.format_currency(@welcome_credits_stats.allocated_today) %>
          </div>
          <div class="text-sm text-gray-600 mt-1">
            <%= @welcome_credits_stats.users_today %> users
          </div>
        </div>

        <!-- Yesterday -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Včera</div>
          <div class="text-3xl font-bold text-gray-900">
            $<%= Metrics.format_currency(@welcome_credits_stats.allocated_yesterday) %>
          </div>
          <div class="text-sm text-gray-600 mt-1">
            <%= @welcome_credits_stats.users_yesterday %> users
          </div>
        </div>

        <!-- Total -->
        <div class="bg-white rounded-lg shadow p-6">
          <div class="text-sm font-medium text-gray-500 mb-1">Celkem</div>
          <div class="text-3xl font-bold text-gray-900">
            $<%= Metrics.format_currency(@welcome_credits_stats.allocated_total) %>
          </div>
          <div class="text-sm text-gray-600 mt-1">
            <%= @welcome_credits_stats.users_total %> users
          </div>
        </div>
      </div>
    </div>

    <!-- Platform Overview -->
    <div class="mb-6">
      <h2 class="text-xl font-semibold text-gray-900 mb-3">🌐 Platform Overview</h2>
      <div class="bg-white rounded-lg shadow p-6">
        <div class="grid grid-cols-2 md:grid-cols-4 gap-6">
          <div>
            <div class="text-sm font-medium text-gray-500">Active Users</div>
            <div class="text-2xl font-bold text-gray-900 mt-1"><%= @platform_overview.active_users %></div>
          </div>
          <div>
            <div class="text-sm font-medium text-gray-500">Active Workspaces</div>
            <div class="text-2xl font-bold text-gray-900 mt-1"><%= @platform_overview.active_workspaces %></div>
          </div>
          <div>
            <div class="text-sm font-medium text-gray-500">Total Analyses</div>
            <div class="text-2xl font-bold text-gray-900 mt-1"><%= @platform_overview.total_analyses %></div>
          </div>
          <div>
            <div class="text-sm font-medium text-gray-500">Avg Credits/User</div>
            <div class="text-2xl font-bold text-gray-900 mt-1">
              <%= :erlang.float_to_binary(@platform_overview.avg_credits_per_user, [{:decimals, 2}]) %>
            </div>
          </div>
        </div>
        <div class="mt-6 pt-6 border-t border-gray-200">
          <div class="grid grid-cols-2 gap-6">
            <div>
              <div class="text-sm font-medium text-gray-500">Users with Purchases</div>
              <div class="text-2xl font-bold text-gray-900 mt-1">
                <%= @platform_overview.users_with_purchases %>
                <span class="text-sm text-gray-600">
                  (<%= :erlang.float_to_binary(@platform_overview.conversion_rate, [{:decimals, 1}]) %>%)
                </span>
              </div>
            </div>
            <div>
              <div class="text-sm font-medium text-gray-500">Conversion Rate</div>
              <div class="text-2xl font-bold text-gray-900 mt-1">
                <%= :erlang.float_to_binary(@platform_overview.conversion_rate, [{:decimals, 1}]) %>%
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 7-Day Trend -->
    <div class="mb-6">
      <h2 class="text-xl font-semibold text-gray-900 mb-3">📈 7-Day Registration Trend</h2>
      <div class="bg-white rounded-lg shadow p-6">
        <div class="space-y-3">
          <%= for day <- @registration_trend do %>
            <div class="flex items-center">
              <div class="w-24 text-sm text-gray-600"><%= Calendar.strftime(day.date, "%a %m/%d") %></div>
              <div class="flex-1 ml-4">
                <div class="bg-blue-100 rounded h-8 flex items-center" style={"width: #{min(day.count * 10, 100)}%"}>
                  <span class="ml-2 text-sm font-medium text-blue-900"><%= day.count %></span>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
  <% end %>
</div>
```

#### Tasks
- [ ] Create LiveView controller file
- [ ] Create LiveView template file
- [ ] Implement auto-refresh mechanism (30s interval)
- [ ] Handle loading states
- [ ] Style with Flowbite components

---

### Krok 3: Routing & Authorization (15 min)

**Goal**: Přidat route a zabezpečit dashboard pro admin users

#### Changes to `lib/sparkline_web/router.ex`

```elixir
# Add to browser pipeline scope
scope "/", SparklineWeb do
  pipe_through [:browser, :require_authenticated_user]

  # Existing routes...

  # Business Dashboard (admin only)
  live "/business/dashboard", BusinessDashboardLive, :index
end
```

#### Create Authorization Plug

```elixir
# lib/sparkline_web/plugs/require_admin.ex
defmodule SparklineWeb.Plugs.RequireAdmin do
  import Plug.Conn
  import Phoenix.Controller

  def init(opts), do: opts

  def call(conn, _opts) do
    if is_admin?(conn.assigns[:current_user]) do
      conn
    else
      conn
      |> put_flash(:error, "You must be an admin to access this page.")
      |> redirect(to: "/")
      |> halt()
    end
  end

  defp is_admin?(nil), do: false
  defp is_admin?(user) do
    # Check if user has admin role
    # Adjust based on your User schema
    user.role == :admin || user.is_admin == true
  end
end
```

#### Update LiveView with on_mount Hook

```elixir
# In BusinessDashboardLive
defmodule SparklineWeb.BusinessDashboardLive do
  use SparklineWeb, :live_view

  # Add admin check
  on_mount {SparklineWeb.UserAuth, :ensure_authenticated}

  @impl true
  def mount(_params, _session, socket) do
    # Check admin status
    if is_admin?(socket.assigns.current_user) do
      # ... existing mount logic
    else
      {:ok, push_navigate(socket, to: "/")}
    end
  end

  defp is_admin?(user) do
    # Same logic as plug
    user.role == :admin || user.is_admin == true
  end
end
```

#### Tasks
- [ ] Add route to router.ex
- [ ] Create RequireAdmin plug (optional)
- [ ] Add on_mount hook to LiveView
- [ ] Test authorization (admin vs non-admin)

---

### Krok 4: Testing (30 min)

**Goal**: Napsat comprehensive testy pro metriky a LiveView

#### Unit Tests: `test/sparkline/business/metrics_test.exs`

```elixir
defmodule Sparkline.Business.MetricsTest do
  use Sparkline.DataCase, async: true

  import Sparkline.AccountsFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Business.Metrics
  alias Sparkline.Billing.WelcomeCredits

  describe "registration_stats/0" do
    test "returns correct registration counts" do
      # Create users for today
      user1 = user_fixture()
      user2 = user_fixture()

      # Create user for yesterday
      yesterday_user = user_fixture()
      Ecto.Changeset.change(yesterday_user, inserted_at: DateTime.add(DateTime.utc_now(), -1, :day))
      |> Repo.update!()

      stats = Metrics.registration_stats()

      assert stats.today == 2
      assert stats.yesterday == 1
      assert stats.total >= 3
    end
  end

  describe "purchase_stats/0" do
    test "returns correct purchase counts and revenue" do
      # Setup: create transactions
      # Test: verify stats
      # Assert: counts and revenue match
    end
  end

  describe "welcome_credits_stats/0" do
    test "tracks welcome credits allocation" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, _balance} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

      stats = Metrics.welcome_credits_stats()

      assert stats.users_today == 1
      assert Decimal.equal?(stats.allocated_today, Decimal.new(200))
    end
  end

  describe "platform_overview/0" do
    test "returns platform statistics" do
      overview = Metrics.platform_overview()

      assert is_integer(overview.active_users)
      assert is_integer(overview.active_workspaces)
      assert is_float(overview.conversion_rate)
    end
  end

  describe "registration_trend/1" do
    test "returns 7-day registration trend" do
      trend = Metrics.registration_trend(7)

      assert is_list(trend)
      assert Enum.all?(trend, fn day ->
        Map.has_key?(day, :date) && Map.has_key?(day, :count)
      end)
    end
  end
end
```

#### LiveView Tests: `test/sparkline_web/live/business_dashboard_live_test.exs`

```elixir
defmodule SparklineWeb.BusinessDashboardLiveTest do
  use SparklineWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Sparkline.AccountsFixtures

  describe "mount/3" do
    test "requires authentication", %{conn: conn} do
      # Test: unauthenticated user is redirected
      assert {:error, {:redirect, %{to: "/users/log_in"}}} =
        live(conn, "/business/dashboard")
    end

    test "requires admin role", %{conn: conn} do
      # Setup: regular user
      user = user_fixture()
      conn = log_in_user(conn, user)

      # Test: non-admin is redirected
      {:ok, _view, html} = live(conn, "/business/dashboard")
      # Should redirect or show error
    end

    test "admin can access dashboard", %{conn: conn} do
      # Setup: admin user
      admin = user_fixture(%{role: :admin})
      conn = log_in_user(conn, admin)

      # Test: admin can view
      {:ok, view, html} = live(conn, "/business/dashboard")

      assert html =~ "Business Dashboard"
      assert html =~ "Registrace"
      assert html =~ "Purchases"
    end
  end

  describe "dashboard rendering" do
    setup do
      admin = user_fixture(%{role: :admin})
      %{admin: admin}
    end

    test "displays registration statistics", %{conn: conn, admin: admin} do
      conn = log_in_user(conn, admin)
      {:ok, view, html} = live(conn, "/business/dashboard")

      assert html =~ "Registrace"
      assert html =~ "Dnes"
      assert html =~ "Včera"
      assert html =~ "Celkem"
    end

    test "displays purchase statistics", %{conn: conn, admin: admin} do
      conn = log_in_user(conn, admin)
      {:ok, view, html} = live(conn, "/business/dashboard")

      assert html =~ "Purchases"
    end

    test "auto-refreshes metrics", %{conn: conn, admin: admin} do
      conn = log_in_user(conn, admin)
      {:ok, view, html} = live(conn, "/business/dashboard")

      # Trigger refresh message
      send(view.pid, :refresh)

      # Assert: view re-renders
      html = render(view)
      assert html =~ "Business Dashboard"
    end
  end
end
```

#### Tasks
- [ ] Write unit tests for all Metrics functions
- [ ] Write LiveView tests for rendering and auth
- [ ] Test auto-refresh mechanism
- [ ] Verify edge cases (no data, nil values)

---

### Krok 5: Styling & Polish (30 min)

**Goal**: Vylepšit UI s Flowbite komponentami a responsivním designem

#### Flowbite Components to Use
- **Cards**: `bg-white rounded-lg shadow p-6`
- **Badges**: Pro percentage changes (green/red)
- **Grid Layout**: Responsive grid-cols-1 md:grid-cols-3
- **Icons**: Heroicons nebo emoji
- **Loading Spinner**: Animated SVG spinner

#### Responsive Design
```css
/* Mobile: 1 column */
grid-cols-1

/* Tablet: 2 columns */
md:grid-cols-2

/* Desktop: 3 columns */
lg:grid-cols-3
```

#### Color Scheme
- **Green**: Positive changes (`bg-green-100 text-green-800`)
- **Red**: Negative changes (`bg-red-100 text-red-800`)
- **Blue**: Primary accent (`bg-blue-600`)
- **Gray**: Background and text (`bg-gray-50`, `text-gray-600`)

#### Tasks
- [ ] Apply Flowbite card styling
- [ ] Add color-coded badges for percentage changes
- [ ] Implement responsive grid layout
- [ ] Add loading states with spinners
- [ ] Polish typography and spacing

---

### Krok 6: Deployment to Staging (15 min)

**Goal**: Deploy dashboard to sparkline-staging a ověřit funkcionalitu

#### Deployment Commands
```bash
# 1. Run tests
mix test

# 2. Check compilation
mix compile --warnings-as-errors

# 3. Deploy to staging
fly deploy --app sparkline-staging

# 4. Monitor deployment
fly logs --app sparkline-staging

# 5. Verify health
fly status --app sparkline-staging
```

#### Verification Checklist
```bash
# 1. Access dashboard
curl -I https://api.viral.expert/business/dashboard
# Should return 302 (redirect to login) or 200 (if authenticated)

# 2. Check logs for errors
fly logs --app sparkline-staging | grep -i error

# 3. Manual testing
# - Visit https://api.viral.expert/business/dashboard
# - Login as admin
# - Verify all metrics display correctly
# - Check auto-refresh works
# - Test on mobile/tablet/desktop
```

#### Rollback Plan
```bash
# If deployment fails, rollback to previous version
fly machine update [MACHINE_ID] --image [PREVIOUS_IMAGE] --app sparkline-staging --yes
```

#### Tasks
- [ ] Run full test suite
- [ ] Deploy to staging
- [ ] Verify dashboard accessible
- [ ] Test all metrics display correctly
- [ ] Verify auto-refresh works
- [ ] Test on multiple devices

---

## 📊 Success Criteria

### ✅ Functional Requirements
- [ ] Dashboard displays registrations (today, yesterday, total)
- [ ] Dashboard displays purchases (today, yesterday, total)
- [ ] Dashboard displays welcome credits allocated
- [ ] Dashboard displays platform overview statistics
- [ ] Dashboard shows 7-day registration trend
- [ ] Auto-refresh works (30-second interval)
- [ ] Admin authentication required
- [ ] Non-admin users redirected

### ✅ Technical Requirements
- [ ] All tests passing (unit + LiveView)
- [ ] Zero compilation warnings
- [ ] Proper error handling (nil values, division by zero)
- [ ] Responsive design (mobile/tablet/desktop)
- [ ] Loading states implemented
- [ ] Proper @spec annotations

### ✅ Performance Requirements
- [ ] Dashboard loads in <2 seconds
- [ ] Metric queries optimized (proper indexes)
- [ ] Auto-refresh doesn't cause memory leaks
- [ ] No N+1 queries

---

## 🔮 Future Enhancements (Optional)

### Phase 2: Advanced Analytics
1. **Date Range Picker** - Select custom date ranges
2. **Export Functionality** - Download metrics as CSV/PDF
3. **Advanced Charts** - Revenue trends, conversion funnels
4. **Filters** - Filter by workspace, user cohort
5. **Alerts** - Email notifications for metric thresholds

### Phase 3: Real-time Features
1. **WebSocket Updates** - Real-time metric updates
2. **Live Activity Feed** - Show recent registrations/purchases
3. **Comparison Views** - Week-over-week, month-over-month
4. **Forecasting** - Predict future trends with ML

---

## 📝 Implementation Checklist

### Pre-Implementation
- [ ] Review existing User and CreditTransaction schemas
- [ ] Verify admin role exists in User schema
- [ ] Check if analyses table exists (for total_analyses_count)
- [ ] Confirm authentication system works

### Krok 1: Business.Metrics Context (30 min)
- [ ] Create `lib/sparkline/business/metrics.ex`
- [ ] Implement registration metrics
- [ ] Implement purchase metrics
- [ ] Implement welcome credits metrics
- [ ] Implement platform overview
- [ ] Implement 7-day trend
- [ ] Add helper functions
- [ ] Add @spec annotations

### Krok 2: LiveView Dashboard (45 min)
- [ ] Create `lib/sparkline_web/live/business_dashboard_live.ex`
- [ ] Create `lib/sparkline_web/live/business_dashboard_live.html.heex`
- [ ] Implement mount/3 with admin check
- [ ] Implement auto-refresh mechanism
- [ ] Handle loading states
- [ ] Style with Flowbite components

### Krok 3: Routing & Auth (15 min)
- [ ] Add route to router.ex
- [ ] Create RequireAdmin plug (optional)
- [ ] Add on_mount hook for auth
- [ ] Test admin vs non-admin access

### Krok 4: Testing (30 min)
- [ ] Write unit tests for Metrics module
- [ ] Write LiveView tests
- [ ] Test authorization
- [ ] Test auto-refresh
- [ ] Test edge cases

### Krok 5: Styling & Polish (30 min)
- [ ] Apply Flowbite styling
- [ ] Add responsive design
- [ ] Color-code percentage changes
- [ ] Add loading spinners
- [ ] Polish typography

### Krok 6: Deployment (15 min)
- [ ] Run tests
- [ ] Deploy to staging
- [ ] Verify functionality
- [ ] Test on multiple devices
- [ ] Document any issues

### Post-Implementation
- [ ] Create usage documentation
- [ ] Add dashboard link to main navigation
- [ ] Consider adding to production
- [ ] Plan future enhancements

---

## 📚 Resources

### Documentation
- [Phoenix LiveView Guide](https://hexdocs.pm/phoenix_live_view/)
- [Flowbite Components](https://flowbite.com/docs/components/)
- [TailwindCSS Documentation](https://tailwindcss.com/docs)
- [Ecto Query Guide](https://hexdocs.pm/ecto/Ecto.Query.html)

### Existing Codebase References
- User Schema: `lib/sparkline/accounts/user.ex`
- CreditTransaction Schema: `lib/sparkline/billing/schemas/credit_transaction.ex`
- Auth System: `lib/sparkline_web/user_auth.ex`
- LiveView Examples: `lib/sparkline_web/live/`

---

## ⚠️ Notes & Considerations

### Admin Role Detection
Upravit podle skutečné struktury User schema:
```elixir
# Option 1: role field
user.role == :admin

# Option 2: is_admin boolean
user.is_admin == true

# Option 3: permissions system
"admin" in user.permissions
```

### Analyses Count
Pokud neexistuje tabulka `analyses`, vrátit 0 nebo implementovat jinak:
```elixir
def total_analyses_count do
  # Placeholder if no analyses table
  0
end
```

### Performance Optimization
Pro large datasets zvážit:
- Database indexes na `inserted_at` fields
- Caching metrik (ETS nebo Redis)
- Materialized views pro složitější queries

---

**Prepared by**: Claude Code (Anthropic AI)
**Date**: 2026-01-18
**Status**: Ready for Implementation 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
