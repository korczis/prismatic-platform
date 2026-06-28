# Responsive Grid & Breakpoint Guide

**Framework**: Tailwind CSS (Mobile-First)  
**Default Font Size**: 16px  
**Color Scheme**: Dark-first (fallback to light)

---

## Breakpoint Scale

Tailwind CSS uses mobile-first approach: styles apply at breakpoint AND above.

| Breakpoint | Prefix | Min Width | Device Type |
|-----------|--------|-----------|-------------|
| None (default) | — | 0px | Mobile (xs-sm) |
| `sm` | `sm:` | 640px | Tablet (landscape) |
| `md` | `md:` | 768px | Tablet (portrait) |
| `lg` | `lg:` | 1024px | Desktop (small) |
| `xl` | `xl:` | 1280px | Desktop (medium) |
| `2xl` | `2xl:` | 1536px | Desktop (large) |

### Visual Breakpoint Map

```
Mobile          Tablet          Desktop
0─────640───────768────────1024────────1280────────1536
│  xs-sm   │     sm (landscape)  │    lg-xl    │   2xl
│          │     md (portrait)   │             │
│ Portrait │                     │  Landscape  │
```

---

## Mobile-First Strategy

**Core Principle**: Define mobile styles first, then enhance at larger breakpoints.

```html
<!-- CORRECT: Mobile first -->
<div class="w-full md:w-1/2 lg:w-1/3 px-4 sm:px-6 lg:px-8">
  <!-- Width: 100% mobile → 50% tablet → 33% desktop -->
  <!-- Padding: 16px mobile → 24px tablet → 32px desktop -->
</div>

<!-- WRONG: Desktop first (don't do this) -->
<div class="w-1/3 md:w-1/2 sm:w-full px-8 lg:px-6 sm:px-4">
  <!-- Confusing, reads backwards -->
</div>
```

---

## Grid System

### 12-Column Grid (Recommended)

```html
<!-- Full-width 12-column grid -->
<div class="grid grid-cols-12 gap-4">
  <!-- Full width (12/12) -->
  <div class="col-span-12">Full width</div>
  
  <!-- Two columns (6/12 each) -->
  <div class="col-span-12 sm:col-span-6">Left (mobile) / Half (tablet) </div>
  <div class="col-span-12 sm:col-span-6">Right (mobile) / Half (tablet)</div>
  
  <!-- Three columns (4/12 each) -->
  <div class="col-span-12 sm:col-span-6 lg:col-span-4">Left</div>
  <div class="col-span-12 sm:col-span-6 lg:col-span-4">Center</div>
  <div class="col-span-12 sm:col-span-6 lg:col-span-4">Right</div>
  
  <!-- Asymmetric (8/12 + 4/12) -->
  <div class="col-span-12 lg:col-span-8">Main content (2/3)</div>
  <div class="col-span-12 lg:col-span-4">Sidebar (1/3)</div>
</div>
```

### Auto-Responsive Grid

```html
<!-- Automatically responsive grid (minmax approach) -->
<div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
  <div class="bg-white dark:bg-gray-800 rounded-lg p-6">Item 1</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-6">Item 2</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-6">Item 3</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-6">Item 4</div>
</div>

<!-- With auto-fit (grid doesn't shrink below 300px per item) -->
<div class="grid gap-6" style="grid-template-columns: repeat(auto-fit, minmax(300px, 1fr))">
  <div>Item 1</div>
  <div>Item 2</div>
  <div>Item 3</div>
</div>
```

---

## Common Responsive Patterns

### Navbar (Hamburger Menu)

