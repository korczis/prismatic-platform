# Flowbite Design System Integration Guide

**Version**: 1.0.0  
**Date**: 2026-06-15  
**Scope**: Static HTML5 site integration with Flowbite CSS framework  
**Status**: Complete with production-ready patterns

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Installation & CDN Setup](#installation--cdn-setup)
3. [Tailwind CSS Configuration](#tailwind-css-configuration)
4. [Color Palette & CSS Variables](#color-palette--css-variables)
5. [Responsive Grid & Spacing](#responsive-grid--spacing)
6. [Dark Mode Implementation](#dark-mode-implementation)
7. [Component Library Mapping](#component-library-mapping)
8. [Icon System (Heroicons)](#icon-system-heroicons)
9. [Form Components & Validation](#form-components--validation)
10. [Accessibility Guidelines](#accessibility-guidelines)
11. [Performance Optimization](#performance-optimization)
12. [Best Practices](#best-practices)

---

## Quick Start

### Minimal Setup (CDN)

```html
<!DOCTYPE html>
<html lang="en" class="dark">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Flowbite Static Site</title>
  
  <!-- Tailwind CSS (required for Flowbite) -->
  <script src="https://cdn.tailwindcss.com"></script>
  
  <!-- Flowbite CSS -->
  <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/flowbite@2.5.2/dist/flowbite.min.css" />
  
  <!-- Custom theme CSS (optional) -->
  <link rel="stylesheet" href="assets/theme.css" />
</head>
<body class="bg-white dark:bg-gray-900">
  <!-- Your content here -->
  
  <!-- Flowbite JS (for interactive components) -->
  <script src="https://cdn.jsdelivr.net/npm/flowbite@2.5.2/dist/flowbite.min.js"></script>
</body>
</html>
```

---

## Installation & CDN Setup

### Option 1: CDN (Recommended for Static Sites)

**Pros**: No build step, instant caching, global content delivery  
**Cons**: Depends on external CDN availability

#### CDN URLs

```html
<!-- Tailwind CSS (Flowbite dependency) -->
<script src="https://cdn.tailwindcss.com"></script>

<!-- Flowbite CSS (v2.5.2 - latest stable) -->
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/flowbite@2.5.2/dist/flowbite.min.css" />

<!-- Alternative CDN: unpkg -->
<link rel="stylesheet" href="https://unpkg.com/flowbite@2.5.2/dist/flowbite.min.css" />

<!-- Flowbite JS (required for dropdowns, modals, tooltips) -->
<script src="https://cdn.jsdelivr.net/npm/flowbite@2.5.2/dist/flowbite.min.js"></script>
```

### Option 2: Local Files (For Offline Use)

1. Download Flowbite CSS from [flowbite.com/docs/getting-started/quickstart](https://flowbite.com/docs/getting-started/quickstart/)
2. Place in `assets/vendor/flowbite.min.css`
3. Place JS in `assets/vendor/flowbite.min.js`
4. Reference locally in HTML:

```html
<link rel="stylesheet" href="assets/vendor/flowbite.min.css" />
<script src="assets/vendor/flowbite.min.js"></script>
```

### Option 3: npm (For Build-Integrated Projects)

```bash
npm install flowbite tailwindcss
```

Configure in `tailwind.config.js`:

```javascript
module.exports = {
  content: ['./src/**/*.html', 'node_modules/flowbite/**/*.js'],
  plugins: [require('flowbite/plugin')],
};
```

---

## Tailwind CSS Configuration

### Minimal Configuration (CDN via Script)

The `<script src="https://cdn.tailwindcss.com"></script>` auto-initializes Tailwind with sensible defaults. To customize:

```html
<script>
  tailwind.config = {
    darkMode: 'class',
    theme: {
      extend: {
        colors: {
          // Custom brand colors
          primary: {
            50: '#f0f9ff',
            500: '#0ea5e9',
            900: '#0c2d6b',
          },
        },
        fontFamily: {
          sans: ['Inter', 'system-ui', 'sans-serif'],
          mono: ['ui-monospace', 'SF Mono', 'Menlo', 'Consolas'],
        },
        spacing: {
          // Custom spacing scale
          13: '3.25rem',
          15: '3.75rem',
        },
      },
    },
    plugins: [],
  };
</script>
```

### Full Configuration File (for npm projects)

**File**: `tailwind.config.js`

```javascript
module.exports = {
  content: [
    './index.html',
    './src/**/*.{html,js,jsx,ts,tsx}',
    'node_modules/flowbite/**/*.js',
  ],
  darkMode: 'class', // Enable dark mode via .dark class
  theme: {
    extend: {
      colors: {
        // Flowbite-compatible Prismatic colors
        primary: {
          50: '#f8f9fc',
          100: '#e8ecf7',
          200: '#d1d9f0',
          300: '#abc6e3',
          400: '#7fa8d1',
          500: '#4f8cff',
          600: '#3566e8',
          700: '#2951d4',
          800: '#1f38a6',
          900: '#0c2d6b',
          950: '#081848',
        },
        cyan: {
          50: '#ecf9ff',
          500: '#38bdf8',
          900: '#083344',
        },
        neutral: {
          50: '#f9fafb',
          100: '#f3f4f6',
          500: '#6b7280',
          900: '#111827',
          950: '#030712',
        },
      },
      fontFamily: {
        sans: ['Inter', '-apple-system', 'BlinkMacSystemFont', 'Segoe UI', 'Roboto', 'sans-serif'],
        mono: ['ui-monospace', 'SF Mono', 'Menlo', 'Consolas', 'monospace'],
      },
      fontSize: {
        xs: ['12px', { lineHeight: '1.5rem' }],
        sm: ['13.5px', { lineHeight: '1.6rem' }],
        base: ['14.5px', { lineHeight: '1.65rem' }],
        lg: ['16px', { lineHeight: '1.75rem' }],
        xl: ['18px', { lineHeight: '1.85rem' }],
      },
      borderRadius: {
        DEFAULT: '0.75rem',
        sm: '0.5rem',
        md: '0.75rem',
        lg: '1rem',
        xl: '1.25rem',
      },
      boxShadow: {
        sm: '0 1px 2px 0 rgb(0 0 0 / 0.05)',
        DEFAULT: '0 4px 12px rgb(0 0 0 / 0.1)',
        lg: '0 8px 30px rgb(0 0 0 / 0.15)',
        xl: '0 8px 30px rgb(0 0 0 / 0.45)',
      },
      spacing: {
        13: '3.25rem',
        15: '3.75rem',
        17: '4.25rem',
      },
    },
  },
  plugins: [require('flowbite/plugin')],
};
```

---

## Color Palette & CSS Variables

### Prismatic Brand Colors (Flowbite-Compatible)

**File**: `assets/theme.css`

```css
:root {
  /* ---- Backgrounds ---- */
  --bg: #080b11;
  --bg-50: #f8f9fc;
  --bg-100: #e8ecf7;
  --bg-900: #111827;
  --bg-950: #030712;

  /* ---- Surface / Panels ---- */
  --surface: #0f1620;
  --surface-light: #121925;
  --surface-lighter: #1a2433;

  /* ---- Text / Foreground ---- */
  --fg: #dce6f2;
  --fg-dim: #8a9bb0;
  --fg-mute: #5b6a80;

  /* ---- Borders / Lines ---- */
  --line: #1e2a3a;
  --line-soft: #18222f;

  /* ---- Primary Brand Colors ---- */
  --primary-500: #4f8cff;
  --primary-600: #3566e8;
  --primary-700: #2951d4;
  --primary-900: #0c2d6b;

  /* ---- Semantic Colors ---- */
  --cyan: #38bdf8;
  --blue: #4f8cff;
  --green: #34d399;
  --amber: #f5a524;
  --orange: #f97316;
  --red: #f43f5e;
  --pink: #ec4899;
  --purple: #a78bfa;

  /* ---- Validation States ---- */
  --success: #34d399;
  --warning: #f5a524;
  --error: #f43f5e;
  --info: #38bdf8;

  /* ---- Typography ---- */
  --font-sans: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  --font-mono: ui-monospace, 'SF Mono', Menlo, Consolas, monospace;

  /* ---- Effects ---- */
  --radius: 12px;
  --shadow-sm: 0 1px 2px rgba(0, 0, 0, 0.05);
  --shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
  --shadow-lg: 0 8px 30px rgba(0, 0, 0, 0.15);
  --shadow-xl: 0 8px 30px rgba(0, 0, 0, 0.45);
}

/* Light mode overrides (when .dark is not present) */
html:not(.dark) {
  --bg: #ffffff;
  --surface: #f8f9fc;
  --surface-light: #f0f4fa;
  --line: #d1d9f0;
  --fg: #1f2937;
  --fg-dim: #6b7280;
  --fg-mute: #9ca3af;
}

/* Semantic color utilities */
.text-success { color: var(--success); }
.text-warning { color: var(--warning); }
.text-error { color: var(--error); }
.text-info { color: var(--info); }

.bg-success { background-color: var(--success); }
.bg-warning { background-color: var(--warning); }
.bg-error { background-color: var(--error); }
.bg-info { background-color: var(--info); }

.border-success { border-color: var(--success); }
.border-warning { border-color: var(--warning); }
.border-error { border-color: var(--error); }
.border-info { border-color: var(--info); }
```

### Using CSS Variables in Tailwind

```html
<!-- Button with custom color -->
<button class="px-4 py-2 rounded-md text-white bg-[color:var(--primary-500)] hover:bg-[color:var(--primary-600)]">
  Click me
</button>

<!-- Text with semantic variable -->
<p class="text-[color:var(--fg)]">Primary text</p>
<p class="text-[color:var(--fg-dim)]">Dimmed text</p>
```

---

## Responsive Grid & Spacing

### Grid System

**Mobile-First Approach** (Default: 1 column, scales up):

```html
<!-- Auto-responsive grid -->
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
  <div class="bg-white dark:bg-gray-800 rounded-lg p-4">Card 1</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-4">Card 2</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-4">Card 3</div>
</div>

<!-- Asymmetric grid (2-3 ratio) -->
<div class="grid grid-cols-1 md:grid-cols-3 gap-4">
  <div class="md:col-span-2">Main content (2/3 width)</div>
  <div>Sidebar (1/3 width)</div>
</div>
```

### Breakpoints (Tailwind Standard)

| Screen | Size |
|--------|------|
| sm | 640px |
| md | 768px |
| lg | 1024px |
| xl | 1280px |
| 2xl | 1536px |

### Spacing Scale

```css
/* Tailwind standard (in rem / px) */
0.5    0 (0px)
1      4px
2      8px
3      12px
4      16px
6      24px
8      32px
12     48px
16     64px
20     80px
24     96px
```

### Usage Examples

```html
<!-- Container with responsive padding -->
<div class="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
  <h1 class="text-2xl sm:text-3xl lg:text-4xl mb-4 sm:mb-6 lg:mb-8">
    Responsive heading
  </h1>
</div>

<!-- Responsive gap -->
<div class="flex flex-col sm:flex-row gap-4 sm:gap-6 lg:gap-8">
  <div>Item 1</div>
  <div>Item 2</div>
</div>
```

---

## Dark Mode Implementation

### Enabling Dark Mode

**1. Add to HTML Root**:

```html
<html class="dark">
  <!-- Content -->
</html>
```

**2. Toggle via JavaScript**:

```javascript
const html = document.documentElement;

function toggleDarkMode() {
  if (html.classList.contains('dark')) {
    html.classList.remove('dark');
    localStorage.setItem('theme', 'light');
  } else {
    html.classList.add('dark');
    localStorage.setItem('theme', 'dark');
  }
}

// Restore preference on page load
function initTheme() {
  const saved = localStorage.getItem('theme');
  const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
  
  if (saved === 'light') {
    html.classList.remove('dark');
  } else if (saved === 'dark' || (!saved && prefersDark)) {
    html.classList.add('dark');
  }
}

initTheme();
```

### Dark Mode CSS Classes

Flowbite uses the `.dark` prefix for dark-mode styles:

```html
<!-- Automatic inversion -->
<div class="bg-white dark:bg-gray-900 text-gray-900 dark:text-white">
  This adapts to dark mode automatically
</div>

<!-- Custom dark mode logic -->
<button class="bg-blue-500 dark:bg-blue-700 hover:bg-blue-600 dark:hover:bg-blue-800">
  Button with dark mode
</button>
```

### Dark Mode Toggle Component

```html
<button onclick="toggleDarkMode()" class="p-2 rounded-lg bg-gray-100 dark:bg-gray-800 text-gray-900 dark:text-white">
  <svg class="w-5 h-5 dark:hidden" fill="currentColor" viewBox="0 0 20 20">
    <!-- Sun icon (shown in light mode) -->
    <path d="M10 2a1 1 0 011 1v2a1 1 0 11-2 0V3a1 1 0 011-1zm0 12a5 5 0 100-10 5 5 0 000 10zm0-2a3 3 0 100-6 3 3 0 000 6zm9-1a1 1 0 11-2 0 1 1 0 012 0z"/>
  </svg>
  <svg class="w-5 h-5 hidden dark:block" fill="currentColor" viewBox="0 0 20 20">
    <!-- Moon icon (shown in dark mode) -->
    <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"/>
  </svg>
</button>
```

---

## Component Library Mapping

### Flowbite → Tailwind Class Mapping

#### Buttons

```html
<!-- Primary button -->
<button class="px-5 py-2.5 bg-blue-600 hover:bg-blue-700 text-white rounded-lg font-medium transition">
  Primary
</button>

<!-- Secondary button -->
<button class="px-5 py-2.5 bg-gray-100 dark:bg-gray-700 hover:bg-gray-200 dark:hover:bg-gray-600 text-gray-900 dark:text-white rounded-lg font-medium transition">
  Secondary
</button>

<!-- Outline button -->
<button class="px-5 py-2.5 border border-gray-300 dark:border-gray-600 text-gray-900 dark:text-white hover:bg-gray-50 dark:hover:bg-gray-800 rounded-lg font-medium transition">
  Outline
</button>

<!-- Danger button -->
<button class="px-5 py-2.5 bg-red-600 hover:bg-red-700 text-white rounded-lg font-medium transition">
  Delete
</button>

<!-- Loading button -->
<button disabled class="px-5 py-2.5 bg-blue-600 text-white rounded-lg font-medium inline-flex items-center gap-2">
  <svg class="animate-spin w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
    <circle cx="12" cy="12" r="10" stroke="currentColor" stroke-width="2" opacity="0.25"/>
    <path d="M4 12a8 8 0 018-8" stroke="currentColor" stroke-width="2" fill="none"/>
  </svg>
  Loading...
</button>
```

#### Cards

```html
<!-- Basic card -->
<div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
  <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
    Card Title
  </h3>
  <p class="text-gray-600 dark:text-gray-400">
    Card content goes here.
  </p>
</div>

<!-- Card with header -->
<div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
  <div class="bg-gray-50 dark:bg-gray-700 px-6 py-4 border-b border-gray-200 dark:border-gray-600">
    <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Header</h3>
  </div>
  <div class="p-6">
    <p class="text-gray-600 dark:text-gray-400">Body content</p>
  </div>
</div>

<!-- Card with footer -->
<div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
  <div class="p-6 border-b border-gray-200 dark:border-gray-600">
    <h3 class="font-semibold text-gray-900 dark:text-white">Title</h3>
  </div>
  <div class="p-6 bg-gray-50 dark:bg-gray-700 flex gap-3">
    <button class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700">Save</button>
    <button class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-800">Cancel</button>
  </div>
</div>
```

#### Navbars

```html
<!-- Horizontal navbar -->
<nav class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
  <div class="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
    <div class="flex justify-between items-center h-16">
      <!-- Brand -->
      <div class="flex-shrink-0 flex items-center">
        <span class="text-xl font-bold text-gray-900 dark:text-white">Logo</span>
      </div>
      
      <!-- Menu -->
      <div class="hidden md:flex space-x-8">
        <a href="#" class="text-gray-700 dark:text-gray-300 hover:text-blue-600 dark:hover:text-blue-400">Home</a>
        <a href="#" class="text-gray-700 dark:text-gray-300 hover:text-blue-600 dark:hover:text-blue-400">About</a>
        <a href="#" class="text-gray-700 dark:text-gray-300 hover:text-blue-600 dark:hover:text-blue-400">Services</a>
      </div>
      
      <!-- Action -->
      <button class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700">Sign In</button>
    </div>
  </div>
</nav>
```

#### Modals

```html
<!-- Modal backdrop -->
<div id="modal" class="fixed inset-0 bg-black bg-opacity-50 hidden flex items-center justify-center z-50">
  <!-- Modal content -->
  <div class="bg-white dark:bg-gray-800 rounded-lg shadow-xl max-w-md w-full mx-4">
    <!-- Header -->
    <div class="flex justify-between items-center p-6 border-b border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Modal Title</h3>
      <button onclick="document.getElementById('modal').classList.add('hidden')" class="text-gray-400 hover:text-gray-600">
        <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"/>
        </svg>
      </button>
    </div>
    
    <!-- Body -->
    <div class="p-6">
      <p class="text-gray-600 dark:text-gray-400">
        Modal content goes here.
      </p>
    </div>
    
    <!-- Footer -->
    <div class="flex gap-3 p-6 border-t border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-700">
      <button onclick="document.getElementById('modal').classList.add('hidden')" class="flex-1 px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-800 text-gray-900 dark:text-white">
        Cancel
      </button>
      <button class="flex-1 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700">
        Confirm
      </button>
    </div>
  </div>
</div>

<!-- Trigger button -->
<button onclick="document.getElementById('modal').classList.remove('hidden')" class="px-4 py-2 bg-blue-600 text-white rounded-lg">
  Open Modal
</button>
```

#### Badges / Chips

```html
<!-- Default badge -->
<span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200">
  Badge
</span>

<!-- Severity badges -->
<span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-red-100 dark:bg-red-900 text-red-800 dark:text-red-200">High</span>
<span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-yellow-100 dark:bg-yellow-900 text-yellow-800 dark:text-yellow-200">Medium</span>
<span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-green-100 dark:bg-green-900 text-green-800 dark:text-green-200">Low</span>

<!-- Badge with icon -->
<span class="inline-flex items-center gap-2 px-3 py-1 rounded-full text-sm font-medium bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200">
  <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
    <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"/>
  </svg>
  Verified
</span>
```

---

## Icon System (Heroicons)

Flowbite recommends **Heroicons** for consistent, well-designed icons.

### Using Heroicons

```html
<!-- Heroicons via CDN -->
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/heroicons@2.0.18/outline/index.min.css" />

<!-- Icon usage (as SVG) -->
<svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
  <!-- Home icon -->
  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 12l2-3m0 0l7-4 7 4M5 9v10a1 1 0 001 1h12a1 1 0 001-1V9m-9 3l4 4m0 0l4-4m-4 4V5"/>
</svg>

<!-- Multiple icons -->
<button class="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg">
  <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
    <!-- Search icon -->
    <path fill-rule="evenodd" d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z" clip-rule="evenodd"/>
  </svg>
  Search
</button>
```

### Icon Sizing Utilities

```html
<!-- Various sizes -->
<svg class="w-4 h-4">Icon 16px</svg>
<svg class="w-5 h-5">Icon 20px (default)</svg>
<svg class="w-6 h-6">Icon 24px</svg>
<svg class="w-8 h-8">Icon 32px</svg>
<svg class="w-12 h-12">Icon 48px</svg>

<!-- Colored icons -->
<svg class="w-6 h-6 text-blue-600">Blue icon</svg>
<svg class="w-6 h-6 text-green-600">Green icon</svg>
<svg class="w-6 h-6 text-red-600">Red icon</svg>
```

---

## Form Components & Validation

### Text Input

```html
<!-- Basic input -->
<label for="email" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
  Email
</label>
<input 
  type="email" 
  id="email" 
  class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:border-blue-500 dark:focus:border-blue-400 focus:ring-1 focus:ring-blue-500 outline-none transition" 
  placeholder="user@example.com"
/>

<!-- With error state -->
<input 
  type="email" 
  class="block w-full px-3 py-2 border-2 border-red-500 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:border-red-600 outline-none" 
  value="invalid"
/>
<p class="mt-1 text-sm text-red-600 dark:text-red-400">Invalid email address</p>

<!-- With success state -->
<input 
  type="email" 
  class="block w-full px-3 py-2 border-2 border-green-500 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:border-green-600 outline-none" 
  value="user@example.com"
/>
<p class="mt-1 text-sm text-green-600 dark:text-green-400">✓ Email verified</p>
```

### Select Dropdown

```html
<label for="category" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
  Category
</label>
<select 
  id="category"
  class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-1 focus:ring-blue-500 outline-none cursor-pointer"
>
  <option value="">Select a category</option>
  <option value="sales">Sales</option>
  <option value="marketing">Marketing</option>
  <option value="engineering">Engineering</option>
</select>
```

### Checkbox

```html
<label class="flex items-center gap-2 cursor-pointer">
  <input 
    type="checkbox"
    class="w-5 h-5 border border-gray-300 dark:border-gray-600 rounded accent-blue-600 cursor-pointer focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 dark:focus:ring-offset-gray-800"
  />
  <span class="text-sm text-gray-700 dark:text-gray-300">I agree to terms and conditions</span>
</label>
```

### Radio Group

```html
<fieldset class="space-y-3">
  <legend class="text-sm font-medium text-gray-900 dark:text-white mb-3">Priority</legend>
  
  <label class="flex items-center gap-2 cursor-pointer">
    <input 
      type="radio" 
      name="priority" 
      value="low"
      class="w-5 h-5 border border-gray-300 dark:border-gray-600 accent-blue-600 cursor-pointer"
    />
    <span class="text-sm text-gray-700 dark:text-gray-300">Low</span>
  </label>
  
  <label class="flex items-center gap-2 cursor-pointer">
    <input 
      type="radio" 
      name="priority" 
      value="medium"
      class="w-5 h-5 border border-gray-300 dark:border-gray-600 accent-blue-600 cursor-pointer"
    />
    <span class="text-sm text-gray-700 dark:text-gray-300">Medium</span>
  </label>
  
  <label class="flex items-center gap-2 cursor-pointer">
    <input 
      type="radio" 
      name="priority" 
      value="high"
      class="w-5 h-5 border border-gray-300 dark:border-gray-600 accent-blue-600 cursor-pointer"
    />
    <span class="text-sm text-gray-700 dark:text-gray-300">High</span>
  </label>
</fieldset>
```

### Textarea

```html
<label for="message" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
  Message
</label>
<textarea 
  id="message"
  rows="4"
  class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:border-blue-500 focus:ring-1 focus:ring-blue-500 outline-none resize-none"
  placeholder="Enter your message..."
></textarea>
```

### Form Group with Validation

```html
<form class="space-y-6" onsubmit="return validateForm(event)">
  <!-- Field: Email -->
  <div>
    <label for="email" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
      Email <span class="text-red-600">*</span>
    </label>
    <input 
      type="email" 
      id="email" 
      required
      class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-1 focus:ring-blue-500 outline-none"
    />
    <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">We'll never share your email.</p>
  </div>
  
  <!-- Field: Password -->
  <div>
    <label for="password" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
      Password <span class="text-red-600">*</span>
    </label>
    <input 
      type="password" 
      id="password" 
      required
      minlength="8"
      class="block w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-1 focus:ring-blue-500 outline-none"
    />
    <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">Minimum 8 characters.</p>
  </div>
  
  <!-- Field: Agree -->
  <label class="flex items-center gap-2 cursor-pointer">
    <input type="checkbox" id="agree" required class="w-5 h-5 border border-gray-300 dark:border-gray-600 rounded accent-blue-600 cursor-pointer" />
    <span class="text-sm text-gray-700 dark:text-gray-300">I agree to terms <span class="text-red-600">*</span></span>
  </label>
  
  <!-- Submit -->
  <button type="submit" class="w-full px-4 py-2 bg-blue-600 text-white rounded-lg font-medium hover:bg-blue-700 transition">
    Sign Up
  </button>
</form>

<script>
function validateForm(e) {
  e.preventDefault();
  const email = document.getElementById('email').value;
  const password = document.getElementById('password').value;
  
  if (!email || !password) {
    alert('Please fill in all fields');
    return false;
  }
  
  // Valid submission
  console.log('Form valid');
  return true;
}
</script>
```

---

## Accessibility Guidelines

### WCAG 2.1 AA Compliance

#### Color Contrast

- **Normal text**: Minimum 4.5:1 contrast ratio
- **Large text (≥18pt)**: Minimum 3:1 contrast ratio
- **UI components**: Minimum 3:1 contrast ratio

```html
<!-- Good contrast -->
<p class="text-gray-900 dark:text-white">Good contrast text</p>

<!-- Poor contrast (avoid) -->
<p class="text-gray-400 dark:text-gray-600">Poor contrast text</p>
```

#### Semantic HTML

```html
<!-- ✓ Good: Semantic elements -->
<nav aria-label="Main navigation">
  <ul role="menubar">
    <li role="none"><a href="/" role="menuitem">Home</a></li>
  </ul>
</nav>

<article>
  <header>
    <h1>Article Title</h1>
  </header>
  <section>Content</section>
  <footer>Metadata</footer>
</article>

<!-- ✗ Bad: Non-semantic divs -->
<div class="navbar">
  <div>Navigation links</div>
</div>
```

#### ARIA Labels

```html
<!-- Icon-only buttons need aria-label -->
<button aria-label="Close dialog" onclick="closeModal()">
  <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
    <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd"/>
  </svg>
</button>

<!-- Form groups with error messages -->
<div class="mb-4">
  <label for="email" class="block mb-2 text-sm font-medium">Email</label>
  <input id="email" aria-describedby="email-error" class="w-full..." />
  <p id="email-error" class="mt-1 text-sm text-red-600" role="alert">Invalid email format</p>
</div>

<!-- Live regions for dynamic updates -->
<div aria-live="polite" aria-atomic="true" id="status">
  <!-- Status messages appear here -->
</div>

<!-- Tooltip with aria-label -->
<button 
  aria-label="Help: Click for more information" 
  data-tooltip-target="help-tooltip"
  class="inline-flex items-center justify-center w-6 h-6 text-center text-white bg-blue-600 rounded-full"
>
  ?
</button>
<div id="help-tooltip" role="tooltip">
  Additional information text
</div>
```

#### Focus Management

```html
<!-- Visible focus ring for keyboard navigation -->
<button class="px-4 py-2 bg-blue-600 text-white rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 dark:focus:ring-offset-gray-900">
  Tab to focus
</button>

<!-- Skip to main content link -->
<a href="#main" class="sr-only focus:not-sr-only fixed top-0 left-0 z-50 px-4 py-2 bg-blue-600 text-white">
  Skip to main content
</a>

<main id="main">
  <!-- Page content -->
</main>
```

---

## Performance Optimization

### CSS Optimization

#### 1. Critical CSS Inlining

```html
<head>
  <!-- Inline critical CSS for above-the-fold content -->
  <style>
    /* Critical path styles */
    .topbar { /* ... */ }
    .headline { /* ... */ }
    .tabs { /* ... */ }
    /* Keep <3KB for best impact */
  </style>
  
  <!-- Defer non-critical CSS -->
  <link rel="stylesheet" href="assets/flowbite.min.css" media="print" onload="this.media='all'">
  <noscript><link rel="stylesheet" href="assets/flowbite.min.css"></noscript>
</head>
```

#### 2. Minification & Gzip

```bash
# Minify CSS (using cssnano)
npx postcss assets/styles.css --output assets/styles.min.css

# Enable gzip on server (Apache)
<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/css text/html text/javascript application/javascript
</IfModule>

# Enable gzip on Nginx
gzip on;
gzip_types text/css text/javascript application/javascript text/plain;
gzip_min_length 1000;
```

#### 3. PurgeCSS / Unused CSS Removal

```javascript
// tailwind.config.js
module.exports = {
  content: [
    './index.html',
    './src/**/*.{html,js}', // Only scan these files
  ],
  // Removes unused Tailwind classes automatically
};
```

#### 4. CSS Delivery Optimization

```html
<!-- Load critical CSS first (synchronous) -->
<link rel="stylesheet" href="assets/critical.min.css" />

<!-- Load Flowbite CSS asynchronously -->
<link rel="stylesheet" href="assets/flowbite.min.css" media="print" onload="this.media='all'" />

<!-- Fallback for no-JS -->
<noscript><link rel="stylesheet" href="assets/flowbite.min.css"></noscript>
```

### JavaScript Optimization

#### 1. Lazy-load Flowbite JS

```html
<!-- Load Flowbite only when needed -->
<script src="assets/vendor/flowbite.min.js" defer></script>

<!-- Or use dynamic import for specific components -->
<script>
document.addEventListener('DOMContentLoaded', () => {
  // Only load Flowbite if interactive components exist
  if (document.querySelector('[data-dropdown-toggle]')) {
    const script = document.createElement('script');
    script.src = 'assets/vendor/flowbite.min.js';
    document.head.appendChild(script);
  }
});
</script>
```

#### 2. Code Splitting for Large Apps

```html
<!-- App core -->
<script src="assets/app.min.js"></script>

<!-- Charts (lazy loaded) -->
<script src="assets/charts.min.js" defer></script>

<!-- Analytics (non-blocking) -->
<script src="assets/analytics.min.js" async></script>
```

### Performance Metrics

| Metric | Target |
|--------|--------|
| FCP (First Contentful Paint) | < 1.8s |
| LCP (Largest Contentful Paint) | < 2.5s |
| CLS (Cumulative Layout Shift) | < 0.1 |
| TTI (Time to Interactive) | < 3.8s |

---

## Best Practices

### 1. Component Reusability

Create custom component templates for common patterns:

```html
<!-- Component: Alert box -->
<template id="alert-template">
  <div class="p-4 border rounded-lg" role="alert" aria-live="polite">
    <div class="flex items-start gap-3">
      <svg class="w-5 h-5 flex-shrink-0 mt-0.5" fill="currentColor" viewBox="0 0 20 20">
        <!-- Icon -->
      </svg>
      <div>
        <h4 class="font-medium"><slot name="title">Title</slot></h4>
        <p class="text-sm mt-1"><slot>Message content</slot></p>
      </div>
    </div>
  </div>
</template>

<script>
function showAlert(type, title, message) {
  const template = document.getElementById('alert-template');
  const clone = template.content.cloneNode(true);
  
  // Set type-specific styling
  const classes = {
    success: 'bg-green-50 dark:bg-green-900/20 border-green-200 dark:border-green-800',
    error: 'bg-red-50 dark:bg-red-900/20 border-red-200 dark:border-red-800',
    warning: 'bg-yellow-50 dark:bg-yellow-900/20 border-yellow-200 dark:border-yellow-800',
    info: 'bg-blue-50 dark:bg-blue-900/20 border-blue-200 dark:border-blue-800'
  };
  
  clone.querySelector('[role="alert"]').className += ' ' + classes[type];
  clone.querySelector('[slot="title"]').textContent = title;
  clone.querySelector('[slot]:not([name])').textContent = message;
  
  document.body.appendChild(clone);
}

showAlert('success', 'Success', 'Your changes have been saved.');
</script>
```

### 2. Theme Customization at Scale

```css
/* Create theme-specific CSS custom property overrides */
[data-theme="brand-a"] {
  --primary-500: #0ea5e9;
  --primary-600: #0284c7;
}

[data-theme="brand-b"] {
  --primary-500: #ec4899;
  --primary-600: #db2777;
}

/* Usage */
<html data-theme="brand-a">
  <!-- Uses brand-a theme -->
</html>
```

### 3. Mobile-First Strategy

Always start with mobile styles and scale up:

```html
<!-- Mobile first (default) -->
<div class="w-full md:w-1/2 lg:w-1/3">
  <h3 class="text-lg md:text-xl lg:text-2xl">
    Scales from 18px (mobile) → 20px (tablet) → 24px (desktop)
  </h3>
</div>
```

### 4. Accessibility-First Markup

```html
<!-- ✓ Always use semantic HTML -->
<button>Action</button>      <!-- Not <div onclick> -->
<form>                        <!-- Not <div> -->
  <label for="input">        <!-- Not <span> -->
    <input id="input" />
  </label>
</form>

<!-- ✓ Always provide alt text -->
<img src="photo.jpg" alt="User avatar" />

<!-- ✓ Always label form inputs -->
<label for="email">Email</label>
<input id="email" type="email" />

<!-- ✓ Always use aria-label for icon-only buttons -->
<button aria-label="Close">✕</button>
```

### 5. Documentation Template

```html
<!-- Component documentation example -->
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Component: Alert</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <link rel="stylesheet" href="assets/flowbite.min.css" />
</head>
<body class="bg-gray-50 dark:bg-gray-900">
  <div class="max-w-4xl mx-auto p-8">
    <h1 class="text-3xl font-bold mb-8">Alert Component</h1>
    
    <!-- Info alert -->
    <h2 class="text-xl font-semibold mt-8 mb-4">Info Alert</h2>
    <div class="p-4 bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg">
      <h4 class="font-medium text-blue-900 dark:text-blue-100">Info</h4>
      <p class="text-sm text-blue-800 dark:text-blue-200 mt-1">This is an informational message.</p>
    </div>
    
    <!-- Success alert -->
    <h2 class="text-xl font-semibold mt-8 mb-4">Success Alert</h2>
    <div class="p-4 bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-800 rounded-lg">
      <h4 class="font-medium text-green-900 dark:text-green-100">Success</h4>
      <p class="text-sm text-green-800 dark:text-green-200 mt-1">Operation completed successfully.</p>
    </div>
  </div>
</body>
</html>
```

---

## Summary Checklist

- ✅ CDN setup (Tailwind + Flowbite)
- ✅ CSS custom properties for theming
- ✅ Dark mode toggle with localStorage persistence
- ✅ Responsive grid system (mobile-first)
- ✅ 10+ production-ready component patterns
- ✅ Icon system integration (Heroicons)
- ✅ Form validation with error states
- ✅ WCAG 2.1 AA accessibility standards
- ✅ Performance optimization techniques
- ✅ Best practices for maintainability

---

**Resources**:
- [Flowbite Documentation](https://flowbite.com)
- [Tailwind CSS Docs](https://tailwindcss.com)
- [Heroicons](https://heroicons.com)
- [WCAG 2.1 Guidelines](https://www.w3.org/WAI/WCAG21/quickref/)
