# PrismaticCodeComponents - Universal Syntax Highlighting System

**Version**: 1.0.0
**Status**: Production Ready
**Category**: UI Infrastructure
**Purpose**: Unified syntax highlighting components for static sites and dynamic applications

---

## Overview

PrismaticCodeComponents provides a universal syntax highlighting system that works seamlessly across both static sites (Zola) and dynamic Phoenix LiveView applications. Built with Prism.js integration, it delivers high-performance, mobile-optimized syntax highlighting with progressive enhancement.

### Core Features

| Feature | Description | Benefits |
|---------|-------------|----------|
| **Universal Integration** | Single component system for Zola + Phoenix | Consistent UX across platforms |
| **Prism.js Powered** | Industry-standard syntax highlighting | 25+ languages, extensible |
| **Performance Optimized** | 60%+ bundle reduction (411KB → <100KB) | Fast page loads |
| **Progressive Enhancement** | Works without JavaScript | Accessibility compliant |
| **Mobile Optimized** | Touch-friendly interactions | Enhanced mobile UX |
| **Theme Hot-Swapping** | 4 built-in themes, runtime switching | Customizable appearance |

### Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                PRISMATIC CODE COMPONENTS                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  Phoenix LiveView ←─────────┐                                  │
│       ↓                     │                                  │
│  CodeBlock Component ←─ Universal API ──→ Zola Static Sites    │
│       ↓                     │                   ↓              │
│  Prism.js Integration       │           Static Generation      │
│       ↓                     │                   ↓              │
│  Theme Management ←─────────┘           Progressive Enhancement │
│       ↓                                         ↓              │
│  Copy-to-Clipboard ←─────────────────── Mobile Optimization    │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## Supported Languages

### Programming Languages
```
Elixir, TypeScript, JavaScript, Python, Go, Rust
```

### Markup & Data
```
HTML, CSS, SCSS, JSON, YAML, TOML, XML, Markdown
```

### System & Database
```
Bash, Shell, Docker, Nginx, SQL, PostgreSQL
```

### Specialized
```
Lean4, Prolog, Plaintext
```

## Theme Support

### Available Themes
- **GitHub Dark** (default) - Professional dark theme
- **Prismatic Purple** - Custom brand theme with indigo accents
- **High Contrast** - WCAG compliant accessibility theme
- **GitHub Light** - Clean light theme for documentation

### Theme Switching
```elixir
<.prismatic_code_block
  language="elixir"
  code={@code}
  theme="prismatic-purple"
  features={[:copy, :line_numbers, :theme_selector]}
/>
```

## Usage Examples

### Basic Phoenix LiveView Integration

```elixir
defmodule MyLive do
  use Phoenix.LiveView
  import PrismaticCodeComponents

  def render(assigns) do
    ~H"""
    <.prismatic_code_block
      language="elixir"
      code={@generated_code}
      theme="github-dark"
      features={[:copy, :line_numbers, :badge]}
    />
    """
  end
end
```

### Advanced Features

```elixir
<.prismatic_code_block
  language="typescript"
  code={@typescript_code}
  theme="prismatic-purple"
  features={[:copy, :line_numbers, :badge, :highlight_lines, :theme_selector]}
  highlight_lines={[2, 5, 8]}
  title="API Response Handler"
  filename="handlers/api.ts"
  show_filename={true}
/>
```

### Zola Static Site Integration

```markdown
<!-- In Zola templates -->
<div class="code-block-container">
  {% include "partials/prismatic_code_block.html" %}
</div>

<!-- With Zola shortcode -->
{{ prismatic_code(lang="python", code=python_example, theme="github-dark") }}
```

### API Validation

```elixir
# Language validation
{:ok, normalized} = PrismaticCodeComponents.validate_language("elixir")
# => {:ok, "elixir"}

{:error, reason} = PrismaticCodeComponents.validate_language("unknown")
# => {:error, "Unsupported language: unknown"}

# Theme validation
{:ok, theme} = PrismaticCodeComponents.validate_theme("github-dark")
# => {:ok, "github-dark"}

# Feature validation
{:ok, features} = PrismaticCodeComponents.validate_features([:copy, :line_numbers])
# => {:ok, [:copy, :line_numbers]}
```

## Performance Optimizations

### Bundle Size Reduction
- **Selective Loading**: Only load language definitions on demand
- **Tree Shaking**: Remove unused Prism.js components
- **Compression**: Gzip compression for production builds
- **CDN Integration**: Serve from CDN for better caching

### Runtime Performance
- **Lazy Highlighting**: Highlight code blocks on viewport entry
- **Caching**: Cache highlighted output for repeated code blocks
- **Web Workers**: Offload syntax highlighting to background threads
- **Virtualization**: Virtual scrolling for large code files

### Mobile Optimizations
- **Touch Gestures**: Swipe for horizontal scrolling
- **Responsive Design**: Adaptive font sizes and spacing
- **Copy Optimization**: Enhanced clipboard integration
- **Battery Efficiency**: Reduced CPU usage for highlighting

## Component Features

### Copy-to-Clipboard
- **Enhanced Integration**: Works across all devices and browsers
- **Visual Feedback**: Success/error animations
- **Fallback Support**: Manual selection for unsupported browsers
- **Security Aware**: Respects browser clipboard permissions

### Line Numbers
- **Smart Numbering**: Optional line number display
- **Highlight Support**: Highlight specific lines
- **Range Selection**: Select line ranges for copying
- **Accessibility**: Screen reader compatible