```html
<nav class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
  <div class="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
    <div class="flex justify-between items-center h-16">
      <!-- Logo -->
      <div class="flex-shrink-0 text-xl font-bold">Logo</div>
      
      <!-- Desktop Menu (hidden on mobile) -->
      <div class="hidden md:flex space-x-8">
        <a href="#" class="text-gray-700 dark:text-gray-300 hover:text-blue-600">Home</a>
        <a href="#" class="text-gray-700 dark:text-gray-300 hover:text-blue-600">About</a>
        <a href="#" class="text-gray-700 dark:text-gray-300 hover:text-blue-600">Services</a>
      </div>
      
      <!-- Mobile Menu Button (shown on mobile) -->
      <button class="md:hidden p-2" onclick="toggleMobileMenu()">
        <svg class="w-6 h-6"><!-- Hamburger icon --></svg>
      </button>
    </div>
    
    <!-- Mobile Menu (hidden by default) -->
    <div id="mobile-menu" class="hidden md:hidden pb-4 space-y-2">
      <a href="#" class="block px-4 py-2 rounded hover:bg-gray-100 dark:hover:bg-gray-700">Home</a>
      <a href="#" class="block px-4 py-2 rounded hover:bg-gray-100 dark:hover:bg-gray-700">About</a>
      <a href="#" class="block px-4 py-2 rounded hover:bg-gray-100 dark:hover:bg-gray-700">Services</a>
    </div>
  </div>
</nav>

<script>
function toggleMobileMenu() {
  const menu = document.getElementById('mobile-menu');
  menu.classList.toggle('hidden');
}
</script>
```

### Hero Section

```html
<section class="bg-gradient-to-r from-blue-600 to-blue-800 py-12 sm:py-16 lg:py-24 px-4 sm:px-6 lg:px-8">
  <div class="max-w-6xl mx-auto">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 items-center">
      <!-- Text (left on desktop, full width on mobile) -->
      <div>
        <h1 class="text-3xl sm:text-4xl lg:text-5xl font-bold text-white mb-4">
          Your headline
        </h1>
        <p class="text-lg text-blue-100 mb-6">
          Subheading with supporting text for mobile and desktop.
        </p>
        <button class="px-6 py-3 bg-white text-blue-600 font-semibold rounded-lg hover:bg-gray-100 transition-colors">
          Get started
        </button>
      </div>
      
      <!-- Image (hidden on mobile, shown on desktop) -->
      <div class="hidden lg:block">
        <img src="hero-image.jpg" alt="Hero" class="w-full h-auto rounded-lg shadow-lg" />
      </div>
    </div>
  </div>
</section>
```

### Card Grid with Sidebar

```html
<div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
  <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
    <!-- Main Content (3/4 width on desktop, full width on mobile) -->
    <div class="lg:col-span-3">
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-6">
        <article class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6">
          <h3 class="text-lg font-semibold mb-2">Article 1</h3>
          <p class="text-gray-600 dark:text-gray-400">Content</p>
        </article>
        <article class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6">
          <h3 class="text-lg font-semibold mb-2">Article 2</h3>
          <p class="text-gray-600 dark:text-gray-400">Content</p>
        </article>
      </div>
    </div>
    
    <!-- Sidebar (1/4 width on desktop, full width on mobile) -->
    <div class="lg:col-span-1">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6 sticky top-4">
        <h4 class="text-lg font-semibold mb-4">Sidebar</h4>
        <ul class="space-y-2">
          <li><a href="#" class="text-blue-600 hover:text-blue-700">Link 1</a></li>
          <li><a href="#" class="text-blue-600 hover:text-blue-700">Link 2</a></li>
          <li><a href="#" class="text-blue-600 hover:text-blue-700">Link 3</a></li>
        </ul>
      </div>
    </div>
  </div>
</div>
```

---

## Responsive Typography

### Heading Scale

```html
<!-- Responsive heading sizes -->
<h1 class="text-2xl sm:text-3xl md:text-4xl lg:text-5xl font-bold">
  Main heading scales: 24px (mobile) → 48px (large desktop)
</h1>

<h2 class="text-xl sm:text-2xl md:text-3xl lg:text-4xl font-semibold">
  Subheading scales: 20px → 36px
</h2>

<p class="text-base sm:text-lg md:text-lg lg:text-xl leading-relaxed">
  Body text scales: 16px → 20px with generous line height
</p>

<p class="text-sm sm:text-base md:text-base lg:text-lg text-gray-600 dark:text-gray-400">
  Small text (captions): 14px → 18px
</p>
```

