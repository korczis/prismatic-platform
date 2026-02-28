/**
 * Unit Tests - Glossary Hover System
 *
 * Tests core functions (slug extraction, positioning, height estimation),
 * the Alpine.js component lifecycle, and error handling.
 */

function loadSystem() {
  require('../../static/js/glossary-hover-system.js');
}

// ==========================================================================
// GlossarySystem global object
// ==========================================================================

describe('GlossarySystem global', function () {
  beforeEach(loadSystem);

  test('exposes version and empty error list', function () {
    expect(window.GlossarySystem).toBeDefined();
    expect(window.GlossarySystem.version).toBe('3.0.0');
    expect(window.GlossarySystem.errors).toEqual([]);
  });

  test('detects debug mode on localhost', function () {
    Object.defineProperty(window.location, 'hostname', {
      value: 'localhost',
      writable: true
    });

    delete window.GlossarySystem;
    loadSystem();

    expect(window.GlossarySystem.debug).toBe(true);
  });

  test('disables debug mode in production', function () {
    Object.defineProperty(window.location, 'hostname', {
      value: 'prismatic-reality.com',
      writable: true
    });

    delete window.GlossarySystem;
    loadSystem();

    expect(window.GlossarySystem.debug).toBe(false);
  });
});

// ==========================================================================
// Logging
// ==========================================================================

describe('GlossarySystem.log', function () {
  beforeEach(function () {
    mockConsole();
    loadSystem();
  });

  test('logs info messages in debug mode', function () {
    window.GlossarySystem.debug = true;
    window.GlossarySystem.log('info', 'test', 'Test message', { data: 'test' });

    expect(console.log).toHaveBeenCalledWith(
      '[Glossary.test]',
      'Test message',
      { data: 'test' }
    );
  });

  test('suppresses info messages in production', function () {
    window.GlossarySystem.debug = false;
    window.GlossarySystem.log('info', 'test', 'Test message');

    expect(console.log).not.toHaveBeenCalled();
  });

  test('always logs error messages and tracks them', function () {
    window.GlossarySystem.debug = false;
    window.GlossarySystem.log('error', 'test', 'Error message');

    expect(console.error).toHaveBeenCalledWith(
      '[Glossary.test]',
      'Error message',
      {}
    );

    expect(window.GlossarySystem.errors).toHaveLength(1);
    expect(window.GlossarySystem.errors[0]).toMatchObject({
      level: 'error',
      component: 'glossary.test',
      message: 'Error message'
    });
  });
});

// ==========================================================================
// Health status
// ==========================================================================

describe('GlossarySystem.getHealthStatus', function () {
  beforeEach(loadSystem);

  test('reports correct status when data is loaded', function () {
    var status = window.GlossarySystem.getHealthStatus();

    expect(status).toMatchObject({
      version: '3.0.0',
      dataLoaded: true,
      dataEntries: 3,
      alpineDetected: true,
      errorsCount: 0,
      lastError: null
    });
  });

  test('reports missing glossary data', function () {
    delete window.__GLOSSARY_DATA__;
    var status = window.GlossarySystem.getHealthStatus();

    expect(status.dataLoaded).toBe(false);
    expect(status.dataEntries).toBe(0);
  });

  test('reports missing Alpine.js', function () {
    delete window.Alpine;
    var status = window.GlossarySystem.getHealthStatus();

    expect(status.alpineDetected).toBe(false);
  });
});

// ==========================================================================
// Slug extraction
// ==========================================================================

describe('extractGlossarySlug', function () {
  var extractSlug;

  beforeEach(function () {
    loadSystem();
    extractSlug = window.GlossarySystem._extractGlossarySlug;
  });

  test('extracts slug from /glossary/term/ format', function () {
    var link = createMockLink('/glossary/test-term/', 'Test Term');
    expect(extractSlug(link)).toBe('test-term');
  });

  test('extracts slug from #glossary-term format', function () {
    var link = createMockLink('#glossary-test-term', 'Test Term');
    expect(extractSlug(link)).toBe('test-term');
  });

  test('extracts slug from ?glossary=term format', function () {
    var link = createMockLink('?glossary=test-term', 'Test Term');
    expect(extractSlug(link)).toBe('test-term');
  });

  test('decodes URL-encoded slugs', function () {
    var link = createMockLink('?glossary=test%20term', 'Test Term');
    expect(extractSlug(link)).toBe('test term');
  });

  test('returns null for non-glossary links', function () {
    var link = createMockLink('/not-glossary/', 'Not Glossary');
    expect(extractSlug(link)).toBe(null);
  });

  test('returns null for null input', function () {
    expect(extractSlug(null)).toBe(null);
  });

  test('returns null for link without href', function () {
    expect(extractSlug({ href: null })).toBe(null);
  });
});

