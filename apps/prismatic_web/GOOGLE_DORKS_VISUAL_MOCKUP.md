# Google Dorks UI - Visual Mockup

## Desktop View - Table Layout

```
┌────────────────────────────────────────────────────────────────────────────────┐
│ PRISMATIC - Intelligence - Google Dorks Library                                │
├────────────────────────────────────────────────────────────────────────────────┤
│                                                                                 │
│  ┌─ Google Dorks ────────────────────────────────────────────────────────────┐ │
│  │  Advanced Google search queries for OSINT investigations                   │ │
│  └─────────────────────────────────────────────────────────────────────────────┘ │
│                                                                                 │
│  ┌─ Search & Filters ────────────────────────────────────────────────────────┐ │
│  │                                                                             │ │
│  │  🔍 [Search dorks by name, description, or query...        ] [Grid][List] │ │
│  │                                                                             │ │
│  │  [Categories ▼] [Difficulty ▼] [Tags ▼]  [Popularity: 0━━━━━━━━━100]    │ │
│  │                                                                             │ │
│  │  Active Filters: [Security ×] [Beginner ×] [Clear All]                    │ │
│  │                                                                             │ │
│  │  Showing 20 of 847 dorks                                                   │ │
│  └─────────────────────────────────────────────────────────────────────────────┘ │
│                                                                                 │
│  ┌─ Data Table ───────────────────────────────────────────────────────────────┐ │
│  │ ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓ │ │
│  │ ┃ [✓] │ Name ▲     │ Category    │ Difficulty  │ Popularity │ Tags      ┃ │ │
│  │ ┣━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┫ │ │
│  │ ┃ [ ] │ Admin Login│ Security    │ ●●●○ Advanced│ ⭐⭐⭐⭐ 85│ [SQL]    ┃ │ │
│  │ ┃     │ Finder     │             │              │            │ [Auth]    ┃ │ │
│  │ ┃     │ Find admin login pages across domains                           ┃ │ │
│  │ ┃     │ 📋 site:{domain} inurl:admin | inurl:login                      ┃ │ │
│  │ ┃     │                                                          [Use →] ┃ │ │
│  │ ┣━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┫ │ │
│  │ ┃ [✓] │ PDF Docs   │ Documents   │ ●○○○ Beginner│ ⭐⭐⭐○ 65│ [PDF]    ┃ │ │
│  │ ┃     │ Search     │             │              │            │ [Files]   ┃ │ │
│  │ ┃     │ Locate PDF files containing specific keywords                   ┃ │ │
│  │ ┃     │ 📋 filetype:pdf "{keyword}"                                     ┃ │ │
│  │ ┃     │                                                          [Use →] ┃ │ │
│  │ ┣━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┫ │ │
│  │ ┃ [ ] │ Email      │ OSINT       │ ●●○○ Intermd │ ⭐⭐⭐⭐ 78│ [Email]  ┃ │ │
│  │ ┃     │ Harvester  │             │              │            │ [Recon]   ┃ │ │
│  │ ┃     │ Discover email addresses associated with domain                 ┃ │ │
│  │ ┃     │ 📋 "@{domain}" -site:{domain}                                   ┃ │ │
│  │ ┃     │                                                          [Use →] ┃ │ │
│  │ ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛ │ │
│  └─────────────────────────────────────────────────────────────────────────────┘ │
│                                                                                 │
│  ┌─ Pagination ───────────────────────────────────────────────────────────────┐ │
│  │  Show [20 ▼] of 847 items    [← Previous] Page 1 of 43 [Next →]           │ │
│  └─────────────────────────────────────────────────────────────────────────────┘ │
│                                                                                 │
│  ┌─ Batch Actions (appears when items selected) ────────────────────────────┐  │
│  │ 📊 2 selected │ [Export JSON] [Export CSV] [Add to Collection] [Clear]    │  │
│  └─────────────────────────────────────────────────────────────────────────────┘ │
└────────────────────────────────────────────────────────────────────────────────┘
```

## Mobile View - Card Layout