### Line Length Control

```html
<!-- Optimal line length for readability: 50-75 characters -->
<article class="max-w-prose prose dark:prose-dark">
  <p class="text-lg leading-relaxed text-gray-800 dark:text-gray-200">
    Longer text should have wider containers and better line height.
    This paragraph scales nicely with responsive padding.
  </p>
</article>
```

---

## Responsive Spacing

### Padding & Margin Scale

```html
<!-- Mobile-first padding that scales -->
<section class="px-4 sm:px-6 md:px-8 lg:px-12 py-8 sm:py-12 md:py-16 lg:py-24">
  <!-- 16px → 24px → 32px → 48px horizontal padding -->
  <!-- 32px → 48px → 64px → 96px vertical padding -->
</section>

<!-- Gap that scales in grid/flex -->
<div class="grid grid-cols-1 sm:grid-cols-2 gap-4 sm:gap-6 lg:gap-8">
  <!-- 16px → 24px → 32px gap between items -->
</div>

<!-- Margin utilities -->
<div class="mb-4 sm:mb-6 lg:mb-8">
  <!-- 16px → 24px → 32px bottom margin -->
</div>
```

---

## Responsive Images

### Picture Element with Breakpoints

```html
<!-- Serve different images at different breakpoints -->
<picture>
  <!-- Mobile (0-640px): small image -->
  <source srcset="image-small.jpg" media="(max-width: 640px)" />
  
  <!-- Tablet (641-1024px): medium image -->
  <source srcset="image-medium.jpg" media="(max-width: 1024px)" />
  
  <!-- Desktop (1025px+): large image -->
  <img src="image-large.jpg" alt="Responsive image" class="w-full h-auto" />
</picture>

<!-- Or with srcset: -->
<img 
  srcset="image-small.jpg 640w, image-medium.jpg 1024w, image-large.jpg 1280w"
  sizes="(max-width: 640px) 100vw, (max-width: 1024px) 80vw, 1280px"
  src="image-large.jpg"
  alt="Responsive image"
  class="w-full h-auto"
/>
```

### Aspect Ratio Container

```html
<!-- Maintain aspect ratio (16:9) across breakpoints -->
<div class="aspect-video w-full overflow-hidden rounded-lg">
  <img src="image.jpg" alt="Video thumbnail" class="w-full h-full object-cover" />
</div>

<!-- Custom aspect ratio (3:2) -->
<div class="relative w-full" style="padding-bottom: 66.66%;">
  <img src="image.jpg" alt="3:2 image" class="absolute inset-0 w-full h-full object-cover" />
</div>
```

---

## Container Queries (Future-Proof)

```html
<!-- Responsive to container width (not viewport) -->
<div class="@container p-4">
  <article>
    <!-- Styles change based on container width -->
    <h2 class="text-lg @md:text-2xl @lg:text-3xl">
      Responsive to container, not viewport
    </h2>
  </article>
</div>
```

---

## Testing Responsive Design

### Viewport Sizes to Test

```javascript
const viewports = [
  { name: 'iPhone SE', width: 375, height: 667 },
  { name: 'iPhone 13', width: 390, height: 844 },
  { name: 'iPhone 14 Pro Max', width: 430, height: 932 },
  { name: 'iPad (7th gen)', width: 768, height: 1024 },
  { name: 'iPad Pro 11"', width: 834, height: 1194 },
  { name: 'iPad Pro 12.9"', width: 1024, height: 1366 },
  { name: 'Desktop 1366x768', width: 1366, height: 768 },
  { name: 'Desktop 1920x1080', width: 1920, height: 1080 },
  { name: 'Desktop 2560x1440', width: 2560, height: 1440 },
];
```

