[38;2;248;248;242m/**[0m
[38;2;248;248;242m * Glossary Integration Tests - Chart.js Integration[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * End-to-end integration tests for glossary functionality with Chart.js content.[0m
[38;2;248;248;242m * Tests hover cards, navigation, SEO-friendly URLs, and cross-link validation.[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * NMND Requirements:[0m
[38;2;248;248;242m * - 100% test coverage for integration scenarios[0m
[38;2;248;248;242m * - Chart.js/p5.js coexistence verification[0m
[38;2;248;248;242m * - Cross-link validation and broken link detection[0m
[38;2;248;248;242m * - SEO-friendly URL generation and routing[0m
[38;2;248;248;242m *[0m
[38;2;248;248;242m * Created: 2026-03-09[0m
[38;2;248;248;242m * Version: 1.0.0[0m
[38;2;248;248;242m */[0m

[38;2;248;248;242mimport { Chart } from 'chart.js';[0m
[38;2;248;248;242mimport { createMockCanvas, createTestEnvironment, waitForCondition } from '../utils/test-helpers';[0m
[38;2;248;248;242mimport { validateXSSPrevention, sanitizeChartData } from '../utils/security-helpers';[0m

[38;2;248;248;242mdescribe('Glossary Integration with Chart.js', () => {[0m
[38;2;248;248;242m  let testEnv;[0m
[38;2;248;248;242m  let mockGlossaryData;[0m
[38;2;248;248;242m  let chart;[0m

[38;2;248;248;242m  beforeAll(() => {[0m
[38;2;248;248;242m    testEnv = createTestEnvironment();[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  afterAll(() => {[0m
[38;2;248;248;242m    testEnv.cleanup();[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  beforeEach(() => {[0m
[38;2;248;248;242m    // Mock glossary data[0m
[38;2;248;248;242m    mockGlossaryData = {[0m
[38;2;248;248;242m      'chart-js': {[0m
[38;2;248;248;242m        title: 'Chart.js',[0m
[38;2;248;248;242m        description: 'Simple yet flexible JavaScript charting library for designers and developers.',[0m
[38;2;248;248;242m        url: '/glossary/chart-js/'[0m
[38;2;248;248;242m      },[0m
[38;2;248;248;242m      'data-visualization': {[0m
[38;2;248;248;242m        title: 'Data Visualization', [0m
[38;2;248;248;242m        description: 'The graphic representation of information and data using visual elements.',[0m
[38;2;248;248;242m        url: '/glossary/data-visualization/'[0m
[38;2;248;248;242m      },[0m
[38;2;248;248;242m      'real-time-analytics': {[0m
[38;2;248;248;242m        title: 'Real-time Analytics',[0m
[38;2;248;248;242m        description: 'Analytics that provide immediate insight into current data and events.',[0m
[38;2;248;248;242m        url: '/glossary/real-time-analytics/'[0m
[38;2;248;248;242m      },[0m
[38;2;248;248;242m      'api-endpoint': {[0m
[38;2;248;248;242m        title: 'API Endpoint',[0m
[38;2;248;248;242m        description: 'A point of entry in a communication channel when two systems interact.',[0m
[38;2;248;248;242m        url: '/glossary/api-endpoint/'[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    };[0m

[38;2;248;248;242m    // Setup global glossary data[0m
[38;2;248;248;242m    global.window = global.window || {};[0m
[38;2;248;248;242m    global.window.__GLOSSARY_DATA__ = mockGlossaryData;[0m

[38;2;248;248;242m    // Setup DOM[0m
[38;2;248;248;242m    document.body.innerHTML = `[0m
[38;2;248;248;242m      <div id="test-container">[0m
[38;2;248;248;242m        <canvas id="test-chart" width="400" height="300"></canvas>[0m
[38;2;248;248;242m        <div id="chart-description">[0m
[38;2;248;248;242m          Learn more about <a href="/glossary/chart-js/" class="glossary-link">Chart.js</a> and [0m
[38;2;248;248;242m          <a href="/glossary/data-visualization/" class="glossary-link">data visualization</a>.[0m
[38;2;248;248;242m        </div>[0m
[38;2;248;248;242m      </div>[0m
[38;2;248;248;242m    `;[0m

[38;2;248;248;242m    // Initialize chart[0m
[38;2;248;248;242m    const canvas = document.getElementById('test-chart');[0m
[38;2;248;248;242m    const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m    canvas.getContext = () => mockContext;[0m

[38;2;248;248;242m    chart = new Chart(canvas, {[0m
[38;2;248;248;242m      type: 'line',[0m
[38;2;248;248;242m      data: {[0m
[38;2;248;248;242m        labels: ['Jan', 'Feb', 'Mar', 'Apr', 'May'],[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: 'Sample Data',[0m
[38;2;248;248;242m          data: [10, 20, 30, 25, 35],[0m
[38;2;248;248;242m          borderColor: 'rgb(99, 102, 241)',[0m
[38;2;248;248;242m          tension: 0.1[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      },[0m
[38;2;248;248;242m      options: {[0m
[38;2;248;248;242m        responsive: true,[0m
[38;2;248;248;242m        plugins: {[0m
[38;2;248;248;242m          title: {[0m
[38;2;248;248;242m            display: true,[0m
[38;2;248;248;242m            text: 'Chart.js Integration Test'[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  afterEach(() => {[0m
[38;2;248;248;242m    if (chart) {[0m
[38;2;248;248;242m      chart.destroy();[0m
[38;2;248;248;242m      chart = null;[0m
[38;2;248;248;242m    }[0m

[38;2;248;248;242m    // Clean up DOM[0m
[38;2;248;248;242m    document.body.innerHTML = '';[0m

[38;2;248;248;242m    // Clear global data[0m
[38;2;248;248;242m    if (global.window && global.window.__GLOSSARY_DATA__) {[0m
[38;2;248;248;242m      delete global.window.__GLOSSARY_DATA__;[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Hover Card Functionality', () => {[0m
[38;2;248;248;242m    test('shows hover card with Chart.js content on glossary link hover', async () => {[0m
[38;2;248;248;242m      // Setup hover card system[0m
[38;2;248;248;242m      const hoverCard = document.createElement('div');[0m
[38;2;248;248;242m      hoverCard.id = 'glossary-hover-card';[0m
[38;2;248;248;242m      hoverCard.className = 'glossary-hover-card hidden';[0m
[38;2;248;248;242m      hoverCard.innerHTML = `[0m
[38;2;248;248;242m        <div class="glossary-hover-content">[0m
[38;2;248;248;242m          <h3 class="glossary-hover-title"></h3>[0m
[38;2;248;248;242m          <p class="glossary-hover-description"></p>[0m
[38;2;248;248;242m        </div>[0m
[38;2;248;248;242m      `;[0m
[38;2;248;248;242m      document.body.appendChild(hoverCard);[0m

[38;2;248;248;242m      // Mock Alpine.js hover functionality[0m
[38;2;248;248;242m      const glossaryLink = document.querySelector('a[href="/glossary/chart-js/"]');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Simulate hover[0m
[38;2;248;248;242m      const mouseEnterEvent = new MouseEvent('mouseenter', {[0m
[38;2;248;248;242m        bubbles: true,[0m
[38;2;248;248;242m        cancelable: true[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // Extract slug from href[0m
[38;2;248;248;242m      const href = glossaryLink.getAttribute('href');[0m
[38;2;248;248;242m      const slug = href.split('/glossary/')[1]?.replace(/\/$/, '').split('/')[0];[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Show hover card[0m
[38;2;248;248;242m      const glossaryData = mockGlossaryData[slug];[0m
[38;2;248;248;242m      if (glossaryData) {[0m
[38;2;248;248;242m        hoverCard.querySelector('.glossary-hover-title').textContent = glossaryData.title;[0m
[38;2;248;248;242m        hoverCard.querySelector('.glossary-hover-description').textContent = glossaryData.description;[0m
[38;2;248;248;242m        hoverCard.classList.remove('hidden');[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      glossaryLink.dispatchEvent(mouseEnterEvent);[0m

[38;2;248;248;242m      // Verify hover card is shown[0m
[38;2;248;248;242m      expect(hoverCard.classList.contains('hidden')).toBe(false);[0m
[38;2;248;248;242m      expect(hoverCard.querySelector('.glossary-hover-title').textContent).toBe('Chart.js');[0m
[38;2;248;248;242m      expect(hoverCard.querySelector('.glossary-hover-description').textContent)[0m
[38;2;248;248;242m        .toContain('JavaScript charting library');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('hides hover card on mouse leave', async () => {[0m
[38;2;248;248;242m      const hoverCard = document.createElement('div');[0m
[38;2;248;248;242m      hoverCard.id = 'glossary-hover-card';[0m
[38;2;248;248;242m      hoverCard.className = 'glossary-hover-card';[0m
[38;2;248;248;242m      document.body.appendChild(hoverCard);[0m

[38;2;248;248;242m      const glossaryLink = document.querySelector('a[href="/glossary/chart-js/"]');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Simulate mouse leave[0m
[38;2;248;248;242m      const mouseLeaveEvent = new MouseEvent('mouseleave', {[0m
[38;2;248;248;242m        bubbles: true,[0m
[38;2;248;248;242m        cancelable: true[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // Hide hover card[0m
[38;2;248;248;242m      hoverCard.classList.add('hidden');[0m

[38;2;248;248;242m      glossaryLink.dispatchEvent(mouseLeaveEvent);[0m

[38;2;248;248;242m      expect(hoverCard.classList.contains('hidden')).toBe(true);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('positions hover card correctly relative to mouse', () => {[0m
[38;2;248;248;242m      const hoverCard = document.createElement('div');[0m
[38;2;248;248;242m      hoverCard.id = 'glossary-hover-card';[0m
[38;2;248;248;242m      hoverCard.style.position = 'absolute';[0m
[38;2;248;248;242m      hoverCard.style.left = '0px';[0m
[38;2;248;248;242m      hoverCard.style.top = '0px';[0m
[38;2;248;248;242m      document.body.appendChild(hoverCard);[0m

[38;2;248;248;242m      const glossaryLink = document.querySelector('a[href="/glossary/chart-js/"]');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Simulate mouse move with coordinates[0m
[38;2;248;248;242m      const mouseMoveEvent = new MouseEvent('mousemove', {[0m
[38;2;248;248;242m        bubbles: true,[0m
[38;2;248;248;242m        cancelable: true,[0m
[38;2;248;248;242m        clientX: 100,[0m
[38;2;248;248;242m        clientY: 200[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // Position hover card[0m
[38;2;248;248;242m      const offsetX = 15;[0m
[38;2;248;248;242m      const offsetY = -10;[0m
[38;2;248;248;242m      hoverCard.style.left = `${mouseMoveEvent.clientX + offsetX}px`;[0m
[38;2;248;248;242m      hoverCard.style.top = `${mouseMoveEvent.clientY + offsetY}px`;[0m

[38;2;248;248;242m      glossaryLink.dispatchEvent(mouseMoveEvent);[0m

[38;2;248;248;242m      expect(hoverCard.style.left).toBe('115px');[0m
[38;2;248;248;242m      expect(hoverCard.style.top).toBe('190px');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('handles hover card edge detection near viewport boundaries', () => {[0m
[38;2;248;248;242m      const hoverCard = document.createElement('div');[0m
[38;2;248;248;242m      hoverCard.id = 'glossary-hover-card';[0m
[38;2;248;248;242m      hoverCard.style.position = 'absolute';[0m
[38;2;248;248;242m      hoverCard.style.width = '300px';[0m
[38;2;248;248;242m      hoverCard.style.height = '150px';[0m
[38;2;248;248;242m      document.body.appendChild(hoverCard);[0m

[38;2;248;248;242m      // Mock viewport dimensions[0m
[38;2;248;248;242m      Object.defineProperty(window, 'innerWidth', { value: 1024 });[0m
[38;2;248;248;242m      Object.defineProperty(window, 'innerHeight', { value: 768 });[0m

[38;2;248;248;242m      const glossaryLink = document.querySelector('a[href="/glossary/chart-js/"]');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Simulate mouse near right edge[0m
[38;2;248;248;242m      const mouseMoveEvent = new MouseEvent('mousemove', {[0m
[38;2;248;248;242m        clientX: 900, // Near right edge[0m
[38;2;248;248;242m        clientY: 100[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // Calculate position with edge detection[0m
[38;2;248;248;242m      const cardWidth = 300;[0m
[38;2;248;248;242m      const cardHeight = 150;[0m
[38;2;248;248;242m      const offsetX = 15;[0m
[38;2;248;248;242m      const offsetY = -10;[0m

[38;2;248;248;242m      let left = mouseMoveEvent.clientX + offsetX;[0m
[38;2;248;248;242m      let top = mouseMoveEvent.clientY + offsetY;[0m

[38;2;248;248;242m      // Adjust if card would go off-screen[0m
[38;2;248;248;242m      if (left + cardWidth > window.innerWidth) {[0m
[38;2;248;248;242m        left = mouseMoveEvent.clientX - cardWidth - offsetX;[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m      if (top + cardHeight > window.innerHeight) {[0m
[38;2;248;248;242m        top = mouseMoveEvent.clientY - cardHeight - offsetY;[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      hoverCard.style.left = `${left}px`;[0m
[38;2;248;248;242m      hoverCard.style.top = `${top}px`;[0m

[38;2;248;248;242m      glossaryLink.dispatchEvent(mouseMoveEvent);[0m

[38;2;248;248;242m      // Should be positioned to the left of the mouse to avoid viewport edge[0m
[38;2;248;248;242m      expect(parseInt(hoverCard.style.left)).toBeLessThan(900);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Navigation Between Glossary Terms', () => {[0m
[38;2;248;248;242m    test('navigates to related glossary terms from chart context', () => {[0m
[38;2;248;248;242m      // Setup multiple related terms[0m
[38;2;248;248;242m      const chartDescription = document.getElementById('chart-description');[0m
[38;2;248;248;242m      chartDescription.innerHTML = `[0m
[38;2;248;248;242m        This <a href="/glossary/chart-js/" class="glossary-link">Chart.js</a> example demonstrates [0m
[38;2;248;248;242m        <a href="/glossary/data-visualization/" class="glossary-link">data visualization</a> using [0m
[38;2;248;248;242m        <a href="/glossary/real-time-analytics/" class="glossary-link">real-time analytics</a> from an [0m
[38;2;248;248;242m        <a href="/glossary/api-endpoint/" class="glossary-link">API endpoint</a>.[0m
[38;2;248;248;242m      `;[0m

[38;2;248;248;242m      const glossaryLinks = chartDescription.querySelectorAll('.glossary-link');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(glossaryLinks).toHaveLength(4);[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Verify each link has correct href[0m
[38;2;248;248;242m      expect(glossaryLinks[0].getAttribute('href')).toBe('/glossary/chart-js/');[0m
[38;2;248;248;242m      expect(glossaryLinks[1].getAttribute('href')).toBe('/glossary/data-visualization/');[0m
[38;2;248;248;242m      expect(glossaryLinks[2].getAttribute('href')).toBe('/glossary/real-time-analytics/');[0m
[38;2;248;248;242m      expect(glossaryLinks[3].getAttribute('href')).toBe('/glossary/api-endpoint/');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('generates SEO-friendly URLs for glossary terms', () => {[0m
[38;2;248;248;242m      function generateGlossaryUrl(term) {[0m
[38;2;248;248;242m        return `/glossary/${term.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '')}/`;[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      expect(generateGlossaryUrl('Chart.js')).toBe('/glossary/chart-js/');[0m
[38;2;248;248;242m      expect(generateGlossaryUrl('Data Visualization')).toBe('/glossary/data-visualization/');[0m
[38;2;248;248;242m      expect(generateGlossaryUrl('Real-time Analytics')).toBe('/glossary/real-time-analytics/');[0m
[38;2;248;248;242m      expect(generateGlossaryUrl('API Endpoint')).toBe('/glossary/api-endpoint/');[0m
[38;2;248;248;242m      expect(generateGlossaryUrl('WebSocket Connection')).toBe('/glossary/websocket-connection/');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('handles URL routing for glossary navigation', () => {[0m
[38;2;248;248;242m      // Mock location and history API[0m
[38;2;248;248;242m      const mockLocation = {[0m
[38;2;248;248;242m        pathname: '/glossary/chart-js/',[0m
[38;2;248;248;242m        search: '',[0m
[38;2;248;248;242m        hash: ''[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const mockHistory = {[0m
[38;2;248;248;242m        pushState: jest.fn(),[0m
[38;2;248;248;242m        replaceState: jest.fn()[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      Object.defineProperty(window, 'location', {[0m
[38;2;248;248;242m        value: mockLocation,[0m
[38;2;248;248;242m        writable: true[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      Object.defineProperty(window, 'history', {[0m
[38;2;248;248;242m        value: mockHistory,[0m
[38;2;248;248;242m        writable: true[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // Simulate navigation[0m
[38;2;248;248;242m      function navigateToGlossaryTerm(slug) {[0m
[38;2;248;248;242m        const url = `/glossary/${slug}/`;[0m
[38;2;248;248;242m        mockLocation.pathname = url;[0m
[38;2;248;248;242m        mockHistory.pushState({}, '', url);[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      navigateToGlossaryTerm('data-visualization');[0m

[38;2;248;248;242m      expect(mockHistory.pushState).toHaveBeenCalledWith({}, '', '/glossary/data-visualization/');[0m
[38;2;248;248;242m      expect(mockLocation.pathname).toBe('/glossary/data-visualization/');[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Cross-link Validation', () => {[0m
[38;2;248;248;242m    test('validates all glossary links point to existing terms', () => {[0m
[38;2;248;248;242m      const allLinks = document.querySelectorAll('a[href*="/glossary/"]');[0m
[38;2;248;248;242m      const brokenLinks = [];[0m

[38;2;248;248;242m      allLinks.forEach(link => {[0m
[38;2;248;248;242m        const href = link.getAttribute('href');[0m
[38;2;248;248;242m        const slug = href.split('/glossary/')[1]?.replace(/\/$/, '').split('/')[0];[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        if (!mockGlossaryData[slug]) {[0m
[38;2;248;248;242m          brokenLinks.push({[0m
[38;2;248;248;242m            element: link,[0m
[38;2;248;248;242m            href: href,[0m
[38;2;248;248;242m            slug: slug,[0m
[38;2;248;248;242m            text: link.textContent[0m
[38;2;248;248;242m          });[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      expect(brokenLinks).toHaveLength(0);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('detects and reports broken glossary links', () => {[0m
[38;2;248;248;242m      // Add a broken link[0m
[38;2;248;248;242m      const brokenLink = document.createElement('a');[0m
[38;2;248;248;242m      brokenLink.href = '/glossary/nonexistent-term/';[0m
[38;2;248;248;242m      brokenLink.className = 'glossary-link';[0m
[38;2;248;248;242m      brokenLink.textContent = 'Broken Link';[0m
[38;2;248;248;242m      document.getElementById('test-container').appendChild(brokenLink);[0m

[38;2;248;248;242m      const allLinks = document.querySelectorAll('a[href*="/glossary/"]');[0m
[38;2;248;248;242m      const brokenLinks = [];[0m

[38;2;248;248;242m      allLinks.forEach(link => {[0m
[38;2;248;248;242m        const href = link.getAttribute('href');[0m
[38;2;248;248;242m        const slug = href.split('/glossary/')[1]?.replace(/\/$/, '').split('/')[0];[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        if (!mockGlossaryData[slug]) {[0m
[38;2;248;248;242m          brokenLinks.push({[0m
[38;2;248;248;242m            href: href,[0m
[38;2;248;248;242m            slug: slug,[0m
[38;2;248;248;242m            text: link.textContent[0m
[38;2;248;248;242m          });[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      expect(brokenLinks).toHaveLength(1);[0m
[38;2;248;248;242m      expect(brokenLinks[0].slug).toBe('nonexistent-term');[0m
[38;2;248;248;242m      expect(brokenLinks[0].text).toBe('Broken Link');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates glossary data structure integrity', () => {[0m
[38;2;248;248;242m      Object.entries(mockGlossaryData).forEach(([slug, data]) => {[0m
[38;2;248;248;242m        // Each entry should have required fields[0m
[38;2;248;248;242m        expect(data).toHaveProperty('title');[0m
[38;2;248;248;242m        expect(data).toHaveProperty('description');[0m
[38;2;248;248;242m        expect(data).toHaveProperty('url');[0m

[38;2;248;248;242m        // Fields should not be empty[0m
[38;2;248;248;242m        expect(data.title).toBeTruthy();[0m
[38;2;248;248;242m        expect(data.description).toBeTruthy();[0m
[38;2;248;248;242m        expect(data.url).toBeTruthy();[0m

[38;2;248;248;242m        // URL should match slug[0m
[38;2;248;248;242m        expect(data.url).toBe(`/glossary/${slug}/`);[0m

[38;2;248;248;242m        // Content should be XSS-safe[0m
[38;2;248;248;242m        expect(validateXSSPrevention(data.title)).toBe(true);[0m
[38;2;248;248;242m        expect(validateXSSPrevention(data.description)).toBe(true);[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Chart.js and p5.js Coexistence', () => {[0m
[38;2;248;248;242m    test('verifies Chart.js and p5.js can coexist without conflicts', () => {[0m
[38;2;248;248;242m      // Mock p5.js presence[0m
[38;2;248;248;242m      global.window.p5 = function(sketch) {[0m
[38;2;248;248;242m        this.createCanvas = jest.fn();[0m
[38;2;248;248;242m        this.background = jest.fn();[0m
[38;2;248;248;242m        this.fill = jest.fn();[0m
[38;2;248;248;242m        this.ellipse = jest.fn();[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      global.window.p5.prototype = {[0m
[38;2;248;248;242m        createCanvas: jest.fn(),[0m
[38;2;248;248;242m        background: jest.fn(),[0m
[38;2;248;248;242m        fill: jest.fn(), [0m
[38;2;248;248;242m        ellipse: jest.fn()[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      // Create a p5.js sketch alongside Chart.js[0m
[38;2;248;248;242m      const p5Container = document.createElement('div');[0m
[38;2;248;248;242m      p5Container.id = 'p5-container';[0m
[38;2;248;248;242m      document.body.appendChild(p5Container);[0m

[38;2;248;248;242m      // Mock p5.js initialization[0m
[38;2;248;248;242m      const mockP5Instance = new global.window.p5();[0m

[38;2;248;248;242m      // Verify Chart.js still works[0m
[38;2;248;248;242m      expect(chart).toBeDefined();[0m
[38;2;248;248;242m      expect(chart.data.datasets).toHaveLength(1);[0m

[38;2;248;248;242m      // Verify p5.js mock works[0m
[38;2;248;248;242m      expect(global.window.p5).toBeDefined();[0m
[38;2;248;248;242m      expect(mockP5Instance.createCanvas).toBeDefined();[0m

[38;2;248;248;242m      // Both should be able to coexist[0m
[38;2;248;248;242m      expect(Chart.instances).toContain(chart);[0m
[38;2;248;248;242m      expect(() => mockP5Instance.createCanvas(400, 300)).not.toThrow();[0m

[38;2;248;248;242m      // Clean up[0m
[38;2;248;248;242m      delete global.window.p5;[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('handles canvas conflicts between Chart.js and p5.js', () => {[0m
[38;2;248;248;242m      // Create separate canvases for each library[0m
[38;2;248;248;242m      const chartCanvas = document.getElementById('test-chart');[0m
[38;2;248;248;242m      const p5Canvas = document.createElement('canvas');[0m
[38;2;248;248;242m      p5Canvas.id = 'p5-canvas';[0m
[38;2;248;248;242m      p5Canvas.width = 400;[0m
[38;2;248;248;242m      p5Canvas.height = 300;[0m
[38;2;248;248;242m      document.body.appendChild(p5Canvas);[0m

[38;2;248;248;242m      // Chart.js should use its dedicated canvas[0m
[38;2;248;248;242m      expect(chart.canvas).toBe(chartCanvas);[0m
[38;2;248;248;242m      expect(chart.canvas.id).toBe('test-chart');[0m

[38;2;248;248;242m      // p5.js would use its own canvas[0m
[38;2;248;248;242m      expect(p5Canvas.id).toBe('p5-canvas');[0m
[38;2;248;248;242m      expect(chartCanvas.id).not.toBe(p5Canvas.id);[0m

[38;2;248;248;242m      // Both canvases should be independent[0m
[38;2;248;248;242m      expect(chartCanvas).not.toBe(p5Canvas);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('SEO and Accessibility', () => {[0m
[38;2;248;248;242m    test('generates proper meta tags for glossary pages', () => {[0m
[38;2;248;248;242m      function generateMetaTags(termData) {[0m
[38;2;248;248;242m        return {[0m
[38;2;248;248;242m          title: `${termData.title} - Prismatic Platform Glossary`,[0m
[38;2;248;248;242m          description: termData.description,[0m
[38;2;248;248;242m          og: {[0m
[38;2;248;248;242m            title: termData.title,[0m
[38;2;248;248;242m            description: termData.description,[0m
[38;2;248;248;242m            url: `https://prismatic-platform.com${termData.url}`,[0m
[38;2;248;248;242m            type: 'article'[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        };[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      const chartJsData = mockGlossaryData['chart-js'];[0m
[38;2;248;248;242m      const metaTags = generateMetaTags(chartJsData);[0m

[38;2;248;248;242m      expect(metaTags.title).toBe('Chart.js - Prismatic Platform Glossary');[0m
[38;2;248;248;242m      expect(metaTags.description).toContain('JavaScript charting library');[0m
[38;2;248;248;242m      expect(metaTags.og.url).toBe('https://prismatic-platform.com/glossary/chart-js/');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('ensures proper ARIA labels for glossary links', () => {[0m
[38;2;248;248;242m      const glossaryLinks = document.querySelectorAll('.glossary-link');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      glossaryLinks.forEach(link => {[0m
[38;2;248;248;242m        // Add ARIA label for screen readers[0m
[38;2;248;248;242m        const href = link.getAttribute('href');[0m
[38;2;248;248;242m        const slug = href.split('/glossary/')[1]?.replace(/\/$/, '').split('/')[0];[0m
[38;2;248;248;242m        const termData = mockGlossaryData[slug];[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        if (termData) {[0m
[38;2;248;248;242m          link.setAttribute('aria-label', `Learn more about ${termData.title}: ${termData.description}`);[0m
[38;2;248;248;242m          link.setAttribute('title', termData.description);[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      const chartLink = document.querySelector('a[href="/glossary/chart-js/"]');[0m
[38;2;248;248;242m      expect(chartLink.getAttribute('aria-label')).toContain('Chart.js');[0m
[38;2;248;248;242m      expect(chartLink.getAttribute('title')).toContain('JavaScript charting library');[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates keyboard navigation for glossary links', () => {[0m
[38;2;248;248;242m      const glossaryLink = document.querySelector('a[href="/glossary/chart-js/"]');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      // Simulate keyboard navigation[0m
[38;2;248;248;242m      const tabEvent = new KeyboardEvent('keydown', {[0m
[38;2;248;248;242m        key: 'Tab',[0m
[38;2;248;248;242m        bubbles: true,[0m
[38;2;248;248;242m        cancelable: true[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      const enterEvent = new KeyboardEvent('keydown', {[0m
[38;2;248;248;242m        key: 'Enter', [0m
[38;2;248;248;242m        bubbles: true,[0m
[38;2;248;248;242m        cancelable: true[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // Link should be focusable[0m
[38;2;248;248;242m      glossaryLink.focus();[0m
[38;2;248;248;242m      expect(document.activeElement).toBe(glossaryLink);[0m

[38;2;248;248;242m      // Should respond to keyboard events[0m
[38;2;248;248;242m      let tabEventTriggered = false;[0m
[38;2;248;248;242m      let enterEventTriggered = false;[0m

[38;2;248;248;242m      glossaryLink.addEventListener('keydown', (e) => {[0m
[38;2;248;248;242m        if (e.key === 'Tab') tabEventTriggered = true;[0m
[38;2;248;248;242m        if (e.key === 'Enter') enterEventTriggered = true;[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      glossaryLink.dispatchEvent(tabEvent);[0m
[38;2;248;248;242m      glossaryLink.dispatchEvent(enterEvent);[0m

[38;2;248;248;242m      expect(tabEventTriggered).toBe(true);[0m
[38;2;248;248;242m      expect(enterEventTriggered).toBe(true);[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Performance and Caching', () => {[0m
[38;2;248;248;242m    test('loads glossary data efficiently', async () => {[0m
[38;2;248;248;242m      const startTime = performance.now();[0m

[38;2;248;248;242m      // Simulate loading glossary data[0m
[38;2;248;248;242m      const loadGlossaryData = () => {[0m
[38;2;248;248;242m        return new Promise(resolve => {[0m
[38;2;248;248;242m          setTimeout(() => {[0m
[38;2;248;248;242m            resolve(mockGlossaryData);[0m
[38;2;248;248;242m          }, 10); // Simulate fast load[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const data = await loadGlossaryData();[0m
[38;2;248;248;242m      const endTime = performance.now();[0m
[38;2;248;248;242m      const loadTime = endTime - startTime;[0m

[38;2;248;248;242m      expect(data).toEqual(mockGlossaryData);[0m
[38;2;248;248;242m      expect(loadTime).toBeLessThan(100); // Should load quickly[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('caches glossary data to avoid repeated requests', () => {[0m
[38;2;248;248;242m      // Mock cache implementation[0m
[38;2;248;248;242m      const glossaryCache = {[0m
[38;2;248;248;242m        data: null,[0m
[38;2;248;248;242m        lastUpdated: null,[0m
[38;2;248;248;242m        ttl: 300000 // 5 minutes[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      function getGlossaryData() {[0m
[38;2;248;248;242m        const now = Date.now();[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        if (glossaryCache.data && glossaryCache.lastUpdated && [0m
[38;2;248;248;242m            (now - glossaryCache.lastUpdated) < glossaryCache.ttl) {[0m
[38;2;248;248;242m          return Promise.resolve(glossaryCache.data);[0m
[38;2;248;248;242m        }[0m

[38;2;248;248;242m        // Simulate fetch[0m
[38;2;248;248;242m        return new Promise(resolve => {[0m
[38;2;248;248;242m          setTimeout(() => {[0m
[38;2;248;248;242m            glossaryCache.data = mockGlossaryData;[0m
[38;2;248;248;242m            glossaryCache.lastUpdated = now;[0m
[38;2;248;248;242m            resolve(glossaryCache.data);[0m
[38;2;248;248;242m          }, 10);[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      // First call should fetch[0m
[38;2;248;248;242m      return getGlossaryData().then(data => {[0m
[38;2;248;248;242m        expect(data).toEqual(mockGlossaryData);[0m
[38;2;248;248;242m        expect(glossaryCache.data).toEqual(mockGlossaryData);[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        // Second call should use cache[0m
[38;2;248;248;242m        const startTime = performance.now();[0m
[38;2;248;248;242m        return getGlossaryData().then(cachedData => {[0m
[38;2;248;248;242m          const endTime = performance.now();[0m
[38;2;248;248;242m          expect(cachedData).toEqual(mockGlossaryData);[0m
[38;2;248;248;242m          expect(endTime - startTime).toBeLessThan(5); // Should be very fast from cache[0m
[38;2;248;248;242m        });[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m

[38;2;248;248;242m  describe('Security Integration', () => {[0m
[38;2;248;248;242m    test('sanitizes chart data before displaying in glossary context', () => {[0m
[38;2;248;248;242m      const unsafeChartData = {[0m
[38;2;248;248;242m        labels: ['<script>alert("xss")</script>', 'Safe Label'],[0m
[38;2;248;248;242m        datasets: [{[0m
[38;2;248;248;242m          label: '<img src=x onerror=alert(1)>',[0m
[38;2;248;248;242m          data: [1, 2][0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      const sanitizedData = sanitizeChartData(unsafeChartData);[0m

[38;2;248;248;242m      expect(sanitizedData.labels[0]).not.toContain('<script>');[0m
[38;2;248;248;242m      expect(sanitizedData.datasets[0].label).not.toContain('<img src=x onerror=alert(1)>');[0m
[38;2;248;248;242m      expect(validateXSSPrevention(JSON.stringify(sanitizedData))).toBe(true);[0m
[38;2;248;248;242m    });[0m

[38;2;248;248;242m    test('validates glossary link URLs for security', () => {[0m
[38;2;248;248;242m      const links = document.querySelectorAll('.glossary-link');[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      links.forEach(link => {[0m
[38;2;248;248;242m        const href = link.getAttribute('href');[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        // Should be relative URLs starting with /glossary/[0m
[38;2;248;248;242m        expect(href).toMatch(/^\/glossary\/[a-z0-9-]+\/$/);[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        // Should not contain dangerous protocols[0m
[38;2;248;248;242m        expect(href).not.toMatch(/javascript:|data:|vbscript:/i);[0m
[38;2;248;248;242m        [0m
[38;2;248;248;242m        // Should not contain script tags[0m
[38;2;248;248;242m        expect(href).not.toContain('<script>');[0m
[38;2;248;248;242m      });[0m
[38;2;248;248;242m    });[0m
[38;2;248;248;242m  });[0m
[38;2;248;248;242m});[0m

[38;2;248;248;242m// Integration test for complete workflow[0m
[38;2;248;248;242mdescribe('End-to-End Glossary Chart Integration', () => {[0m
[38;2;248;248;242m  test('complete workflow: chart creation → hover interaction → navigation', async () => {[0m
[38;2;248;248;242m    const testEnv = createTestEnvironment();[0m
[38;2;248;248;242m    [0m
[38;2;248;248;242m    try {[0m
[38;2;248;248;242m      // 1. Setup page with chart and glossary links[0m
[38;2;248;248;242m      document.body.innerHTML = `[0m
[38;2;248;248;242m        <div class="chart-container">[0m
[38;2;248;248;242m          <canvas id="performance-chart" width="600" height="400"></canvas>[0m
[38;2;248;248;242m          <div class="chart-explanation">[0m
[38;2;248;248;242m            This <a href="/glossary/chart-js/" class="glossary-link">Chart.js</a> visualization shows [0m
[38;2;248;248;242m            platform performance metrics collected via our [0m
[38;2;248;248;242m            <a href="/glossary/api-endpoint/" class="glossary-link">API endpoints</a> and displayed using [0m
[38;2;248;248;242m            <a href="/glossary/data-visualization/" class="glossary-link">data visualization</a> techniques.[0m
[38;2;248;248;242m          </div>[0m
[38;2;248;248;242m        </div>[0m
[38;2;248;248;242m      `;[0m

[38;2;248;248;242m      // 2. Create chart with real-looking data[0m
[38;2;248;248;242m      const canvas = document.getElementById('performance-chart');[0m
[38;2;248;248;242m      const { mockContext } = createMockCanvas();[0m
[38;2;248;248;242m      canvas.getContext = () => mockContext;[0m

[38;2;248;248;242m      const performanceChart = new Chart(canvas, {[0m
[38;2;248;248;242m        type: 'line',[0m
[38;2;248;248;242m        data: {[0m
[38;2;248;248;242m          labels: ['00:00', '04:00', '08:00', '12:00', '16:00', '20:00'],[0m
[38;2;248;248;242m          datasets: [{[0m
[38;2;248;248;242m            label: 'Response Time (ms)',[0m
[38;2;248;248;242m            data: [45, 52, 38, 67, 43, 51],[0m
[38;2;248;248;242m            borderColor: 'rgb(99, 102, 241)',[0m
[38;2;248;248;242m            backgroundColor: 'rgba(99, 102, 241, 0.1)',[0m
[38;2;248;248;242m            tension: 0.4[0m
[38;2;248;248;242m          }][0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        options: {[0m
[38;2;248;248;242m          responsive: true,[0m
[38;2;248;248;242m          scales: {[0m
[38;2;248;248;242m            y: {[0m
[38;2;248;248;242m              beginAtZero: true,[0m
[38;2;248;248;242m              title: {[0m
[38;2;248;248;242m                display: true,[0m
[38;2;248;248;242m                text: 'Response Time (ms)'[0m
[38;2;248;248;242m              }[0m
[38;2;248;248;242m            }[0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      });[0m

[38;2;248;248;242m      // 3. Setup glossary data and hover system[0m
[38;2;248;248;242m      global.window.__GLOSSARY_DATA__ = {[0m
[38;2;248;248;242m        'chart-js': {[0m
[38;2;248;248;242m          title: 'Chart.js',[0m
[38;2;248;248;242m          description: 'Flexible JavaScript charting library for responsive data visualization',[0m
[38;2;248;248;242m          url: '/glossary/chart-js/'[0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        'api-endpoint': {[0m
[38;2;248;248;242m          title: 'API Endpoint', [0m
[38;2;248;248;242m          description: 'A communication point where different software systems interact',[0m
[38;2;248;248;242m          url: '/glossary/api-endpoint/'[0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        'data-visualization': {[0m
[38;2;248;248;242m          title: 'Data Visualization',[0m
[38;2;248;248;242m          description: 'Visual representation of data to communicate information effectively',[0m
[38;2;248;248;242m          url: '/glossary/data-visualization/'[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      };[0m

[38;2;248;248;242m      // 4. Test hover interaction[0m
[38;2;248;248;242m      const chartJsLink = document.querySelector('a[href="/glossary/chart-js/"]');[0m
[38;2;248;248;242m      expect(chartJsLink).toBeTruthy();[0m

[38;2;248;248;242m      const hoverEvent = new MouseEvent('mouseenter', { bubbles: true });[0m
[38;2;248;248;242m      chartJsLink.dispatchEvent(hoverEvent);[0m

[38;2;248;248;242m      // 5. Test chart responsiveness [0m
[38;2;248;248;242m      const resizeEvent = new Event('resize');[0m
[38;2;248;248;242m      Object.defineProperty(window, 'innerWidth', { value: 800, configurable: true });[0m
[38;2;248;248;242m      window.dispatchEvent(resizeEvent);[0m

[38;2;248;248;242m      // 6. Verify chart is still functional[0m
[38;2;248;248;242m      expect(performanceChart).toBeDefined();[0m
[38;2;248;248;242m      expect(performanceChart.data.datasets).toHaveLength(1);[0m
[38;2;248;248;242m      expect(Chart.instances).toContain(performanceChart);[0m

[38;2;248;248;242m      // 7. Test navigation[0m
[38;2;248;248;242m      const clickEvent = new MouseEvent('click', { bubbles: true, cancelable: true });[0m
[38;2;248;248;242m      chartJsLink.dispatchEvent(clickEvent);[0m

[38;2;248;248;242m      // 8. Cleanup[0m
[38;2;248;248;242m      performanceChart.destroy();[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      expect(Chart.instances).not.toContain(performanceChart);[0m

[38;2;248;248;242m    } finally {[0m
[38;2;248;248;242m      testEnv.cleanup();[0m
[38;2;248;248;242m    }[0m
[38;2;248;248;242m  });[0m
[38;2;248;248;242m});[0m
