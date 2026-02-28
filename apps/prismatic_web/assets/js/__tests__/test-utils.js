/**
 * Academy Test Utilities
 *
 * Additional utilities for testing Academy JavaScript components with
 * comprehensive mocking and testing helpers.
 */

/**
 * Creates a mock DOM element with Academy-specific attributes
 * @param {string} tagName - HTML tag name
 * @param {Object} attributes - Element attributes
 * @param {Object} dataset - Data attributes
 * @returns {HTMLElement}
 */
export const createMockElement = (tagName = 'div', attributes = {}, dataset = {}) => {
  const element = document.createElement(tagName);

  Object.entries(attributes).forEach(([key, value]) => {
    element.setAttribute(key, value);
  });

  Object.entries(dataset).forEach(([key, value]) => {
    element.dataset[key] = value;
  });

  return element;
};

/**
 * Creates a mock Canvas element for Chart.js testing
 * @param {number} width - Canvas width
 * @param {number} height - Canvas height
 * @returns {HTMLCanvasElement}
 */
export const createMockCanvas = (width = 300, height = 150) => {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;

  const mockContext = {
    fillStyle: '',
    strokeStyle: '',
    lineWidth: 1,
    font: '10px sans-serif',
    textAlign: 'start',
    textBaseline: 'alphabetic',
    fillRect: jest.fn(),
    clearRect: jest.fn(),
    strokeRect: jest.fn(),
    fillText: jest.fn(),
    strokeText: jest.fn(),
    measureText: jest.fn().mockReturnValue({ width: 50 }),
    beginPath: jest.fn(),
    closePath: jest.fn(),
    moveTo: jest.fn(),
    lineTo: jest.fn(),
    arc: jest.fn(),
    stroke: jest.fn(),
    fill: jest.fn(),
    save: jest.fn(),
    restore: jest.fn(),
    translate: jest.fn(),
    rotate: jest.fn(),
    scale: jest.fn(),
    createLinearGradient: jest.fn().mockReturnValue({
      addColorStop: jest.fn()
    }),
    getImageData: jest.fn().mockReturnValue({
      data: new Uint8ClampedArray(4)
    }),
    putImageData: jest.fn(),
    canvas: canvas
  };

  canvas.getContext = jest.fn().mockReturnValue(mockContext);

  return canvas;
};

/**
 * Creates a mock Academy topic card element
 * @param {string} topicSlug - Topic slug identifier
 * @param {Object} options - Additional options
 * @returns {HTMLElement}
 */
export const createMockTopicCard = (topicSlug, options = {}) => {
  const card = createMockElement('div', {
    class: `topic-card ${options.className || ''}`,
    'data-topic-card': 'true'
  }, {
    topicSlug,
    ...options.dataset
  });

  // Add typical topic card content
  const title = document.createElement('h3');
  title.textContent = options.title || `Topic: ${topicSlug}`;
  card.appendChild(title);

  const description = document.createElement('p');
  description.textContent = options.description || `Description for ${topicSlug}`;
  card.appendChild(description);

  return card;
};

/**
 * Simulates user interaction events
 */
export const userEvents = {
  /**
   * Simulates a click event
   * @param {HTMLElement} element - Target element
   * @param {Object} options - Event options
   */
  click: (element, options = {}) => {
    const event = new MouseEvent('click', {
      bubbles: true,
      cancelable: true,
      ...options
    });
    element.dispatchEvent(event);
  },

  /**
   * Simulates a hover event (mouseenter)
   * @param {HTMLElement} element - Target element
   * @param {Object} options - Event options
   */
  hover: (element, options = {}) => {
    const event = new MouseEvent('mouseenter', {
      bubbles: true,
      cancelable: true,
      ...options
    });
    element.dispatchEvent(event);
  },

  /**
   * Simulates leaving hover (mouseleave)
   * @param {HTMLElement} element - Target element
   * @param {Object} options - Event options
   */
  unhover: (element, options = {}) => {
    const event = new MouseEvent('mouseleave', {
      bubbles: true,
      cancelable: true,
      ...options
    });
    element.dispatchEvent(event);
  },

  /**
   * Simulates keyboard input
   * @param {HTMLElement} element - Target element
   * @param {string} key - Key name
   * @param {Object} options - Event options
   */
  keyDown: (element, key, options = {}) => {
    const event = new KeyboardEvent('keydown', {
      key,
      bubbles: true,
      cancelable: true,
      ...options
    });
    element.dispatchEvent(event);
  },

  /**
   * Simulates input change
   * @param {HTMLElement} element - Target element
   * @param {string} value - New value
   */
  changeInput: (element, value) => {
    element.value = value;
    const event = new Event('input', {
      bubbles: true,
      cancelable: true
    });
    element.dispatchEvent(event);
  }
};

