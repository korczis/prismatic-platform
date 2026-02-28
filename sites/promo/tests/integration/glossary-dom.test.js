/**
 * Integration Tests - Glossary Hover System DOM Interactions
 *
 * Tests the system working with real DOM elements, Alpine.js registration,
 * dynamic content, and various viewport configurations.
 */

function loadSystem() {
  require('../../static/js/glossary-hover-system.js');
}

// ==========================================================================
// Alpine.js registration
// ==========================================================================

describe('Alpine.js registration', function () {
  beforeEach(loadSystem);

  test('registers glossaryHover with Alpine.data', function () {
    expect(Alpine.data).toHaveBeenCalledWith('glossaryHover', expect.any(Function));
  });

  test('factory returns component with correct initial state', function () {
    var factory = Alpine.data.mock.calls.find(function (call) {
      return call[0] === 'glossaryHover';
    });

    expect(factory).toBeDefined();

    var component = factory[1]();
    expect(component).toMatchObject({
      isVisible: false,
      currentTerm: null,
      position: { x: 0, y: 0 },
      glossaryData: {}
    });
  });
});

// ==========================================================================
// DOM event integration
// ==========================================================================

describe('DOM event integration', function () {
  var container;
  var component;

  beforeEach(function () {
    loadSystem();
    container = document.createElement('div');
    document.body.appendChild(container);

    component = window.GlossarySystem.component();
    component.glossaryData = createMockGlossaryData();
  });

  afterEach(function () {
    if (container && container.parentNode) {
      container.parentNode.removeChild(container);
    }
  });

  test('finds glossary links in DOM via selector', function () {
    container.appendChild(createMockLink('/glossary/test-term/', 'Test Term'));
    container.appendChild(createMockLink('/regular-page/', 'Regular'));

    var glossaryLinks = document.querySelectorAll('a[href*="/glossary/"]');
    expect(glossaryLinks).toHaveLength(1);
  });

  test('shows tooltip on mouseenter and hides on mouseleave', function () {
    var link = createMockLink('/glossary/test-term/', 'Test Term');
    container.appendChild(link);

    component.handleMouseEnter(createMockMouseEvent('mouseenter', link));
    expect(component.isVisible).toBe(true);
    expect(component.currentTerm.title).toBe('Test Term');

    component.handleMouseLeave(createMockMouseEvent('mouseleave', link));
    expect(component.isVisible).toBe(false);
    expect(component.currentTerm).toBe(null);
  });

  test('handles nested elements inside glossary links', function () {
    var link = createMockLink('/glossary/test-term/', '');
    var span = document.createElement('span');
    span.textContent = 'Nested Text';
    link.appendChild(span);
    container.appendChild(link);

    component.handleMouseEnter(createMockMouseEvent('mouseenter', span));

    expect(component.isVisible).toBe(true);
    expect(component.currentTerm).toBeDefined();
  });
});

// ==========================================================================
// Dynamic content
// ==========================================================================

describe('Dynamic content support', function () {
  var container;
  var component;

  beforeEach(function () {
    loadSystem();
    container = document.createElement('div');
    document.body.appendChild(container);

    component = window.GlossarySystem.component();
    component.glossaryData = createMockGlossaryData();
    component.setupEventDelegation();
  });

  afterEach(function () {
    if (container && container.parentNode) {
      container.parentNode.removeChild(container);
    }
  });

  test('handles dynamically added links', function () {
    var link = createMockLink('/glossary/test-term/', 'Dynamic Term');
    container.appendChild(link);

    component.handleMouseEnter(createMockMouseEvent('mouseenter', link));

    expect(component.isVisible).toBe(true);
    expect(component.currentTerm.title).toBe('Test Term');
  });

  test('handles links added via DOM replacement', function () {
    container.textContent = '';
    var wrapper = document.createElement('div');
    var link = createMockLink('/glossary/long-term/', 'Long Term');
    wrapper.appendChild(link);
    container.appendChild(wrapper);

    component.handleMouseEnter(createMockMouseEvent('mouseenter', link));

    expect(component.isVisible).toBe(true);
    expect(component.currentTerm.title).toBe('Long Term Name That Wraps');
  });

  test('replaces tooltip when hovering different links in sequence', function () {
    var link1 = createMockLink('/glossary/test-term/', 'Term 1');
    var link2 = createMockLink('/glossary/long-term/', 'Term 2');
    container.appendChild(link1);
    container.appendChild(link2);

    component.handleMouseEnter(createMockMouseEvent('mouseenter', link1));
    expect(component.currentTerm.title).toBe('Test Term');

    component.handleMouseEnter(createMockMouseEvent('mouseenter', link2));
    expect(component.currentTerm.title).toBe('Long Term Name That Wraps');
  });
});

