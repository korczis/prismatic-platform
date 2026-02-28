# OSINT Intelligence Dashboard - Quick Reference

**Full Specification**: [OSINT_INTELLIGENCE_DASHBOARD_DESIGN_SPEC.md](./OSINT_INTELLIGENCE_DASHBOARD_DESIGN_SPEC.md)

## TL;DR - Essential Information

### Color Palette (Copy-Paste Ready)

```html
<!-- Primary Intelligence Actions -->
bg-blue-600 hover:bg-blue-700 text-white

<!-- Critical Security Alerts -->
bg-red-50 border-red-500 text-red-800 dark:bg-red-900/20 dark:text-red-300

<!-- Warning Indicators -->
bg-amber-50 border-amber-500 text-amber-800 dark:bg-amber-900/20 dark:text-amber-300

<!-- Success/Verified Data -->
bg-emerald-50 border-emerald-500 text-emerald-800 dark:bg-emerald-900/20 dark:text-emerald-300

<!-- Neutral Data Display -->
bg-gray-50 border-gray-200 text-gray-900 dark:bg-gray-800 dark:border-gray-700 dark:text-white
```

### Standard Component Patterns

#### Dashboard Card
```html
<div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
  <!-- Header with gradient -->
  <div class="bg-gradient-to-r from-blue-500 to-blue-600 px-6 py-4">
    <h3 class="text-lg font-semibold text-white">Card Title</h3>
  </div>

  <!-- Content -->
  <div class="p-6">
    <!-- Your content here -->
  </div>

  <!-- Footer -->
  <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-600">
    <!-- Actions here -->
  </div>
</div>
```

#### KPI Metric Card
```html
<div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
  <div class="flex items-center justify-between">
    <div class="flex items-center space-x-3">
      <div class="p-3 rounded-lg bg-blue-100 dark:bg-blue-900">
        <!-- Icon -->
      </div>
      <div>
        <p class="text-sm font-medium text-gray-600 dark:text-gray-300">Label</p>
        <p class="text-2xl font-bold text-gray-900 dark:text-white">Value</p>
      </div>
    </div>
    <div class="inline-flex items-center px-2.5 py-0.5 rounded-full text-sm font-medium bg-emerald-100 text-emerald-800">
      +12%
    </div>
  </div>
</div>
```

#### Search Form
```html
<div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
  <form phx-submit="search">
    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
      Search Query
    </label>
    <input
      type="text"
      placeholder="Enter search..."
      class="block w-full px-3 py-3 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white"
    />
    <button
      type="submit"
      class="mt-4 w-full inline-flex justify-center items-center px-6 py-3 border border-transparent rounded-lg text-base font-medium text-white bg-blue-600 hover:bg-blue-700 focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
    >
      Search
    </button>
  </form>
</div>
```

### Chart.js Hook Template

```javascript
export const MyChart = {
  mounted() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: 'Data',
          data: [],
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.4,
          fill: true,
        }],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
      },
    });

    this.handleEvent('update_chart', (payload) => {
      this.chart.data.labels.push(payload.label);
      this.chart.data.datasets[0].data.push(payload.value);
      this.chart.update();
    });
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },
};
```

### LiveView Integration

```elixir
defmodule MyAppWeb.OsintDashboardLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      schedule_update()
    end

    {:ok, assign(socket, :data, [])}
  end

  @impl true
  def handle_info(:update, socket) do
    socket =
      push_event(socket, "update_chart", %{
        label: DateTime.utc_now() |> DateTime.to_iso8601(),
        value: :rand.uniform(100)
      })

    schedule_update()
    {:noreply, socket}
  end

  defp schedule_update do
    Process.send_after(self(), :update, 5_000)
  end
end
```

### Responsive Grid Patterns

```html
<!-- 4-column dashboard grid -->
<div class="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">

<!-- 2-column layout -->
<div class="grid grid-cols-1 gap-6 lg:grid-cols-2">

<!-- Sidebar layout -->
<div class="grid grid-cols-1 gap-6 lg:grid-cols-[256px_1fr]">
```

