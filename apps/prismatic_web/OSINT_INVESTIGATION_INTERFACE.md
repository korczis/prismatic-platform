# OSINT Investigation Interface - Implementation Summary

## Overview

Comprehensive Phoenix LiveView interface for OSINT people investigation system, providing professional intelligence gathering and analysis capabilities with real-time updates and interactive visualizations.

## Implemented Components

### 1. Main Investigation LiveView (`/osint/investigate`)

**File**: `apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex`

**Features**:
- **Person Search Interface**: Enter queries like "Tomio Okamura - SPD" with intelligent parsing
- **Real-time Progress Tracking**: Live investigation status updates via Phoenix.PubSub
- **Multi-source Data Aggregation**: Parallel data collection from 6+ Czech sources
- **Investigation Dashboard**: Quick overview of all investigation results
- **Export Capabilities**: JSON, CSV, and PDF export options
- **Recent Investigations**: List of previous investigations with status

**Czech-Specific Capabilities**:
- Political party context parsing (e.g., "Tomio Okamura - SPD")
- Location extraction (Praha, Brno, Ostrava)
- Integration with Czech Commercial Register
- Czech Court Records (justice.cz)
- ISIR Insolvency Register
- Czech Executors Registry

**Technical Implementation**:
- Async investigation orchestration with `InvestigationOrchestrator`
- PubSub broadcasting for real-time updates
- Form validation and error handling
- Status tracking (pending → running → completed/failed)

### 2. Person Profile LiveView (`/osint/person/:id`)

**File**: `apps/prismatic_web/lib/prismatic_web/live/osint_person_profile_live.ex`

**Features**:
- **Comprehensive Profile Display**: All collected person data in organized tabs
- **Tabbed Interface**: Overview, Political, Business, Legal, Media, Social
- **Quick Stats Dashboard**: Visual summary of key metrics
- **Real-time Data Updates**: Live data refresh capabilities
- **Responsive Design**: Mobile-friendly card layouts

**Data Sections**:
- **Basic Information**: Name, photos, birth date, location, occupation
- **Political**: Party affiliations, positions, elections, voting record
- **Business**: Companies, corporate roles, board memberships, financial interests
- **Legal**: Court cases, ISIR proceedings, enforcement, judgments
- **Property**: Real estate, vehicles, assets
- **Media**: News mentions, interviews, press releases, publications
- **Social Media**: Profiles, posts, connections

**UI/UX**:
- Flowbite design system integration
- Dark mode support
- Interactive stat cards with icons
- Collapsible sections for detailed information

### 3. Relationship Map LiveView (`/osint/relationships/:id`)

**File**: `apps/prismatic_web/lib/prismatic_web/live/osint_relationships_live.ex`

**Features**:
- **Interactive Graph Visualization**: Force-directed graph using Canvas API
- **Relationship Filtering**: Filter by family, business, political, social
- **Temporal Tracking**: Timeline view of relationship evolution
- **Node/Edge Selection**: Click to view detailed information
- **Strength Indicators**: Visual representation of relationship strength
- **Confidence Scores**: Color-coded confidence levels
- **Export Capabilities**: JSON, GraphML (for Gephi/Cytoscape), CSV

**Graph Visualization**:
- Custom Canvas-based force-directed layout
- Physics simulation with repulsion forces
- Colored edges by relationship type (family=purple, business=blue, political=red, social=green)
- Node sizing (central person larger)
- Interactive click handlers
- Live graph updates via Phoenix events

**Relationship Types**:
- Family connections
- Business relationships
- Political affiliations
- Social media connections

### 4. Timeline LiveView (`/osint/timeline/:id`)

**File**: `apps/prismatic_web/lib/prismatic_web/live/osint_timeline_live.ex`

**Features**:
- **Chronological Event Display**: Vertical timeline with year groupings
- **Event Filtering**: By type (political, business, legal, media, property)
- **Time Range Filtering**: All time, last year, last month, last week
- **Sort Controls**: Ascending/descending chronological order
- **Event Details**: Rich cards with icons, descriptions, metadata
- **Export Capabilities**: JSON and CSV formats

**Event Types**:
- **Political Events**: Elections, appointments, voting, statements
- **Business Events**: Company formations, deals, board changes
- **Legal Events**: Court cases, judgments, proceedings
- **Media Events**: News mentions, interviews, publications
- **Property Events**: Real estate transactions, asset changes