// ==========================================================================
// Positioning with real DOM context
// ==========================================================================

describe('Positioning in DOM', function () {
  var container;
  var calcPosition;

  beforeEach(function () {
    loadSystem();
    container = document.createElement('div');
    document.body.appendChild(container);
    calcPosition = window.GlossarySystem._calculateOptimalPosition;
  });

  afterEach(function () {
    if (container && container.parentNode) {
      container.parentNode.removeChild(container);
    }
  });

  test('positions based on getBoundingClientRect', function () {
    var link = createMockLink('/glossary/test-term/', 'Test Term');
    link.getBoundingClientRect = function () {
      return { top: 100, left: 50, bottom: 120, right: 200, width: 150, height: 20 };
    };
    container.appendChild(link);

    var position = calcPosition(link, 300, 150);

    expect(position.x).toBeGreaterThanOrEqual(16);
    // Below the link: 120 + 8 = 128
    expect(position.y).toBe(128);
  });

  test('handles viewport overflow', function () {
    window.innerWidth = 400;
    window.innerHeight = 300;

    var link = createMockLink('/glossary/test-term/', 'Test Term');
    link.getBoundingClientRect = function () {
      return { top: 250, left: 300, bottom: 270, right: 390, width: 90, height: 20 };
    };

    var position = calcPosition(link, 300, 150);

    expect(position.x).toBeLessThanOrEqual(400 - 300 - 16);
    expect(position.y).toBeLessThan(250);
  });

  test('works across common viewport sizes', function () {
    var sizes = [
      { width: 320, height: 568 },
      { width: 768, height: 1024 },
      { width: 1920, height: 1080 }
    ];

    sizes.forEach(function (size) {
      window.innerWidth = size.width;
      window.innerHeight = size.height;

      var link = createMockLink('/glossary/test-term/', 'Test Term');
      var position = calcPosition(link, 320, 160);

      expect(position.x).toBeGreaterThanOrEqual(16);
      expect(position.y).toBeGreaterThanOrEqual(16);
    });
  });
});

// ==========================================================================
// Error recovery
// ==========================================================================

describe('Error recovery in DOM', function () {
  var container;
  var component;

  beforeEach(function () {
    mockConsole();
    loadSystem();
    container = document.createElement('div');
    document.body.appendChild(container);
    component = window.GlossarySystem.component();
  });

  afterEach(function () {
    if (container && container.parentNode) {
      container.parentNode.removeChild(container);
    }
  });

  test('handles link with no href attribute', function () {
    var link = document.createElement('a');
    link.textContent = 'No Href';
    container.appendChild(link);

    expect(function () {
      component.handleMouseEnter(createMockMouseEvent('mouseenter', link));
    }).not.toThrow();

    expect(component.isVisible).toBe(false);
  });

  test('handles getBoundingClientRect failure', function () {
    var link = createMockLink('/glossary/test-term/', 'Test Term');
    link.getBoundingClientRect = function () {
      throw new Error('getBoundingClientRect failed');
    };

    var position = window.GlossarySystem._calculateOptimalPosition(link);

    expect(position).toEqual({ x: 20, y: 20 });
    expect(console.error).toHaveBeenCalled();
  });

  test('handles null event target', function () {
    expect(function () {
      component.handleMouseEnter({ target: null });
    }).not.toThrow();

    expect(component.isVisible).toBe(false);
  });
});

// ==========================================================================
// Health check
// ==========================================================================

describe('Health check integration', function () {
  beforeEach(loadSystem);

  test('health check runs without errors', function () {
    mockConsole();
    var component = window.GlossarySystem.component();
    component.performHealthCheck();

    expect(console.log).toHaveBeenCalledWith(
      '[Glossary.health]',
      'Health check completed',
      expect.any(Object)
    );
  });

  test('health status reflects DOM state', function () {
    var status = window.GlossarySystem.getHealthStatus();

    expect(status.dataLoaded).toBe(true);
    expect(status.dataEntries).toBe(3);
    expect(status.alpineDetected).toBe(true);
  });
});