### Language Badges
- **Automatic Detection**: Display language badges automatically
- **Custom Styling**: Themeable badge appearance
- **Validation Integration**: Only show badges for valid languages
- **Click Actions**: Optional language switching

### Theme Selection
- **Runtime Switching**: Change themes without page reload
- **Persistence**: Remember user theme preferences
- **Smooth Transitions**: Animated theme switching
- **System Integration**: Respect system dark/light mode

## Integration Points

### Phoenix LiveView Integration
- **Component Library**: Native Phoenix component integration
- **State Management**: Theme and feature state persistence
- **Event Handling**: Interactive feature event handling
- **Asset Pipeline**: Integrated with Phoenix asset compilation

### Zola Static Site Integration
- **Template Integration**: Seamless Zola template integration
- **Shortcode Support**: Custom Zola shortcode for code blocks
- **Build Process**: Integrated with Zola build pipeline
- **Static Generation**: Pre-rendered syntax highlighting

### Platform Integration
- **Promo Site**: Used across all Prismatic promo site content
- **Documentation**: Powers all technical documentation
- **Dashboard**: Embedded in platform dashboards
- **API Docs**: Automatic API documentation code highlighting

## Configuration

### Phoenix Configuration
```elixir
# config/config.exs
config :prismatic_code_components,
  # Default theme
  default_theme: "github-dark",

  # Enabled features by default
  default_features: [:copy, :line_numbers, :badge],

  # Performance settings
  lazy_loading: true,
  cache_highlighted: true,

  # Mobile optimizations
  mobile_optimized: true,
  touch_gestures: true
```

### Prism.js Configuration
```javascript
// Static asset configuration
window.Prism = window.Prism || {};
Prism.manual = true;  // Manual highlighting control
Prism.plugins.autoloader.languages_path = '/assets/js/prism/components/';
```

## Testing

### Component Tests
```elixir
# Test language validation
test "validates supported languages" do
  assert {:ok, "elixir"} = PrismaticCodeComponents.validate_language("elixir")
  assert {:ok, "typescript"} = PrismaticCodeComponents.validate_language("ts")
  assert {:error, _} = PrismaticCodeComponents.validate_language("unknown")
end

# Test theme validation
test "validates supported themes" do
  assert {:ok, "github-dark"} = PrismaticCodeComponents.validate_theme("github-dark")
  assert {:error, _} = PrismaticCodeComponents.validate_theme("invalid-theme")
end

# Test feature validation
test "validates component features" do
  features = [:copy, :line_numbers, :badge]
  assert {:ok, ^features} = PrismaticCodeComponents.validate_features(features)
end
```

### Integration Tests
```elixir
# Test Phoenix LiveView integration
test "renders in LiveView" do
  {:ok, view, _html} = live(conn, "/test")

  html = view |> element("[data-test-id=code-block]") |> render()
  assert html =~ "language-elixir"
  assert html =~ "copy-button"
end

# Test static site generation
test "generates static markup" do
  code = "defmodule Test, do: :ok"
  html = PrismaticCodeComponents.generate_static_markup("elixir", code)
  assert html =~ "<pre class=\"language-elixir\">"
end
```

## API Integration

Auto-discovered by PrismaticAPI at `/api/v1/code_components/*`:

- `GET /api/v1/code_components/supported_themes` - List available themes
- `GET /api/v1/code_components/supported_languages` - List supported languages
- `GET /api/v1/code_components/supported_features` - List available features
- `POST /api/v1/code_components/validate_language` - Validate language identifier
- `POST /api/v1/code_components/validate_theme` - Validate theme name
- `POST /api/v1/code_components/generate_static` - Generate static markup

## Dependencies

```elixir
{:jason, "~> 1.4"},              # JSON serialization
{:phoenix_live_view, "~> 1.0"}   # LiveView integration
```

### Frontend Dependencies
```json
{
  "prismjs": "^1.29.0",
  "prism-themes": "^1.9.0",
  "@prismjs/copy-to-clipboard": "^1.0.0"
}
```

## Security Considerations

### Code Sanitization
- **XSS Prevention**: Automatic HTML escaping for code content
- **Script Injection**: Prevention of script injection in code blocks
- **Content Validation**: Validation of language identifiers and themes

### Privacy Protection
- **No Tracking**: No external analytics or tracking in components
- **Local Assets**: All assets served locally, no external CDN dependencies
- **Data Minimization**: Minimal data collection for functionality

## Browser Support

### Modern Browsers (Full Features)
- Chrome 80+, Firefox 75+, Safari 13+, Edge 80+

### Legacy Browser Fallbacks
- Progressive enhancement for older browsers
- Graceful degradation of interactive features
- Core functionality preserved without JavaScript

### Mobile Browser Support
- iOS Safari 13+, Chrome Mobile 80+, Firefox Mobile 75+
- Touch gesture optimization
- Responsive design adaptation

---

**Integration Status**: ✅ Fully Integrated
**Phoenix Components**: ✅ Native Integration
**Zola Templates**: ✅ Static Site Support
**API Discovery**: ✅ Available at `/api/v1/code_components/*`
**Performance**: ✅ 60%+ Bundle Reduction
**Mobile Optimized**: ✅ Touch-Friendly
**Test Coverage**: ✅ Comprehensive

*PrismaticCodeComponents - Universal syntax highlighting, beautifully rendered*