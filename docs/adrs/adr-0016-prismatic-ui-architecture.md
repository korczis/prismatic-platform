# ADR-0016: Prismatic UI Architecture & Navigation System

**Date:** 2024-12-19  
**Status:** Accepted  
**Authors:** Tomáš Korčák  
**Reviewers:** Prismatic Core Team  
**Supersedes:** N/A  
**Superseded by:** N/A

## Metadata

**Tags:** [ui, navigation, architecture, user-experience, app-shell]  
**Related Versions:** [0.2.1, 0.3.0]  
**Changelog Impact:** high  
**User Groups Affected:** [developers, users, system-administrators]  
**Integration Points:** [phoenix-liveview, flowbite, tailwind, routing]

## Summary

This ADR defines the **Prismatic UI Architecture & Navigation System** for the Sig multi-agent framework. We establish a comprehensive, professional navigation system that replaces generic Phoenix defaults with Prismatic-branded, functional UI components that provide access to all implemented features through an intuitive app shell architecture.

## Context

### Current State Problems

The current Phoenix application uses generic default styling and navigation:

- **Generic Phoenix branding** instead of Prismatic identity
- **Non-functional carousel items** and UI elements
- **Missing navigation** to implemented features (Chat, Blackboard, etc.)
- **Inconsistent UI patterns** across different pages
- **No unified app shell** architecture

### Business Requirements

- **Professional Prismatic branding** throughout the application
- **Functional navigation** to all implemented features
- **Clickable UI elements** leading to detailed views
- **Consistent app shell** architecture
- **Responsive design** for all screen sizes
- **Admin/developer tools** access

### Technical Requirements

- **LiveView-first** navigation and routing
- **Flowbite + Tailwind** component system
- **Real-time status indicators** for system health
- **Extensible architecture** for future features
- **Performance optimized** with minimal JS overhead

## Decision

### Architecture Overview

Implement a **three-layer UI architecture**:

1. **Global Navigation Layer** - Top navigation bar with Prismatic branding
2. **App Shell Layer** - Consistent layout wrapper for all views
3. **Feature-Specific UI** - Individual LiveView components for each feature

### Navigation System Design

#### Top Navigation Structure

```
[🌌 Prismatic Sig] [Features ▼] [Tools ▼] [Status] [User Menu ▼]
```

**Components:**
- **Brand Logo/Link** - Always links to dashboard overview
- **Features Menu** - Dropdown with all major features (Chat, Blackboard, Garden, etc.)
- **Tools Menu** - Developer/admin tools (Documentation, ADRs, CI/CD status)
- **System Status** - Real-time indicators for blackboard, agents, services
- **User Menu** - Profile, settings, logout (future)

#### Features Navigation Menu

- **🧠 Multi-Agent Chat** → `/chat` - IRC-style agent communication
- **📋 Blackboard System** → `/blackboard` - Multi-agent coordination hub
- **🌱 Garden Projects** → `/garden` - Legacy project analysis and adoption
- **💡 Ideas System** → `/ideas` - Innovation management and tracking
- **📊 System Dashboard** → `/dashboard` - Overall system status and metrics
- **⚙️ Agent Management** → `/agents` - Agent configuration and monitoring

#### Tools Navigation Menu

- **📚 Documentation** → `/docs` - Comprehensive documentation browser
- **🏗️ Architecture (ADRs)** → `/adrs` - Architecture Decision Records browser
- **🔧 Developer Tools** → `/dev` - Development utilities and debugging
- **📈 CI/CD Pipeline** → `/pipeline` - GitLab integration and build status
- **🔍 Health Checks** → `/health` - System health and diagnostics

### App Shell Architecture

#### Layout Hierarchy

```
RootLayout
├── Navigation (persistent)
├── FlashMessages (global)
├── BreadcrumbBar (contextual)
└── ContentArea (LiveView specific)
    ├── Sidebar (feature-specific, optional)
    └── MainContent (feature-specific)
```

#### Responsive Breakpoints

- **Mobile** (< 768px) - Collapsible hamburger navigation
- **Tablet** (768px - 1024px) - Condensed navigation with icons
- **Desktop** (> 1024px) - Full navigation with text labels
- **Large Desktop** (> 1440px) - Extended sidebar areas

### Implementation Strategy

#### Phase 1: Core Navigation (Immediate)

- Replace generic Phoenix navigation with Prismatic branding
- Implement top navigation bar with dropdown menus
- Create responsive navigation patterns
- Add system status indicators