### Browser DevTools

**Chrome/Edge**:
1. F12 → Toggle device toolbar (Ctrl+Shift+M)
2. Click device dropdown for preset sizes
3. Test orientation toggle
4. Check media queries in DevTools

**Firefox**:
1. F12 → Responsive Design Mode (Ctrl+Shift+M)
2. Select device or custom size
3. Test pixel ratio simulation

### Manual Testing Checklist

- [ ] Mobile (320px) - text readable, no horizontal scroll
- [ ] Mobile landscape (568px) - layout adapts
- [ ] Tablet portrait (768px) - columns adjust
- [ ] Tablet landscape (1024px) - navigation visible
- [ ] Desktop (1280px) - full layout
- [ ] Ultra-wide (1920px+) - proper max-width container

---

## Performance Tips

### Avoid These Patterns

```css
/* ❌ BAD: Creates breakpoint pollution */
.component {
  width: 100%;
}

@media (max-width: 768px) {
  .component {
    width: 50%;
  }
}

/* ✅ GOOD: Mobile-first */
.component {
  width: 50%;
}

@media (max-width: 768px) {
  .component {
    width: 100%;
  }
}
```

### Use Container Queries for Components

```css
/* ❌ OLD: Tied to viewport */
@media (max-width: 768px) {
  .card-grid {
    grid-template-columns: 1fr;
  }
}

/* ✅ NEW: Tied to container */
@container (max-width: 400px) {
  .card-grid {
    grid-template-columns: 1fr;
  }
}
```

---

## Quick Reference Card

### Class Prefixes

```
No prefix     = Mobile (0px+)
sm:           = 640px+
md:           = 768px+
lg:           = 1024px+
xl:           = 1280px+
2xl:          = 1536px+
```

### Common Responsive Utilities

```html
<!-- Width -->
<div class="w-full md:w-1/2 lg:w-1/3">Content</div>

<!-- Padding -->
<div class="px-4 sm:px-6 lg:px-8 py-6 lg:py-12">Content</div>

<!-- Text Size -->
<h1 class="text-2xl sm:text-3xl lg:text-4xl">Heading</h1>

<!-- Grid Columns -->
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">Items</div>

<!-- Flex Direction -->
<div class="flex flex-col md:flex-row gap-4">Items</div>

<!-- Display -->
<div class="hidden md:block">Shown on desktop</div>
<div class="md:hidden">Hidden on desktop</div>

<!-- Sticky Positioning -->
<nav class="sticky top-0 md:static">Nav</nav>
```

---

## Prismatic Static Demo Implementation

Your existing `due-diligence/index.html` uses a custom grid:

```html
<!-- Current custom grid -->
<div class="grid cols-4" id="stat-row"></div>
<div class="grid cols-2" style="margin-top:16px">
  <div class="panel span-2">...</div>
</div>
```

### Migration to Tailwind Grid

```html
<!-- New responsive grid (Tailwind) -->
<div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
  <div class="bg-white dark:bg-gray-800 rounded-lg p-4">Stat 1</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-4">Stat 2</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-4">Stat 3</div>
  <div class="bg-white dark:bg-gray-800 rounded-lg p-4">Stat 4</div>
</div>

<!-- Responsive 2-column grid with full-width span -->
<div class="grid grid-cols-1 lg:grid-cols-2 gap-4 mt-4">
  <div class="lg:col-span-2 bg-white dark:bg-gray-800 rounded-lg p-6">
    Full width on mobile, full-width on lg
  </div>
</div>
```

---

## Resources

- [Tailwind CSS Breakpoints](https://tailwindcss.com/docs/responsive-design)
- [CSS Grid MDN](https://developer.mozilla.org/en-US/docs/Web/CSS/CSS_Grid_Layout)
- [Container Queries](https://web.dev/cq-stable/)
- [Responsive Images](https://web.dev/responsive-web-design-basics/)