// ==========================================================================
// Positioning
// ==========================================================================

describe('calculateOptimalPosition', function () {
  var calcPosition;

  beforeEach(function () {
    loadSystem();
    calcPosition = window.GlossarySystem._calculateOptimalPosition;
  });

  test('positions below and centered on target', function () {
    var link = createMockLink();
    document.body.appendChild(link);

    var position = calcPosition(link);

    expect(position.x).toBeGreaterThanOrEqual(16);
    expect(position.y).toBeGreaterThan(120); // Below the mocked bottom=120
  });

  test('clamps to viewport bounds horizontally', function () {
    window.innerWidth = 400;

    var link = createMockLink();
    link.getBoundingClientRect = function () {
      return { top: 50, left: 350, bottom: 70, right: 450, width: 100, height: 20 };
    };

    var position = calcPosition(link, 320, 160);

    expect(position.x).toBeLessThanOrEqual(400 - 320 - 16);
    expect(position.x).toBeGreaterThanOrEqual(16);
  });

  test('positions above target when bottom overflows', function () {
    window.innerHeight = 200;

    var link = createMockLink();
    link.getBoundingClientRect = function () {
      return { top: 150, left: 100, bottom: 170, right: 200, width: 100, height: 20 };
    };

    var position = calcPosition(link, 320, 160);

    expect(position.y).toBeLessThan(150);
  });

  test('centers vertically in tight viewports', function () {
    window.innerHeight = 100;

    var link = createMockLink();
    var position = calcPosition(link, 320, 160);

    expect(position.y).toBeGreaterThanOrEqual(16);
  });

  test('returns safe fallback on error', function () {
    mockConsole();

    var position = calcPosition(null);

    expect(position).toEqual({ x: 20, y: 20 });
    expect(console.error).toHaveBeenCalled();
  });
});

// ==========================================================================
// Height estimation
// ==========================================================================

describe('estimateCardHeight', function () {
  var estimateHeight;

  beforeEach(function () {
    loadSystem();
    estimateHeight = window.GlossarySystem._estimateCardHeight;
  });

  test('returns default for null term', function () {
    expect(estimateHeight(null)).toBe(160);
  });

  test('returns minimum 100px for short content', function () {
    var height = estimateHeight({ title: 'Short', description: 'Brief.' });
    expect(height).toBeGreaterThanOrEqual(100);
    expect(height).toBeLessThan(200);
  });

  test('grows with longer content', function () {
    var height = estimateHeight({
      title: 'Very Long Title That Wraps Multiple Lines',
      description: 'This is a very long description that spans multiple lines and should result in a taller estimated height for the hover card component.'
    });
    expect(height).toBeGreaterThan(150);
  });

  test('caps at 300px maximum', function () {
    var height = estimateHeight({
      title: 'Extremely Long Title '.repeat(10),
      description: 'Extremely long description '.repeat(50)
    });
    expect(height).toBeLessThanOrEqual(300);
  });

  test('returns default for malformed term', function () {
    var height = estimateHeight({ title: null, description: undefined });
    expect(height).toBe(160);
  });
});

// ==========================================================================
// Alpine.js component
// ==========================================================================

describe('Alpine component', function () {
  var component;

  beforeEach(function () {
    loadSystem();
    component = window.GlossarySystem.component();
  });

  test('has correct initial state', function () {
    expect(component).toMatchObject({
      isVisible: false,
      currentTerm: null,
      position: { x: 0, y: 0 },
      glossaryData: {}
    });
  });

  test('has all required methods', function () {
    expect(component.init).toBeInstanceOf(Function);
    expect(component.setupEventDelegation).toBeInstanceOf(Function);
    expect(component.handleMouseEnter).toBeInstanceOf(Function);
    expect(component.handleMouseLeave).toBeInstanceOf(Function);
    expect(component.showTooltip).toBeInstanceOf(Function);
    expect(component.hideTooltip).toBeInstanceOf(Function);
    expect(component.performHealthCheck).toBeInstanceOf(Function);
  });

  test('registers with Alpine.data as glossaryHover', function () {
    expect(Alpine.data).toHaveBeenCalledWith('glossaryHover', expect.any(Function));
  });
});