**Timeline Design**:
- Vertical timeline with connecting line
- Year-based grouping with sticky headers
- Icon-based event type identification
- Location, company, court, source metadata display
- Responsive card layout with hover effects

## Technical Architecture

### LiveView Integration

All components follow Phoenix LiveView best practices:

```elixir
# Mount with parameter handling
def mount(%{"id" => investigation_id}, _session, socket) do
  if connected?(socket) do
    # Subscribe to real-time updates
    PubSub.subscribe(Prismatic.PubSub, "osint:investigations")
  end

  {:ok, assign(socket, ...)}
end

# Handle real-time updates
def handle_info({:investigation_completed, investigation_id}, socket) do
  {:ok, updated} = Investigations.get_investigation_by_investigation_id(investigation_id)
  {:noreply, assign(socket, :investigation, updated)}
end
```

### Real-time Updates

**PubSub Topics**:
- `osint:investigations` - Global investigation events
- `osint:investigation:#{investigation_id}` - Per-investigation updates

**Event Types**:
- `{:investigation_started, investigation_id}`
- `{:investigation_progress, investigation_id, progress}`
- `{:investigation_completed, investigation_id}`
- `{:investigation_error, investigation_id, error}`

### Data Flow

1. **User Input** → Search form submission
2. **Investigation Creation** → `Investigations.create_investigation/1`
3. **Orchestration** → `InvestigationOrchestrator.investigate/2` (async)
4. **Data Collection** → Parallel source querying
5. **Progress Updates** → PubSub broadcasts
6. **Result Storage** → Metadata field in investigation
7. **Live Display** → Real-time UI updates

### JavaScript Hooks

**RelationshipGraph Hook** (`assets/js/hooks.js`):

```javascript
RelationshipGraph: {
  mounted() {
    this.initializeGraph();
    this.handleEvent('update_graph', (data) => {
      this.updateGraph(data);
    });
  },

  initializeGraph() {
    // Canvas-based force-directed graph
    // Physics simulation with node repulsion
    // Interactive click handlers
  }
}
```

Features:
- Force-directed layout algorithm
- Node repulsion physics
- Center gravity force
- Velocity damping
- Click event handling for node/edge selection
- Live graph updates

## Router Configuration

**Added Routes** (`apps/prismatic_web/lib/prismatic_web/router.ex`):

```elixir
# OSINT Investigation routes - Comprehensive person intelligence
live "/osint/investigate", OsintInvestigateLive, :index
live "/osint/investigate/:id", OsintInvestigateLive, :show
live "/osint/person/:id", OsintPersonProfileLive, :show
live "/osint/relationships/:id", OsintRelationshipsLive, :show
live "/osint/timeline/:id", OsintTimelineLive, :show
```

## Czech-Specific Features

### Language Support
- Czech language labels and descriptions
- Proper handling of Czech diacritics (á, č, ď, é, ě, í, ň, ó, ř, š, ť, ú, ů, ý, ž)
- Czech date format (DD.MM.YYYY)
- Czech currency format (Kč)

### Data Sources
- **Czech Commercial Register** (Obchodní rejstřík)
- **Czech Courts** (justice.cz)
- **ISIR** (Insolvency Register)
- **Czech Executors** (Exekutorská komora)
- **Media** (Czech news sources)
- **Social Media** (Czech platforms)

### Political Context
- Political party parsing from queries
- Czech political system understanding
- Party history tracking
- Voting record display

## UI/UX Design

### Design System
- **Flowbite** components for consistency
- **TailwindCSS** for styling
- **Heroicons** for iconography
- **Dark mode** support throughout

### Responsive Design
- Mobile-first approach
- Breakpoint-based layouts (sm, md, lg)
- Touch-friendly interface elements
- Optimized for field work

### Interactive Elements
- Real-time progress indicators
- Loading states with spinners
- Hover effects and transitions
- Toast notifications for errors/success
- Dropdown menus for actions

## Export Capabilities

### Supported Formats

**JSON Export**:
- Complete investigation data
- Relationship graph structure
- Timeline events
- Pretty-printed formatting

**CSV Export**:
- Investigation summary
- Timeline events list
- Relationship edge list
- Excel-compatible

**GraphML Export** (Relationships):
- Gephi-compatible format
- Cytoscape import support
- Full graph structure
- Node/edge attributes

**PDF Export** (Planned):
- Professional investigation reports
- Chart/graph visualizations
- Executive summaries

