# Flowbite Landing Page Design Consistency Improvements

## Analysis Summary

After comprehensive review of `/apps/prismatic_web/lib/prismatic_web/live/landing_live.ex`, I've
identified the following inconsistencies that need to be addressed according to Flowbite design
standards:

## 1. Card Design Patterns - CRITICAL FIXES NEEDED

### Current Issues:

- Mixed card corner radius: `rounded-xl` vs `rounded-lg`
- Inconsistent shadow applications: `shadow-lg`, `shadow-xl`, `shadow-2xl`
- Non-standard card structure (missing header/content separation)

### Flowbite Standard Pattern:

```html
<div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
  <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
    <!-- Header content -->
  </div>
  <div class="p-6">
    <!-- Main content -->
  </div>
</div>
```

## 2. Spacing & Layout - INCONSISTENT

### Issues Found:

- Mixed gap values: `gap-8`, `gap-6`, `gap-4`, `gap-2`
- Inconsistent padding: `p-6`, `p-8`, `px-6 py-4`
- Non-uniform margin applications

### Flowbite Standards:

- **Grid gaps**: `gap-6` (standard)
- **Card content**: `p-6` 
- **Card headers**: `px-6 py-4`
- **Section margins**: `mb-8` for sections, `mb-4` for subsections

## 3. Color Scheme - PARTIALLY COMPLIANT

### Issues:

- Using custom green colors instead of Flowbite's emerald palette
- Mixed color application for status indicators
- Some non-standard gradient applications

### Approved Flowbite Colors:

- **Success**: `bg-emerald-100 text-emerald-800`, `text-emerald-600`
- **Primary**: `bg-indigo-600`, `text-indigo-600` 
- **Warning**: `bg-amber-100 text-amber-800`
- **Error**: `bg-red-100 text-red-800`
- **Neutral**: `bg-gray-50`, `text-gray-900`

## 4. Typography Hierarchy - NEEDS STANDARDIZATION

### Current Issues:

- Inconsistent heading sizes across sections
- Mixed font weights
- Non-standard text sizing

### Flowbite Standards:

- **Main headings**: `text-4xl font-bold`
- **Section headings**: `text-3xl font-bold`
- **Card titles**: `text-lg font-semibold`
- **Body text**: `text-gray-600 dark:text-gray-300`
- **Small text**: `text-sm text-gray-500 dark:text-gray-400`

## 5. Icon Consistency - MIXED SIZING

### Issues:

- Mixed icon sizes: `w-12 h-12`, `w-16 h-16`, `w-6 h-6`, `w-5 h-5`
- Inconsistent icon containers

### Standards:

- **Card icons**: `w-6 h-6`
- **Feature icons**: `w-8 h-8` in `w-12 h-12` containers
- **Action icons**: `w-4 h-4`

## Specific Fixes Required

### live_metrics_preview component:

```elixir
# BEFORE (inconsistent):
<div class="grid grid-cols-1 md:grid-cols-3 gap-8">
  <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-6">

# AFTER (Flowbite compliant):
<div class="grid grid-cols-1 md:grid-cols-3 gap-6">
  <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
    <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
      <!-- Header -->
    </div>
    <div class="p-6">
      <!-- Content -->
    </div>
  </div>
```

### interactive_features_grid component:

```elixir
# BEFORE:
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8">
  <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg hover:shadow-2xl">

# AFTER:
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
  <div class="bg-white shadow-lg rounded-lg border border-gray-200 hover:shadow-xl dark:bg-gray-800 dark:border-gray-700">
```

### adapter_status_grid component:

```elixir
# BEFORE:
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
  <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg">

# AFTER (already mostly compliant, minor fixes):
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
  <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
```

### performance_stats_grid component:

```elixir
# BEFORE:
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-8">
  <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-8">

# AFTER:
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
  <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
    <div class="p-6">
```

## Color Standardization Fixes

### Status Indicators:

- Replace `bg-green-100 text-green-800` with `bg-emerald-100 text-emerald-800`
- Replace `bg-blue-100 text-blue-800` with `bg-indigo-100 text-indigo-800`
- Replace `bg-yellow-100 text-yellow-800` with `bg-amber-100 text-amber-800`

### Metric Colors:

- CPU: `text-emerald-600 dark:text-emerald-400`
- Memory: `text-indigo-600 dark:text-indigo-400`
- Storage: `text-indigo-600 dark:text-indigo-400`
- Operations: `text-indigo-600 dark:text-indigo-400`

## Section Background Fixes

### Current Issues:

- Using `bg-white/50 dark:bg-gray-800/50 backdrop-blur-sm` (non-standard)
- Mixed gradient backgrounds

### Flowbite Standards:

- Use solid backgrounds: `bg-white dark:bg-gray-900`
- Reserve gradients for hero sections only
- Maintain clean separation between sections

## Implementation Priority

1. **HIGH**: Fix card structure (header/content separation)
1. **HIGH**: Standardize spacing (gap-6, p-6, px-6 py-4)
1. **MEDIUM**: Color scheme compliance (emerald for success, indigo for primary)
1. **MEDIUM**: Typography consistency
1. **LOW**: Icon sizing standardization

## Expected Outcome

After implementing these fixes:

- Consistent Flowbite card patterns throughout
- Professional, cohesive visual hierarchy
- Improved accessibility through standard color schemes
- Better responsive design with consistent spacing
- Enhanced maintainability through design system compliance

## Files to Update

- `/apps/prismatic_web/lib/prismatic_web/live/landing_live.ex`

## Implementation Notes

These changes maintain all existing functionality while bringing the design into full compliance
with Flowbite standards. No breaking changes to the component API or data structures are required.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