#### Phase 2: Feature Integration (Short-term)

- Create landing pages for each major feature
- Implement breadcrumb navigation system
- Add real-time status updates throughout UI
- Create consistent loading and error states

#### Phase 3: Advanced Features (Medium-term)

- Add user preference management
- Implement advanced search across all features
- Create customizable dashboard layouts
- Add theme switching (dark/light modes)

## Implementation Details

### Navigation Component Structure

```elixir
defmodule SigWeb.Components.Navigation do
  # Global navigation bar
  def render_top_nav(assigns)
  
  # Feature dropdown menus
  def render_features_menu(assigns)
  def render_tools_menu(assigns)
  
  # System status indicators
  def render_status_indicators(assigns)
  
  # Responsive mobile navigation
  def render_mobile_nav(assigns)
end
```

### LiveView Integration Pattern

Each major feature follows consistent patterns:

```elixir
defmodule SigWeb.FeatureLive do
  # Standard LiveView with app shell
  def mount(params, session, socket) do
    socket
    |> assign_navigation_context()
    |> assign_feature_specific_data()
  end
  
  defp assign_navigation_context(socket) do
    assign(socket, 
      page_title: "Feature Name",
      breadcrumbs: [...],
      sidebar_enabled: true
    )
  end
end
```

### Routing Strategy

Implement **feature-based routing** with clear hierarchy:

```elixir
# Main features
live "/", DashboardLive, :index
live "/chat", ChatLive, :index
live "/blackboard", BlackboardLive, :index
live "/garden", GardenLive, :index

# Feature sub-pages
live "/garden/:project", GardenLive, :show
live "/blackboard/:board_id", BlackboardLive, :show
live "/agents/:agent_id", AgentsLive, :show

# Tools and admin
live "/docs", DocsLive, :index
live "/adrs", ADRsLive, :index
live "/dev", DevToolsLive, :index
```

## UI Component Standards

### Design System Principles

- **Prismatic Purple/Indigo** primary color palette
- **Dark-first design** with light theme option
- **Consistent spacing** using Tailwind's spacing scale
- **Flowbite components** as foundation with Prismatic customizations
- **Accessible design** following WCAG guidelines

### Component Hierarchy

1. **Atoms** - Basic UI elements (buttons, inputs, icons)
2. **Molecules** - Component combinations (search bars, status cards)
3. **Organisms** - Complex components (navigation, feature panels)
4. **Templates** - Layout structures (app shell, feature layouts)
5. **Pages** - Complete views (LiveView renders)

### Interactive Element Requirements

**All UI elements must be:**
- **Clickable/actionable** - No decorative-only elements
- **Accessible** - Proper ARIA labels and keyboard navigation
- **Responsive** - Work on all screen sizes
- **Loading states** - Clear feedback during operations
- **Error handling** - Graceful failure states

## Real-time Features Integration

### Status Indicators

- **Blackboard Health** - Connection status and message throughput
- **Agent Status** - Online agents count and health
- **System Load** - Memory, CPU, and performance metrics
- **External Services** - Meilisearch, KuzuDB, GitLab connectivity

### Live Updates

All status information updates in real-time using:
- **Phoenix PubSub** for system events
- **Telemetry** for performance metrics
- **Health check endpoints** for service status
- **WebSocket connections** for live data streams

## Implementation Phases

### Phase 1: Foundation (Week 1)

- [x] Create ADR-0016 (this document)
- [ ] Design new navigation component structure
- [ ] Implement top navigation bar with Prismatic branding
- [ ] Create feature and tools dropdown menus
- [ ] Add responsive mobile navigation

### Phase 2: Feature Integration (Week 2)

- [ ] Create dashboard landing page with feature overview
- [ ] Implement breadcrumb navigation system
- [ ] Add real-time status indicators
- [ ] Create consistent loading and error states
- [ ] Update all existing LiveViews to use new app shell

### Phase 3: Advanced Features (Week 3)

- [ ] Create dedicated landing pages for each feature
- [ ] Implement search functionality across features
- [ ] Add theme switching capabilities
- [ ] Create admin/developer tools integration
- [ ] Add user preference management

## Success Metrics

### User Experience Metrics

- **Navigation Efficiency** - < 2 clicks to reach any feature
- **Load Performance** - < 100ms for navigation transitions
- **Mobile Usability** - 100% responsive functionality
- **Accessibility Score** - WCAG AA compliance

### Technical Metrics

