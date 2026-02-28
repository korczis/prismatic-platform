/**
 * Sparkline Hook - Mini line charts for A/B test results
 *
 * Usage:
 * <div phx-hook="Sparkline" id="sparkline-123" data-values="[1,2,3,4,5]"></div>
 */

export const Sparkline = {
  mounted() {
    this.renderSparkline();
  },

  updated() {
    this.renderSparkline();
  },

  renderSparkline() {
    const valuesAttr = this.el.getAttribute('data-values');
    if (!valuesAttr) return;

    try {
      const values = JSON.parse(valuesAttr);
      if (!Array.isArray(values) || values.length === 0) {
        this.renderEmpty();
        return;
      }

      this.renderChart(values);
    } catch (error) {
      console.error('Sparkline: Failed to parse values', error);
      this.renderEmpty();
    }
  },

  renderChart(values) {
    // Clear existing content
    this.el.innerHTML = '';

    const width = this.el.offsetWidth || 96;
    const height = this.el.offsetHeight || 32;
    const padding = 2;

    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('width', width);
    svg.setAttribute('height', height);
    svg.setAttribute('class', 'sparkline-svg');

    // Calculate scales
    const minValue = Math.min(...values);
    const maxValue = Math.max(...values);
    const range = maxValue - minValue || 1;

    const xStep = (width - 2 * padding) / (values.length - 1 || 1);
    const yScale = (height - 2 * padding) / range;

    // Build path
    const points = values.map((value, index) => {
      const x = padding + index * xStep;
      const y = height - padding - (value - minValue) * yScale;
      return `${x},${y}`;
    });

    const pathData = `M ${points.join(' L ')}`;

    // Create line path
    const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    path.setAttribute('d', pathData);
    path.setAttribute('fill', 'none');
    path.setAttribute('stroke', this.getStrokeColor());
    path.setAttribute('stroke-width', '2');
    path.setAttribute('stroke-linecap', 'round');
    path.setAttribute('stroke-linejoin', 'round');

    // Create area fill (optional)
    const areaData = `${pathData} L ${width - padding},${height - padding} L ${padding},${height - padding} Z`;
    const area = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    area.setAttribute('d', areaData);
    area.setAttribute('fill', this.getFillColor());
    area.setAttribute('opacity', '0.2');

    svg.appendChild(area);
    svg.appendChild(path);

    // Add dots for last point
    const lastX = padding + (values.length - 1) * xStep;
    const lastY = height - padding - (values[values.length - 1] - minValue) * yScale;

    const dot = document.createElementNS('http://www.w3.org/2000/svg', 'circle');
    dot.setAttribute('cx', lastX);
    dot.setAttribute('cy', lastY);
    dot.setAttribute('r', '3');
    dot.setAttribute('fill', this.getStrokeColor());

    svg.appendChild(dot);

    this.el.appendChild(svg);
  },

  renderEmpty() {
    this.el.innerHTML = '<div class="text-gray-400 dark:text-gray-600 text-xs">No data</div>';
  },

  getStrokeColor() {
    // Check if dark mode
    if (document.documentElement.classList.contains('dark')) {
      return '#60a5fa'; // blue-400
    }
    return '#3b82f6'; // blue-600
  },

  getFillColor() {
    if (document.documentElement.classList.contains('dark')) {
      return '#60a5fa'; // blue-400
    }
    return '#3b82f6'; // blue-600
  },

  destroyed() {
    // Cleanup if needed
  }
};