```
┌──────────────────────────────┐
│ ☰  PRISMATIC  🔍  👤         │
├──────────────────────────────┤
│                              │
│ ← Google Dorks               │
│                              │
│ ┌──────────────────────────┐ │
│ │ 🔍 Search dorks...       │ │
│ └──────────────────────────┘ │
│                              │
│ [Categories ▼] [Filters ▼]  │
│                              │
│ Showing 20 of 847 dorks      │
│                              │
│ ┌──────────────────────────┐ │
│ │ [✓] Admin Login Finder   │ │
│ │                          │ │
│ │ Find admin login pages   │ │
│ │ across domains           │ │
│ │                          │ │
│ │ 📋 site:{domain}         │ │
│ │    inurl:admin | login   │ │
│ │                          │ │
│ │ Security • ●●●○ Advanced │ │
│ │ ⭐⭐⭐⭐ 85               │ │
│ │                          │ │
│ │ [SQL] [Auth]             │ │
│ │                          │ │
│ │         [View Details →] │ │
│ └──────────────────────────┘ │
│                              │
│ ┌──────────────────────────┐ │
│ │ [✓] PDF Docs Search      │ │
│ │                          │ │
│ │ Locate PDF files with    │ │
│ │ specific keywords        │ │
│ │                          │ │
│ │ 📋 filetype:pdf          │ │
│ │    "{keyword}"           │ │
│ │                          │ │
│ │ Documents • ●○○○ Beginner│ │
│ │ ⭐⭐⭐○ 65               │ │
│ │                          │ │
│ │ [PDF] [Files]            │ │
│ │                          │ │
│ │         [View Details →] │ │
│ └──────────────────────────┘ │
│                              │
│ [Load More...]               │
│                              │
│ ┌──────────────────────────┐ │
│ │ 📊 2 selected            │ │
│ │ [Export ▼] [Clear]       │ │
│ └──────────────────────────┘ │
└──────────────────────────────┘
```

## Component Breakdown

### 1. Search Bar Component
```
┌──────────────────────────────────────────────────────────────────┐
│ 🔍 [Search dorks by name, description, or query...        ] [×]  │
└──────────────────────────────────────────────────────────────────┘
```

**Features**:
- Real-time search with 200ms debounce
- Clear button appears when text entered
- Placeholder text provides context
- Search icon for visual clarity

### 2. Filter Panel
```
┌──────────────────────────────────────────────────────────────────┐
│ [All Categories ▼]  [All Difficulties ▼]  [All Tags ▼]          │
│                                                                   │
│ Popularity: [0 ━━━●━━━━━━━━ 100]                                │
│                                                                   │
│ Active: [Security ×] [Advanced ×] [SQL ×] [Clear All]           │
└──────────────────────────────────────────────────────────────────┘
```

**Features**:
- Multi-select dropdowns with checkboxes
- Range slider for popularity scoring
- Active filter chips with remove buttons
- Clear all filters button

### 3. Difficulty Badge System
```
●○○○ Beginner     - Green  - Low complexity, basic searches
●●○○ Intermediate - Yellow - Moderate complexity, some parameters
●●●○ Advanced     - Orange - High complexity, multiple operators
●●●● Expert       - Red    - Very high complexity, advanced techniques
```

### 4. Popularity Badge System
```
⭐○○○○ (0-20)    - Gray   - Rarely used
⭐⭐○○○ (21-40)  - Gray   - Occasionally used
⭐⭐⭐○○ (41-60)  - Blue   - Frequently used
⭐⭐⭐⭐○ (61-80)  - Blue   - Very popular
⭐⭐⭐⭐⭐ (81-100) - Purple - Extremely popular
```

### 5. Table Header with Sorting
```
┌──────────────────────────────────────────────────────────────────┐
│ [✓] │ Name ▲  │ Category │ Difficulty ⇅ │ Popularity ▼ │ Tags   │
└──────────────────────────────────────────────────────────────────┘
```

**Features**:
- Select all checkbox
- Sortable columns with visual indicators
- ▲ (ascending), ▼ (descending), ⇅ (unsorted)
- Hover effects on sortable headers

### 6. Batch Actions Toolbar
```
┌──────────────────────────────────────────────────────────────────┐
│ 📊 2 selected │ [Export JSON] [Export CSV] [Collection] [Clear]  │
└──────────────────────────────────────────────────────────────────┘
```

**Features**:
- Fixed position at bottom of screen when items selected
- Selection counter with icon
- Multiple export format options
- Clear selection button

### 7. Pagination Controls
```
┌──────────────────────────────────────────────────────────────────┐
│ Show [20 ▼] of 847 items      [← Previous] 1/43 [Next →]        │
│      ^select page size         ^navigation  ^page ^navigation    │
└──────────────────────────────────────────────────────────────────┘
```

**Options**:
- Page sizes: 20, 50, 100, 200, 500, 1000
- Previous/Next buttons (disabled at boundaries)
- Current page / total pages display

## Color Palette (Flowbite Standard)

### Light Mode
```css
Background:   bg-white       (#FFFFFF)
Text:         text-gray-900  (#111827)
Border:       border-gray-200 (#E5E7EB)
Hover:        hover:bg-gray-50 (#F9FAFB)

Success:      bg-green-100 text-green-800
Warning:      bg-yellow-100 text-yellow-800
Danger:       bg-red-100 text-red-800
Info:         bg-blue-100 text-blue-800
```

### Dark Mode
```css
Background:   dark:bg-gray-800 (#1F2937)
Text:         dark:text-white (#FFFFFF)
Border:       dark:border-gray-700 (#374151)
Hover:        dark:hover:bg-gray-700 (#374151)

Success:      dark:bg-green-900 dark:text-green-300
Warning:      dark:bg-yellow-900 dark:text-yellow-300
Danger:       dark:bg-red-900 dark:text-red-300
Info:         dark:bg-blue-900 dark:text-blue-300
```