// ==========================================================================
// Component event handling
// ==========================================================================

describe('Component event handling', function () {
  var component;

  beforeEach(function () {
    loadSystem();
    component = window.GlossarySystem.component();
    component.glossaryData = createMockGlossaryData();
  });

  test('shows tooltip on mouseenter over glossary link', function () {
    var link = createMockLink('/glossary/test-term/', 'Test Term');
    document.body.appendChild(link);

    var event = createMockMouseEvent('mouseenter', link);
    component.handleMouseEnter(event);

    expect(component.isVisible).toBe(true);
    expect(component.currentTerm).toMatchObject({
      title: 'Test Term',
      description: expect.any(String)
    });
  });

  test('hides tooltip on mouseleave from glossary link', function () {
    var link = createMockLink('/glossary/test-term/', 'Test Term');
    component.isVisible = true;
    component.currentTerm = { title: 'Test', description: 'Test' };

    var event = createMockMouseEvent('mouseleave', link);
    component.handleMouseLeave(event);

    expect(component.isVisible).toBe(false);
    expect(component.currentTerm).toBe(null);
  });

  test('ignores events on non-glossary elements', function () {
    var regularLink = createMockLink('/regular-page/', 'Regular Link');
    var event = createMockMouseEvent('mouseenter', regularLink);
    component.handleMouseEnter(event);

    expect(component.isVisible).toBe(false);
    expect(component.currentTerm).toBe(null);
  });

  test('finds closest glossary link from nested elements', function () {
    var link = createMockLink('/glossary/test-term/', '');
    var span = document.createElement('span');
    span.textContent = 'Nested Text';
    link.appendChild(span);
    document.body.appendChild(link);

    var event = createMockMouseEvent('mouseenter', span);
    component.handleMouseEnter(event);

    expect(component.isVisible).toBe(true);
  });

  test('shows placeholder for unknown terms', function () {
    mockConsole();
    var link = createMockLink('/glossary/missing-term/', 'Missing Term');
    document.body.appendChild(link);

    component.showTooltip(createMockMouseEvent('mouseenter', link), link);

    expect(component.currentTerm).toMatchObject({
      title: 'Missing Term',
      description: expect.stringContaining('being added'),
      isPlaceholder: true
    });
  });

  test('replaces current term when hovering a different link', function () {
    var link1 = createMockLink('/glossary/test-term/', 'Term 1');
    var link2 = createMockLink('/glossary/long-term/', 'Term 2');
    document.body.appendChild(link1);
    document.body.appendChild(link2);

    component.handleMouseEnter(createMockMouseEvent('mouseenter', link1));
    expect(component.currentTerm.title).toBe('Test Term');

    component.handleMouseEnter(createMockMouseEvent('mouseenter', link2));
    expect(component.currentTerm.title).toBe('Long Term Name That Wraps');
  });
});

// ==========================================================================
// Error handling
// ==========================================================================

describe('Error handling', function () {
  beforeEach(function () {
    mockConsole();
    loadSystem();
  });

  test('showTooltip catches and logs errors', function () {
    var component = window.GlossarySystem.component();
    // Force an error by passing a link that will fail in extractGlossarySlug
    var brokenLink = { href: null, getAttribute: null, closest: null, textContent: '' };

    expect(function () {
      component.showTooltip(createMockMouseEvent(), brokenLink);
    }).not.toThrow();
  });

  test('handleMouseEnter handles missing target.closest gracefully', function () {
    var component = window.GlossarySystem.component();
    var event = createMockMouseEvent('mouseenter');
    event = { target: null };

    expect(function () {
      component.handleMouseEnter(event);
    }).not.toThrow();

    expect(component.isVisible).toBe(false);
  });

  test('setupEventDelegation handles addEventListener failures', function () {
    var component = window.GlossarySystem.component();
    var original = document.addEventListener;
    document.addEventListener = jest.fn(function () {
      throw new Error('addEventListener failed');
    });

    expect(function () {
      component.setupEventDelegation();
    }).not.toThrow();

    expect(console.error).toHaveBeenCalled();
    document.addEventListener = original;
  });

  test('init handles missing glossary data without throwing', async function () {
    delete window.__GLOSSARY_DATA__;
    var component = window.GlossarySystem.component();
    component.$nextTick = function (fn) { fn(); };

    await component.init();

    expect(component.glossaryData).toEqual({});
  });
});