/**
 * Creates a mock Phoenix LiveView hook for testing
 * @param {Object} options - Hook options
 * @returns {Object} Mock hook object
 */
export const createMockPhoenixHook = (options = {}) => {
  return {
    el: options.element || createMockElement(),
    pushEvent: jest.fn(),
    pushEventTo: jest.fn(),
    handleEvent: jest.fn(),
    mounted: jest.fn(),
    updated: jest.fn(),
    destroyed: jest.fn(),
    disconnected: jest.fn(),
    reconnected: jest.fn(),
    ...options
  };
};

/**
 * Creates Academy-specific mock data
 */
export const mockData = {
  /**
   * Creates mock interconnection data
   * @param {number} count - Number of interconnections
   * @returns {Object} Mock interconnection data
   */
  interconnections: (count = 5) => ({
    total_count: count,
    recommendations: Array.from({ length: count }, (_, i) => ({
      type: ['topic', 'labs', 'glossary'][i % 3],
      title: `Test Item ${i + 1}`,
      slug: `test-item-${i + 1}`,
      description: `Description for test item ${i + 1}`,
      difficulty: ['beginner', 'intermediate', 'advanced'][i % 3],
      duration: i * 30 + 30 // 30, 60, 90, etc. minutes
    }))
  }),

  /**
   * Creates mock signal data
   * @param {number} count - Number of signals
   * @returns {Array} Mock signals
   */
  signals: (count = 4) => Array.from({ length: count }, (_, i) => ({
    name: `Signal ${i + 1}`,
    assessment: ['HIGH RISK', 'MEDIUM RISK', 'LOW RISK'][i % 3],
    confidence: 50 + (i * 10),
    color: ['red', 'yellow', 'green'][i % 3],
    source: `Source ${i + 1}`,
    timestamp: new Date(Date.now() - i * 3600000).toISOString()
  })),

  /**
   * Creates mock confidence history
   * @param {number} length - History length
   * @returns {Array} Mock confidence history
   */
  confidenceHistory: (length = 10) => Array.from({ length }, (_, i) => ({
    confidence: Math.floor(Math.random() * 100),
    timestamp: new Date(Date.now() - (length - i) * 60000).toISOString()
  })),

  /**
   * Creates mock GRACE wizard step data
   * @returns {Object} Mock step data
   */
  graceStepData: () => ({
    gather: {
      signals: ['WHOIS', 'Social Media', 'Technical Scan'],
      notes: 'Initial signal collection complete'
    },
    reliability: {
      assessments: {
        'WHOIS': 'high',
        'Social Media': 'medium',
        'Technical Scan': 'high'
      },
      methodology: 'Standard reliability assessment'
    },
    analyze: {
      conflicts: [
        { signal1: 'WHOIS', signal2: 'Social Media', severity: 'medium' }
      ],
      patterns: ['Consistent technical indicators', 'Social media silence']
    },
    correlate: {
      correlations: [
        { signals: ['WHOIS', 'Technical Scan'], strength: 0.8 }
      ],
      weights: { 'WHOIS': 0.4, 'Social Media': 0.2, 'Technical Scan': 0.4 }
    },
    evaluate: {
      assessment: 'Target shows high technical exposure with limited social media presence',
      confidence: 75,
      rationale: 'Strong technical signals, weak social intelligence'
    }
  })
};

/**
 * Test assertion helpers
 */