## Interaction States

### Button States
```
Default:  bg-blue-600 text-white
Hover:    bg-blue-700 (darker)
Active:   bg-blue-800 (even darker)
Disabled: bg-gray-300 text-gray-500 cursor-not-allowed
```

### Input States
```
Default:  border-gray-300 bg-white
Focus:    ring-2 ring-blue-500 border-transparent
Error:    border-red-500 ring-red-500
Disabled: bg-gray-100 cursor-not-allowed
```

### Table Row States
```
Default:  bg-white
Hover:    bg-gray-50
Selected: bg-indigo-50 (light) / bg-indigo-900 (dark)
```

## Accessibility Features

### Keyboard Navigation
```
Tab         - Move between interactive elements
Enter/Space - Activate buttons and checkboxes
Ctrl/Cmd+A  - Select all items
Escape      - Clear selection / Close dialogs
Arrow Keys  - Navigate table rows (when focused)
```

### ARIA Attributes
```html
<table role="table" aria-label="Google Dorks Library">
<button aria-haspopup="listbox" aria-expanded="false">
<span role="status" aria-live="polite">2 items selected</span>
<th scope="col" aria-sort="ascending">Name</th>
```

### Screen Reader Announcements
```
"Google Dorks Library, table with 847 rows"
"Name column, sorted ascending"
"2 items selected"
"Exporting 2 dorks as JSON"
"Filter applied: Security category"
```

## Responsive Breakpoints

```css
/* Mobile First */
sm:  640px   /* Small tablets */
md:  768px   /* Tablets */
lg:  1024px  /* Laptops */
xl:  1280px  /* Desktops */
2xl: 1536px  /* Large desktops */
```

### Layout Changes
- **< 768px**: Card view, stacked filters
- **768px - 1024px**: Compact table, 2-column filters
- **> 1024px**: Full table, horizontal filters

## Animation & Transitions

### Hover Transitions
```css
transition-all duration-200  /* Button hover */
transition-colors duration-200  /* Color changes */
```

### Loading States
```html
<div class="animate-pulse">
  <div class="h-4 bg-gray-200 rounded w-3/4"></div>
</div>
```

### Toast Notifications
```
┌─────────────────────────────────┐
│ ✓ Exported 2 dorks successfully │
└─────────────────────────────────┘
  Appears: slide-in from right
  Duration: 3 seconds
  Dismisses: slide-out to right
```

## Component Hierarchy

```
GoogleDorksLive
├── SearchBar
│   ├── SearchInput (with debounce)
│   └── ClearButton (conditional)
│
├── FilterPanel
│   ├── CategoryMultiSelect
│   ├── DifficultyMultiSelect
│   ├── TagMultiSelect
│   ├── PopularityRangeSlider
│   └── ActiveFiltersDisplay
│
├── ViewToggle
│   ├── GridViewButton
│   └── ListViewButton
│
├── DataTable (conditional: view_mode == "list")
│   ├── TableHeader
│   │   ├── SelectAllCheckbox
│   │   └── SortableColumns
│   └── TableBody
│       └── TableRow (per dork)
│           ├── SelectCheckbox
│           ├── DorkInfo
│           ├── DifficultyBadge
│           ├── PopularityBadge
│           ├── TagsBadges
│           └── ActionButton
│
├── GridView (conditional: view_mode == "grid")
│   └── DorkCard (per dork)
│       ├── Header (name, difficulty)
│       ├── Description
│       ├── QueryPreview
│       ├── Metadata (category, popularity)
│       └── Tags
│
├── PaginationControls
│   ├── PageSizeSelector
│   ├── PreviousButton
│   ├── PageIndicator
│   └── NextButton
│
└── BatchActionsToolbar (conditional: selected_count > 0)
    ├── SelectionCounter
    ├── ExportJSONButton
    ├── ExportCSVButton
    ├── AddToCollectionButton
    └── ClearSelectionButton
```

## File Structure

```
apps/prismatic_web/
├── lib/prismatic_web/
│   ├── live/
│   │   ├── google_dorks_live.ex        # LiveView module
│   │   └── google_dorks_live.html.heex # Template
│   │
│   └── components/
│       ├── google_dorks/               # Specialized components
│       │   ├── search_bar.ex
│       │   ├── filter_panel.ex
│       │   ├── difficulty_badge.ex
│       │   ├── popularity_badge.ex
│       │   └── batch_actions.ex
│       │
│       └── navigation.ex               # Updated with new link
│
└── assets/
    ├── js/
    │   └── hooks/
    │       └── google_dorks.js         # Download hook
    │
    └── css/
        └── app.css                     # Tailwind config
```

---

**Visual Design Version**: 1.0
**Last Updated**: 2025-10-03
**Designer**: UI/UX Flowbite Specialist

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
