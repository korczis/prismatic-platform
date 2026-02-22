# Flowbite Landing Page Implementation Guide

## Summary of Required Changes

Based on comprehensive analysis of `/apps/prismatic_web/lib/prismatic_web/live/landing_live.ex`,
here are the specific changes needed to achieve Flowbite design consistency:

## 1. Card Structure Standardization (9 instances)

### Current Pattern (INCORRECT):

```html
<div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-6 border border-gray-200 dark:border-gray-700">
  <div class="flex items-center justify-between mb-4">
    <!-- Header content mixed with body -->
  </div>
  <!-- Content continues without proper separation -->
</div>
```

### Flowbite Pattern (CORRECT):

```html
<div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
  <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
    <!-- Dedicated header section -->
  </div>
  <div class="p-6">
    <!-- Dedicated content section -->
  </div>
</div>
```

### Specific Lines to Change:

**live_metrics_preview function (Line ~410):**

- Change: `<div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-6`
- To: `<div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">`
- Apply header/content structure with `px-6 py-4` and `p-6`

**interactive_features_grid function (Line ~481):**

- Change: `rounded-xl shadow-lg hover:shadow-2xl`
- To: `rounded-lg shadow-lg hover:shadow-xl`
- Apply proper header/content separation

**performance_stats_grid function (Line ~679):**

- Change: `rounded-xl shadow-lg p-8`
- To: `rounded-lg shadow-lg` with `p-6` content padding
- Remove gradient backgrounds, use solid `bg-indigo-600`, `bg-emerald-600`

**architecture_overview function (Line ~775):**

- Change: `rounded-xl shadow-lg p-8`
- To: `rounded-lg shadow-lg p-6`

## 2. Spacing Standardization

### Grid Gaps (4 instances):

- Change: `gap-8` → `gap-6` (Lines 408, 479, 676)
- Keep: `gap-6` in adapter_status_grid (already correct)

### Section Spacing:

- Maintain: `py-16` for section padding
- Maintain: `mb-12` for section header margins

## 3. Color Scheme Updates

### Status Indicators (Multiple instances):

```elixir
# BEFORE:
"live" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
"beta" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
"warning" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

# AFTER (Flowbite compliant):
"live" -> "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"
"beta" -> "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"
"warning" -> "bg-amber-100 text-amber-800 dark:bg-amber-900 dark:text-amber-300"
```

### Metric Colors (Lines 439, 443, 447):

```elixir
# BEFORE:
"text-green-600" (CPU)
"text-blue-600" (Memory)
"text-purple-600" (Storage)

# AFTER:
"text-emerald-600 dark:text-emerald-400" (CPU)
"text-indigo-600 dark:text-indigo-400" (Memory)
"text-indigo-600 dark:text-indigo-400" (Storage)
```

### Status Dot Colors (Lines 414, 432, 458):

```elixir
# BEFORE:
"bg-green-500" 

# AFTER:
"bg-emerald-500"
```

## 4. Section Background Fixes

### Line 177:

```elixir
# BEFORE:
<section class="py-16 bg-white/50 dark:bg-gray-800/50 backdrop-blur-sm">

# AFTER:
<section class="py-16 bg-white dark:bg-gray-900">
```

## 5. Typography Improvements

### Icon Container Updates:

```elixir
# BEFORE (Line 485):
"w-12 h-12 rounded-lg bg-gradient-to-br from-indigo-500 to-purple-600 text-white shadow-lg"

# AFTER:
"w-12 h-12 rounded-lg bg-indigo-600 text-white"
```

### Performance Stats Icons (Lines 680, 700, 720, 740):

```elixir
# BEFORE:
"bg-gradient-to-br from-blue-500 to-indigo-600 rounded-full"
"bg-gradient-to-br from-green-500 to-emerald-600 rounded-full"
"bg-gradient-to-br from-purple-500 to-pink-600 rounded-full"
"bg-gradient-to-br from-orange-500 to-red-600 rounded-full"

# AFTER:
"bg-indigo-600 rounded-lg" (consistent shape and color)
"bg-emerald-600 rounded-lg"
"bg-indigo-600 rounded-lg"
"bg-emerald-600 rounded-lg"
```

## 6. Shadow Consistency

### Remove Excessive Shadows:

```elixir
# BEFORE:
"hover:shadow-2xl"
"shadow-2xl"

# AFTER:
"hover:shadow-xl"
"shadow-lg"
```

## Expected Outcome

After implementing these changes:

✅ **Consistent Card Structure**: All cards follow Flowbite header/content pattern ✅ **Standardized
Spacing**: All components use `gap-6`, `p-6`, `px-6 py-4` ✅ **Approved Colors**: Emerald for
success, Indigo for primary, Amber for warnings ✅ **Professional Shadows**: Consistent `shadow-lg`
with `hover:shadow-xl` ✅ **Improved Accessibility**: Better color contrast and visual hierarchy ✅
**Mobile-First Design**: Responsive patterns maintained ✅ **Design System Compliance**: Full
Flowbite pattern adherence

## Validation Checklist

- [ ] All cards have dedicated header and content sections
- [ ] All grid gaps are `gap-6`
- [ ] All card shadows are `shadow-lg`
- [ ] All status indicators use approved color palette
- [ ] All rounded corners use `rounded-lg`
- [ ] All backgrounds are solid (no gradients except hero)
- [ ] All icon containers are consistent size and color
- [ ] All typography follows Flowbite hierarchy

## Implementation Priority

1. **CRITICAL**: Card structure changes (affects UX consistency)
1. **HIGH**: Spacing standardization (affects visual rhythm)
1. **HIGH**: Color scheme compliance (affects brand consistency)
1. **MEDIUM**: Shadow and border consistency
1. **LOW**: Icon and typography fine-tuning

These changes will transform the landing page into a professional, Flowbite-compliant interface
while maintaining all existing functionality and improving overall user experience.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