export const assertions = {
  /**
   * Asserts that an element has specific CSS classes
   * @param {HTMLElement} element - Target element
   * @param {string|Array} classes - Expected classes
   */
  toHaveClasses: (element, classes) => {
    const classArray = Array.isArray(classes) ? classes : [classes];
    classArray.forEach(className => {
      expect(element.classList.contains(className)).toBe(true);
    });
  },

  /**
   * Asserts that an element doesn't have specific CSS classes
   * @param {HTMLElement} element - Target element
   * @param {string|Array} classes - Unexpected classes
   */
  toNotHaveClasses: (element, classes) => {
    const classArray = Array.isArray(classes) ? classes : [classes];
    classArray.forEach(className => {
      expect(element.classList.contains(className)).toBe(false);
    });
  },

  /**
   * Asserts that a fetch call was made with specific parameters
   * @param {string} url - Expected URL
   * @param {Object} options - Expected fetch options
   */
  toHaveBeenFetchedWith: (url, options = {}) => {
    expect(global.fetch).toHaveBeenCalledWith(url, expect.objectContaining(options));
  },

  /**
   * Asserts that an Alpine component dispatched specific events
   * @param {Object} component - Alpine component instance
   * @param {Array} events - Expected events
   */
  toHaveDispatchedEvents: (component, events) => {
    events.forEach(({ name, data }) => {
      expect(component).toHaveDispatchedEvent(name, data);
    });
  }
};

/**
 * Performance testing utilities
 */
export const performance = {
  /**
   * Measures execution time of a function
   * @param {Function} fn - Function to measure
   * @returns {Promise<{result: any, duration: number}>}
   */
  measureAsync: async (fn) => {
    const start = performance.now();
    const result = await fn();
    const duration = performance.now() - start;
    return { result, duration };
  },

  /**
   * Measures synchronous execution time
   * @param {Function} fn - Function to measure
   * @returns {Object} Result and duration
   */
  measureSync: (fn) => {
    const start = performance.now();
    const result = fn();
    const duration = performance.now() - start;
    return { result, duration };
  },

  /**
   * Asserts that a function executes within a time limit
   * @param {Function} fn - Function to test
   * @param {number} maxDuration - Maximum allowed duration in ms
   */
  expectFastExecution: async (fn, maxDuration = 100) => {
    const { duration } = await performance.measureAsync(fn);
    expect(duration).toBeLessThan(maxDuration);
  }
};

/**
 * Memory leak testing utilities
 */
export const memoryLeak = {
  /**
   * Creates a large number of elements to test memory cleanup
   * @param {number} count - Number of elements to create
   * @returns {Array} Created elements
   */
  createManyElements: (count = 1000) => {
    return Array.from({ length: count }, (_, i) => {
      const element = createMockElement('div', { id: `test-element-${i}` });
      document.body.appendChild(element);
      return element;
    });
  },

  /**
   * Cleans up test elements
   * @param {Array} elements - Elements to clean up
   */
  cleanupElements: (elements) => {
    elements.forEach(element => {
      if (element.parentNode) {
        element.parentNode.removeChild(element);
      }
    });
  }
};

/**
 * Chart.js specific test utilities
 */
export const chartTestUtils = {
  /**
   * Creates a mock Chart.js dataset
   * @param {string} label - Dataset label
   * @param {Array} data - Data points
   * @param {Object} options - Additional options
   * @returns {Object} Mock dataset
   */
  createMockDataset: (label, data, options = {}) => ({
    label,
    data,
    backgroundColor: options.backgroundColor || 'rgba(59, 130, 246, 0.5)',
    borderColor: options.borderColor || 'rgba(59, 130, 246, 1)',
    borderWidth: options.borderWidth || 1,
    ...options
  }),

  /**
   * Simulates chart update with new data
   * @param {Object} chartInstance - Mock chart instance
   * @param {Array} newData - New data points
   */
  simulateChartUpdate: (chartInstance, newData) => {
    if (chartInstance.data && chartInstance.data.datasets[0]) {
      chartInstance.data.datasets[0].data = newData;
    }
    chartInstance.update();
  }
};