### Status Badge Classes

```html
<!-- Success -->
<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300">
  Active
</span>

<!-- Warning -->
<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-amber-100 text-amber-800 dark:bg-amber-900 dark:text-amber-300">
  Pending
</span>

<!-- Error -->
<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300">
  Failed
</span>

<!-- Info -->
<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
  Running
</span>
```

### Accessibility Checklist

- [ ] All interactive elements have `aria-label` or visible text
- [ ] Form inputs have associated `<label>` elements
- [ ] Dynamic content uses `aria-live` regions
- [ ] Keyboard navigation works throughout
- [ ] Focus indicators are visible (2px blue ring)
- [ ] Color contrast meets 4.5:1 minimum
- [ ] Skip navigation link present
- [ ] Heading hierarchy is logical (h1 → h2 → h3)

### Mobile-First Breakpoints

```css
sm:  640px   /* Small tablets */
md:  768px   /* Tablets */
lg:  1024px  /* Laptops */
xl:  1280px  /* Desktops */
2xl: 1536px  /* Large screens */
```

### Common Spacing Values

```html
<!-- Card padding -->
p-6          /* Standard card content (24px) */
px-6 py-4    /* Card header/footer (24px horizontal, 16px vertical) */

<!-- Section margins -->
mb-8         /* Section bottom margin (32px) */
gap-6        /* Grid gap (24px) */

<!-- Element spacing -->
space-y-4    /* Vertical stack (16px) */
space-x-3    /* Horizontal inline (12px) */
```

### Dark Mode Toggle

```html
<button
  phx-click="toggle_dark_mode"
  class="relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent bg-gray-200 dark:bg-gray-600 transition-colors"
  role="switch"
  aria-label="Toggle dark mode"
>
  <span class="translate-x-0 dark:translate-x-5 pointer-events-none relative inline-block h-5 w-5 transform rounded-full bg-white shadow ring-0 transition duration-200">
    <!-- Sun/Moon icons here -->
  </span>
</button>
```

### Loading States

```html
<!-- Spinner -->
<svg class="animate-spin h-8 w-8 text-blue-600" fill="none" viewBox="0 0 24 24">
  <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
  <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
</svg>

<!-- Skeleton -->
<div class="animate-pulse space-y-4">
  <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-3/4"></div>
  <div class="h-4 bg-gray-200 dark:bg-gray-700 rounded w-1/2"></div>
</div>

<!-- Progress Bar -->
<div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
  <div class="bg-blue-600 h-2 rounded-full transition-all" style="width: 75%"></div>
</div>
```

## File Locations

### Key Files
- **Full Spec**: `/Users/korczis/dev/prismatic-platform/docs/ui-ux/OSINT_INTELLIGENCE_DASHBOARD_DESIGN_SPEC.md`
- **Flowbite Components**: `/Users/korczis/dev/prismatic-platform/.claude/fragments/flowbite-components.md`
- **Chart.js Integration**: `/Users/korczis/dev/prismatic-platform/apps/prismatic_web/assets/js/osint-charts.js`
- **OSINT LiveViews**: `/Users/korczis/dev/prismatic-platform/apps/prismatic_web/lib/prismatic_web/live/osint_*.ex`

## Quick Commands

```bash
# Start development server
mix phx.server

# Build assets
cd apps/prismatic_web/assets && npm install && npm run build

# Test accessibility
# Use axe DevTools browser extension

# Validate HTML
# Use W3C Validator: https://validator.w3.org/
```

## Support Resources

- **Flowbite Docs**: https://flowbite.com/docs/
- **TailwindCSS Docs**: https://tailwindcss.com/docs
- **Chart.js Docs**: https://www.chartjs.org/docs/
- **WCAG Quick Reference**: https://www.w3.org/WAI/WCAG21/quickref/
- **Phoenix LiveView Guide**: https://hexdocs.pm/phoenix_live_view/

---

**Last Updated**: 2025-10-17
**Version**: 1.0.0
**Compliance**: 100% Flowbite, WCAG 2.1 AA, TailwindCSS-First

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
