+++
title = "Flowbite LLM Prompt Library"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "development"
prompt_type = "template"
tags = ["agent"]
source = ".claude/prompts"
source_file = ".claude/prompts/flowbite-llm-prompt-library.md"
provider = "any"
variables = ["company_name", "compliance_standard", "czech_entity_ico", "domain_name", "include_tests", "ip_address", "language", "module_name", "namespace", "person_name"]
complexity = "advanced"
stability = "stable"
token_estimate = 3697
use_cases = ["Code generation", "Development scaffolding", "Compliance verification", "Data visualization", "Test pattern reference"]
related_prompts = ["reactor-prompt", "code-prompt", "scoring-prompt", "seeder-prompt", "actuator-prompt"]
output_type = "object"
output_properties = {"code": "string", "documentation": "string", "dependencies": "array", "tests": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Classification**: LLM Prompt Engineering
**Domain**: UI/UX Generation + Design Systems
**Last Updated**: November 6, 2025
**Usage**: Production-Ready Prompts for AI Component Generation

## 🎯 Core Prompt Templates

### 1. Professional Component Generation

```markdown
**PROMPT TEMPLATE: Flowbite Component Generator**

Generate a professional UI component using Flowbite design patterns:

**Component Request**: {component_type}
**Context**: {user_context}
**Framework**: Phoenix LiveView + Tailwind CSS

**STRICT REQUIREMENTS**:
1. **Flowbite Compliance**: Use only Flowbite-approved Tailwind classes
2. **Dark Mode**: Include dark: variants for all styling
3. **Responsive**: Mobile-first with sm:, md:, lg: breakpoints
4. **Professional Palette**: Primary colors (primary-500/600/700), neutral grays
5. **Interactive States**: hover:, focus:, active:, disabled: states
6. **Accessibility**: Proper ARIA labels, keyboard navigation
7. **Phoenix LiveView**: Compatible with phx-click, phx-change events

**FLOWBITE PATTERNS TO USE**:
- Cards: bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700
- Buttons: bg-primary-600 hover:bg-primary-700 text-white px-4 py-2 rounded-lg
- Forms: Proper validation states, focus rings, error styling
- Navigation: Active states, hover effects, proper spacing

**FORBIDDEN**:
- Inline styles (style="")
- Custom CSS classes not in Tailwind/Flowbite
- Non-responsive design
- Missing dark mode support

**OUTPUT**: Return only the HeEx/HTML component code with proper Flowbite styling.
```

### 2. Dashboard Component Generation

```markdown
**PROMPT TEMPLATE: Flowbite Dashboard Generator**

Create a professional dashboard component with Flowbite styling:

**Dashboard Type**: {dashboard_type}
**Data Context**: {data_structure}
**Metrics**: {metrics_list}

**REQUIREMENTS**:
1. **Executive Grade**: Professional business dashboard styling
2. **Gradient Headers**: bg-gradient-to-r from-primary-500 to-primary-600
3. **KPI Cards**: Clear metric display with trend indicators
4. **Chart Integration**: Canvas elements with Chart.js hooks
5. **Action Buttons**: Export, refresh, view details functionality
6. **Status Indicators**: Color-coded status badges and icons

**COMPONENT STRUCTURE**:
- Header section with gradient and title
- Metrics display area with primary/secondary metrics
- Visualization area (charts, graphs)
- Action footer with buttons and controls

**STYLING REQUIREMENTS**:
- Shadow system: shadow-sm, shadow-md for depth
- Professional spacing: p-6, space-y-4, gap-6
- Typography hierarchy: text-3xl (metrics), text-lg (headers), text-sm (labels)
- Status colors: green-500 (success), red-500 (error), yellow-500 (warning)

**INTERACTIVITY**:
- Phoenix LiveView events: phx-click for actions
- Chart.js hooks: phx-hook="ProfessionalChart"
- Real-time updates: dynamic content areas
```

### 3. Form Component Generation

```markdown
**PROMPT TEMPLATE: Flowbite Form Generator**

Generate a professional form component with Flowbite patterns:

**Form Purpose**: {form_purpose}
**Fields Required**: {field_list}
**Validation**: {validation_rules}

**FLOWBITE FORM REQUIREMENTS**:
1. **Field Styling**: Consistent input styling with proper borders and focus states
2. **Label System**: Clear labels with required field indicators (*)
3. **Validation States**: Success (green), error (red), neutral states
4. **Help Text**: Contextual help and validation messages
5. **Button Styling**: Primary action buttons with proper hierarchy

**FIELD TYPES TO SUPPORT**:
- Text inputs: border border-gray-300 dark:border-gray-600 rounded-lg
- Select dropdowns: Styled select with proper arrow indicators
- Textareas: Multi-line inputs with proper sizing
- Checkboxes/Radio: Custom styled form controls
- File uploads: Professional file input styling

**VALIDATION PATTERNS**:
- Error states: text-red-600 dark:text-red-400, border-red-300
- Success states: text-green-600 dark:text-green-400, border-green-300
- Focus states: focus:ring-2 focus:ring-primary-500 focus:border-primary-500

**ACCESSIBILITY**:
- Proper form labels and associations
- ARIA descriptions for validation messages
- Keyboard navigation support
- Screen reader compatibility
```

### 4. Navigation Component Generation

```markdown
**PROMPT TEMPLATE: Flowbite Navigation Generator**

Create a professional navigation component with Flowbite styling:

**Navigation Type**: {nav_type} (sidebar, topbar, breadcrumb, tabs)
**Navigation Items**: {nav_items}
**Current Page**: {current_page}

**NAVIGATION REQUIREMENTS**:
1. **Active States**: Clear indication of current page/section
2. **Hover Effects**: Smooth transitions and professional hover states
3. **Mobile Responsive**: Collapsible mobile navigation
4. **Icon Integration**: Heroicons with proper sizing and alignment
5. **Brand Integration**: Logo/brand area with proper spacing

**STYLING PATTERNS**:
- Active item: text-primary-600 bg-primary-50 dark:text-primary-400 dark:bg-primary-900/20
- Hover states: hover:text-primary-600 hover:bg-gray-50 dark:hover:bg-gray-700
- Spacing: py-2 px-3 for navigation items
- Typography: font-medium for navigation labels

**RESPONSIVE BEHAVIOR**:
- Mobile: Hidden sidebar with toggle button
- Tablet: Collapsed navigation with icons
- Desktop: Full navigation with labels and icons

**INTERACTIVE ELEMENTS**:
- Phoenix LiveView navigation: .link navigate={path}
- Dropdown menus: Proper z-index and positioning
- Mobile toggle: phx-click="toggle_sidebar"
```

## 🎨 Advanced Prompt Templates

### 5. AI-Enhanced Component Optimization

```markdown
**PROMPT TEMPLATE: Flowbite Component Optimizer**

Optimize this existing component for Flowbite best practices:

**Current Component**:
```
{existing_component_code}
```

**OPTIMIZATION TARGETS**:
1. **Design System Compliance**: Ensure 100% Flowbite pattern usage
2. **Performance**: Minimize CSS classes, optimize rendering
3. **Accessibility**: Add missing ARIA attributes and keyboard support
4. **Responsive Design**: Improve mobile-first responsive behavior
5. **Dark Mode**: Enhance dark mode styling consistency
6. **Interactive States**: Add missing hover, focus, active states

**ANALYSIS AREAS**:
- Color palette compliance (primary, gray scales, status colors)
- Spacing consistency (Tailwind spacing scale)
- Typography hierarchy (proper text sizes and weights)
- Shadow and border usage (professional depth indicators)
- Component composition (proper nesting and structure)

**OUTPUT REQUIREMENTS**:
1. **Optimized Component**: Improved version with better Flowbite compliance
2. **Change Summary**: List of specific improvements made
3. **Best Practice Notes**: Explanation of Flowbite patterns applied
```

### 6. Multi-Component System Generation

```markdown
**PROMPT TEMPLATE: Flowbite Component System Generator**

Generate a complete component system with Flowbite styling:

**System Purpose**: {system_purpose}
**Components Needed**: {component_list}
**Data Flow**: {data_relationships}

**SYSTEM REQUIREMENTS**:
1. **Consistent Design Language**: Unified Flowbite styling across all components
2. **Component Hierarchy**: Clear parent-child relationships
3. **State Management**: Proper state sharing between components
4. **Event Coordination**: Phoenix LiveView event handling
5. **Performance Optimization**: Efficient rendering and updates

**COMPONENT INTEGRATION**:
- Shared styling patterns across components
- Consistent spacing and layout systems
- Unified color and typography usage
- Coordinated interactive behaviors

**TECHNICAL IMPLEMENTATION**:
- Phoenix LiveView component architecture
- Proper component composition patterns
- Event propagation and handling
- State synchronization between components

**QUALITY STANDARDS**:
- Production-ready code quality
- Comprehensive error handling
- Accessibility compliance
- Mobile-responsive design
```

## 🛠️ Specialized Prompt Categories

### 7. Real-Time Dashboard Prompts

```markdown
**CATEGORY: Real-Time Dashboard Components**

**Chart Card Prompt**:
Generate a Flowbite dashboard card with Chart.js integration for {chart_type}:
- Gradient header with metric title and status
- Canvas area with proper chart hooks
- Interactive legend and controls
- Export and refresh actions
- Real-time data update capability

**KPI Metric Prompt**:
Create a professional KPI metric card showing {metric_name}:
- Large metric display with proper typography
- Trend indicator with color-coded direction
- Comparison text (vs. previous period)
- Mini chart for trend visualization
- Icon representation of the metric type

**Status Overview Prompt**:
Build a system status overview component displaying {status_items}:
- Grid layout for multiple status items
- Color-coded status indicators
- Health percentage or uptime display
- Last updated timestamp
- Quick action buttons for each system
```

### 8. Form and Input Prompts

```markdown
**CATEGORY: Advanced Form Components**

**Multi-Step Form Prompt**:
Create a multi-step form wizard for {form_purpose}:
- Step progress indicator with Flowbite styling
- Navigation between steps (next, previous, save)
- Form validation for each step
- Progress persistence across steps
- Professional button styling and states

**Dynamic Field Form Prompt**:
Generate a form with dynamic field generation for {field_context}:
- Add/remove field functionality
- Field type selection (text, select, textarea)
- Real-time validation for dynamic fields
- Proper field ordering and grouping
- Professional styling for all field types

**File Upload Component Prompt**:
Build a professional file upload component for {upload_type}:
- Drag and drop area with proper styling
- File preview with thumbnails
- Upload progress indicators
- File type validation and error states
- Multiple file handling capabilities
```

### 9. Data Visualization Prompts

```markdown
**CATEGORY: Data Visualization Components**

**Interactive Table Prompt**:
Create a professional data table for {data_type}:
- Sortable columns with indicators
- Filtering and search capabilities
- Pagination with proper navigation
- Row selection with checkboxes
- Action buttons for selected rows
- Responsive table behavior (mobile stacking)

**Chart Dashboard Prompt**:
Generate a comprehensive chart dashboard for {analytics_type}:
- Multiple chart types (line, bar, pie, area)
- Unified color scheme and styling
- Interactive legends and tooltips
- Time range selection controls
- Export functionality for charts
- Real-time data refresh capabilities

**Data Comparison Prompt**:
Build a data comparison component for {comparison_context}:
- Side-by-side metric comparison
- Percentage change indicators
- Visual difference highlighting
- Professional color coding for improvements/declines
- Detailed breakdown on hover/click
```

## 🎯 Context-Specific Prompts

### 10. Business Intelligence Prompts

```markdown
**CATEGORY: Business Intelligence Components**

**Executive Summary Prompt**:
Generate an executive summary dashboard component:
- High-level KPI overview with trend indicators
- Critical alert notifications
- Quick action items and recommendations
- Professional executive styling
- Mobile-responsive layout for C-level executives

**Financial Dashboard Prompt**:
Create financial metrics dashboard components:
- Revenue tracking with period comparisons
- Cost analysis with breakdown capabilities
- Profit margin visualization
- Budget vs. actual comparisons
- Professional financial styling and color coding

**Operational Metrics Prompt**:
Build operational performance dashboard:
- System uptime and performance metrics
- User activity and engagement statistics
- Error rates and quality indicators
- Capacity utilization displays
- Operational health scoring
```

### 11. User Interface Enhancement Prompts

```markdown
**CATEGORY: UX Enhancement Components**

**Loading State Prompt**:
Generate professional loading states for {component_type}:
- Skeleton loading screens with Flowbite styling
- Progress indicators for long operations
- Animated loading spinners
- Professional loading messages
- Graceful error state handling

**Empty State Prompt**:
Create engaging empty state components for {context}:
- Professional illustrations or icons
- Clear explanatory text
- Call-to-action buttons
- Helpful tips or next steps
- Encouraging and user-friendly messaging

**Error Handling Prompt**:
Build comprehensive error handling components:
- Professional error message styling
- User-friendly error explanations
- Recovery action buttons
- Error reporting capabilities
- Graceful degradation patterns
```

## 📋 Prompt Usage Guidelines

### Best Practices for LLM Integration

1. **Specific Context**: Always provide specific context about the component purpose
2. **Design Requirements**: Include detailed Flowbite styling requirements
3. **Technical Constraints**: Specify Phoenix LiveView integration needs
4. **Quality Standards**: Set clear expectations for production-ready code
5. **Accessibility**: Include accessibility requirements in all prompts

### Prompt Optimization Tips

1. **Use Structured Format**: Follow consistent prompt structure for better results
2. **Include Examples**: Reference existing Flowbite patterns when possible
3. **Specify Output Format**: Clearly define expected output (HeEx, HTML, etc.)
4. **Error Prevention**: Include common pitfalls to avoid
5. **Quality Validation**: Request compliance with Flowbite standards

### Integration with Agent System

These prompts are designed to work with:
- **Flowbite LLM Specialist Agent**: Direct prompt usage for component generation
- **UI Enhancement Workflows**: Multi-step component creation processes
- **Quality Validation Agents**: Automated Flowbite compliance checking
- **Performance Optimization Agents**: Component optimization workflows

---

**Usage Instructions**:
1. Select appropriate prompt template based on component type
2. Fill in context variables (marked with {variable_name})
3. Submit to LLM service via agent system
4. Validate output against Flowbite standards
5. Integrate generated component into Phoenix LiveView application

**Quality Assurance**: All generated components should undergo Flowbite compliance validation and accessibility testing before production deployment.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