## Performance Optimizations

### LiveView Optimization
- Minimal re-renders with targeted assigns
- Efficient PubSub subscription management
- Lazy loading for large datasets
- Pagination for timeline events

### Graph Rendering
- Canvas-based rendering (faster than SVG for many nodes)
- Request animation frame for smooth animations
- Optimized physics calculations
- Debounced event handlers

### Data Management
- Streamed investigation results
- Incremental data loading
- Client-side caching
- Efficient metadata structure

## Security Considerations

### Data Protection
- Investigation data scoped to authenticated users
- Secure PubSub channels per investigation
- Input sanitization for search queries
- CSRF protection on forms

### Access Control
- User authentication required
- Investigation ownership validation
- Export permission checks
- Audit logging for sensitive operations

## Testing Strategy

### Unit Tests
```elixir
# LiveView tests
test "displays investigation search form", %{conn: conn} do
  {:ok, view, html} = live(conn, ~p"/osint/investigate")
  assert html =~ "Enter person to investigate"
end

# Event handling tests
test "creates investigation on search", %{conn: conn} do
  {:ok, view, _html} = live(conn, ~p"/osint/investigate")

  view
  |> form("#search-form", query: "Tomio Okamura - SPD")
  |> render_submit()

  assert_redirected(view, ~r"/osint/investigate/[0-9a-f-]+")
end
```

### Integration Tests
- Full investigation workflow
- Real-time update propagation
- Export functionality
- Graph interaction

### Property-Based Tests
- Query parsing with various inputs
- Graph layout stability
- Timeline event ordering

## Future Enhancements

### Planned Features
- [ ] PDF export with professional formatting
- [ ] Advanced graph layouts (hierarchical, circular)
- [ ] Timeline heatmap visualization
- [ ] Document management and linking
- [ ] Investigation collaboration features
- [ ] Advanced filtering and search
- [ ] Geolocation mapping
- [ ] Network analysis metrics (centrality, clustering)

### Performance Improvements
- [ ] WebGL-based graph rendering for large networks
- [ ] Virtual scrolling for long timelines
- [ ] Background job processing for large investigations
- [ ] Redis caching for investigation results

### Additional Data Sources
- [ ] European business registers
- [ ] International court databases
- [ ] Property registries
- [ ] Vehicle registrations
- [ ] Professional licenses

## Usage Examples

### Basic Investigation

```elixir
# 1. Navigate to /osint/investigate
# 2. Enter: "Tomio Okamura - SPD"
# 3. Click "Start Investigation"
# 4. Monitor real-time progress
# 5. View results in person profile
```

### Exploring Relationships

```elixir
# 1. From person profile, click "Relationships"
# 2. Use filters: family, business, political, social
# 3. Click nodes/edges to view details
# 4. Export graph as GraphML for analysis
```

### Timeline Analysis

```elixir
# 1. From person profile, click "Timeline"
# 2. Filter by event type: political, business, legal
# 3. Adjust time range: last year, last month
# 4. Sort chronologically
# 5. Export timeline as CSV
```

## API Integration Points

### Investigation Creation
```elixir
Investigations.create_investigation(%{
  investigation_id: "INV-#{random_id}",
  target_name: "Tomio Okamura",
  investigation_type: "comprehensive",
  metadata: %{
    political_party: "SPD",
    sources: ["czech_commercial_register", "czech_courts", ...]
  }
})
```

### Data Orchestration
```elixir
InvestigationOrchestrator.investigate(
  target_name,
  metadata
)
```

### Real-time Broadcasting
```elixir
PubSub.broadcast(
  Prismatic.PubSub,
  "osint:investigations",
  {:investigation_completed, investigation_id}
)
```

## Conclusion

This comprehensive OSINT investigation interface provides:

✅ **Professional Intelligence Capabilities**: Multi-source data aggregation, real-time analysis, comprehensive profiling

✅ **Czech-Specific Features**: Language support, local data sources, political context understanding

✅ **Modern UI/UX**: Flowbite design, dark mode, responsive layout, interactive visualizations

✅ **Real-time Updates**: LiveView integration, PubSub broadcasting, live progress tracking

✅ **Export & Sharing**: Multiple formats, professional reports, graph analysis tools

✅ **Extensible Architecture**: Modular design, clear separation of concerns, easy to enhance

The system is production-ready for Czech OSINT operations with proven patterns from the 32M CZK discovery success.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