- **Bundle Size** - < 50KB additional CSS/JS overhead
- **Component Reusability** - > 80% component reuse across features
- **Maintenance Overhead** - < 5% additional development time
- **Real-time Updates** - < 500ms latency for status updates

### Business Metrics

- **Feature Discoverability** - 95% of features accessible via navigation
- **User Engagement** - Increased time spent in application
- **Developer Productivity** - Faster feature development with consistent patterns
- **Professional Appearance** - Eliminate all generic Phoenix branding

## Risks and Mitigations

### High Impact Risks

1. **Navigation Complexity Overhead**
   - _Risk_: Complex navigation slows down development
   - _Mitigation_: Create reusable component libraries and clear patterns

2. **Performance Impact**
   - _Risk_: Rich navigation increases bundle size and load times
   - _Mitigation_: Lazy loading, code splitting, and performance monitoring

3. **Mobile Experience**
   - _Risk_: Complex navigation doesn't work well on mobile
   - _Mitigation_: Mobile-first design approach with progressive enhancement

### Medium Impact Risks

4. **Maintenance Burden**
   - _Risk_: Complex UI requires more maintenance
   - _Mitigation_: Automated testing and component documentation

5. **Browser Compatibility**
   - _Risk_: Advanced UI features break in older browsers
   - _Mitigation_: Progressive enhancement and graceful degradation

## Recent Updates (ADR-0019 Integration)

### Navigation Consistency Improvements (2024-12-19)

**Padding and Spacing Standardization:**
- **Consistent Header Heights** - All navigation headers standardized to 64px (h-16)
- **Systematic Padding** - Responsive padding using px-4/px-6/px-8 pattern
- **Visual Alignment** - Perfect alignment between navigation and sidebar elements
- **Professional Polish** - Eliminated all spacing inconsistencies that caused visual stress

**Technical Implementation:**
```elixir
# Standardized navigation container structure
<nav class="bg-gray-900 border-b border-gray-800 relative z-50">
  <div class="mx-auto max-w-full px-0">
    <div class="flex h-16 items-center justify-between px-4 sm:px-6 lg:px-8">
      <!-- Navigation content -->
    </div>
  </div>
</nav>

# Consistent sidebar header height
<div class="px-4 py-3 border-b border-gray-700 h-16 flex items-center">
  <!-- Sidebar header content -->
</div>
```

**Benefits:**
- **Visual Coherence** - Consistent spacing throughout the interface
- **Professional Appearance** - Enterprise-grade visual standards
- **Better User Experience** - Reduced cognitive load from visual inconsistencies
- **Responsive Design** - Systematic padding scales properly across screen sizes

See [ADR-0019: UI/UX Polish & IRC Chat Interface Improvements](adr-0019-ui-ux-polish-irc-improvements.md) for comprehensive technical specifications.

- [ADR-0001: Core System Instructions](adr-0001-core-system-instructions.md) - Quality standards
- [ADR-0002: Project Instructions & Workflow](adr-0002-project-instructions-and-workflow.md) - Development process
- [ADR-0006: Documentation Synchronization](adr-0006-documentation-synchronization-and-justfile-integration.md) - Documentation consistency
- [ADR-0010: Blackboard System Architecture](adr-0010-blackboard-system-architecture.md) - System integration
- [ADR-0011: Ideas System Architecture](adr-0011-ideas-system-architecture.md) - Feature integration

## Future Considerations

### Planned Enhancements

- **Personalization** - User-customizable navigation and dashboards
- **Search Integration** - Global search across all features and documentation
- **Keyboard Shortcuts** - Power user navigation shortcuts
- **Notification System** - Real-time alerts and updates in navigation
- **Collaboration Features** - Multi-user presence indicators

### Research Areas

- **AI-Powered Navigation** - Context-aware navigation suggestions
- **Voice Interface** - Voice navigation for accessibility
- **Mobile App** - Native mobile application with navigation parity
- **Integration APIs** - Navigation state synchronization across services

## Conclusion

The Prismatic UI Architecture & Navigation System establishes a professional, functional foundation for the Sig multi-agent framework. By replacing generic Phoenix defaults with purpose-built Prismatic components, we create an intuitive, efficient user experience that showcases the system's capabilities while providing easy access to all implemented features.

This architecture supports the project's vision of sophisticated multi-agent systems while maintaining the core principles of usability, performance, and maintainability that guide the Sig project.

---

**Last Updated:** December 19, 2024  
**Next Review:** March 2025  
**Implementation Target:** January 2025  
**Version:** 1.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
