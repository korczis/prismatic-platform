// Landing platform-graph — D3 force-directed render of the real
// umbrella dependency graph emitted by
// `PrismaticWeb.Landing.ArchitectureGraph.build/0`.
//
// Replaces the hardcoded 8-stage Three.js pipeline that was here
// before, which the eng team rightly called out as aspirational.
// Every circle drawn here is a real OTP application; every line is
// a real `apps/*/mix.exs` dependency. Hover highlights neighbours,
// drag pins a node, scroll wheel zooms.
//
// Dynamic-imports d3 so SES lockdown / extension blocks degrade
// gracefully (we fall back to leaving the container visually inert
// — the surrounding category cards still render the noscript pre).

export const LandingPlatformGraph = {
  mounted() {
    this.destroyed_ = false;

    const raw = this.el.dataset.graph;
    if (!raw) return;

    let graph;
    try {
      graph = JSON.parse(raw);
    } catch {
      return;
    }
    if (!graph?.nodes?.length) return;

    this.reduceMotion =
      window.matchMedia &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    import('d3')
      .then((d3) => {
        if (this.destroyed_) return;
        this.render(d3, graph);
      })
      .catch(() => {
        this.el.setAttribute('data-d3', 'unavailable');
      });
  },

  destroyed() {
    this.destroyed_ = true;
    if (this.simulation) this.simulation.stop();
    if (this.resizeHandler) window.removeEventListener('resize', this.resizeHandler);
  },

  render(d3, graph) {
    const container = this.el;
    const width = container.clientWidth || 900;
    const height = container.clientHeight || 480;

    // SVG canvas — use viewBox so the graph scales cleanly on resize
    const svg = d3
      .select(container)
      .append('svg')
      .attr('width', '100%')
      .attr('height', '100%')
      .attr('viewBox', `0 0 ${width} ${height}`)
      .attr('preserveAspectRatio', 'xMidYMid meet')
      .style('display', 'block');

    // Defs: gradient for edges + glow filter for hovered nodes
    const defs = svg.append('defs');

    const edgeGrad = defs
      .append('linearGradient')
      .attr('id', 'edgeGradient')
      .attr('gradientUnits', 'userSpaceOnUse');
    edgeGrad.append('stop').attr('offset', '0%').attr('stop-color', '#6366f1').attr('stop-opacity', 0.05);
    edgeGrad.append('stop').attr('offset', '50%').attr('stop-color', '#a5b4fc').attr('stop-opacity', 0.35);
    edgeGrad.append('stop').attr('offset', '100%').attr('stop-color', '#6366f1').attr('stop-opacity', 0.05);

    const glow = defs
      .append('filter')
      .attr('id', 'nodeGlow')
      .attr('x', '-50%')
      .attr('y', '-50%')
      .attr('width', '200%')
      .attr('height', '200%');
    glow.append('feGaussianBlur').attr('stdDeviation', 4).attr('result', 'coloredBlur');
    const merge = glow.append('feMerge');
    merge.append('feMergeNode').attr('in', 'coloredBlur');
    merge.append('feMergeNode').attr('in', 'SourceGraphic');

    // Zoomable root group
    const root = svg.append('g').attr('class', 'arch-root');

    svg.call(
      d3
        .zoom()
        .scaleExtent([0.3, 3])
        .on('zoom', (event) => root.attr('transform', event.transform))
    );

    // Size scale — driven by node degree (in+out edges). The most
    // depended-on apps anchor the layout; isolated apps stay small.
    const degreeExtent = d3.extent(graph.nodes, (n) => Math.max(1, n.size || 1));
    const sizeScale = d3
      .scalePow()
      .exponent(0.5)
      .domain([Math.max(1, degreeExtent[0] || 1), Math.max(2, degreeExtent[1] || 2)])
      .range([4.5, 22]);

    // Mutable node copies (D3 force mutates x/y/vx/vy in place)
    const nodes = graph.nodes.map((n) => ({ ...n, radius: sizeScale(Math.max(1, n.size || 1)) }));
    const nodeById = new Map(nodes.map((n) => [n.id, n]));
    const links = graph.edges
      .filter((e) => nodeById.has(e.source) && nodeById.has(e.target))
      .map((e) => ({ source: nodeById.get(e.source), target: nodeById.get(e.target) }));

    // Build adjacency for hover highlighting
    const neighbours = new Map();
    nodes.forEach((n) => neighbours.set(n.id, new Set([n.id])));
    links.forEach((l) => {
      neighbours.get(l.source.id).add(l.target.id);
      neighbours.get(l.target.id).add(l.source.id);
    });

    // Edges (lines)
    const linkSel = root
      .append('g')
      .attr('class', 'arch-edges')
      .attr('stroke', 'url(#edgeGradient)')
      .attr('stroke-width', 0.7)
      .selectAll('line')
      .data(links)
      .join('line');

    // Nodes (circles + labels grouped)
    const nodeSel = root
      .append('g')
      .attr('class', 'arch-nodes')
      .selectAll('g')
      .data(nodes)
      .join('g')
      .attr('class', 'arch-node')
      .style('cursor', 'grab');

    nodeSel
      .append('circle')
      .attr('r', (d) => d.radius)
      .attr('fill', (d) => d.color)
      .attr('fill-opacity', 0.85)
      .attr('stroke', (d) => d.color)
      .attr('stroke-opacity', 0.6)
      .attr('stroke-width', 1.5);

    nodeSel
      .append('text')
      .attr('class', 'arch-node-label')
      .attr('x', (d) => d.radius + 4)
      .attr('y', 3)
      .attr('font-family', 'Inter, system-ui, sans-serif')
      .attr('font-size', (d) => (d.radius >= 9 ? '10px' : '9px'))
      .attr('font-weight', '500')
      .attr('fill', '#9ca3af')
      .attr('pointer-events', 'none')
      .text((d) => d.label);

    nodeSel.append('title').text((d) => `${d.id}\nDegree: ${d.size} (in + out edges)\nCategory: ${d.category}`);

    // Hover: dim non-neighbours, accent the focused subgraph
    const focusOnNode = (focusId) => {
      const focusSet = focusId ? neighbours.get(focusId) : null;
      nodeSel
        .select('circle')
        .attr('fill-opacity', (d) =>
          !focusSet ? 0.85 : focusSet.has(d.id) ? 1 : 0.18
        )
        .attr('filter', (d) => (focusSet && focusSet.has(d.id) ? 'url(#nodeGlow)' : null));
      nodeSel
        .select('text')
        .attr('fill', (d) => {
          if (!focusSet) return '#9ca3af';
          if (d.id === focusId) return '#ffffff';
          return focusSet.has(d.id) ? '#e5e7eb' : '#3f3f46';
        });
      linkSel
        .attr('stroke-opacity', (l) =>
          !focusSet ? 0.45 : focusSet.has(l.source.id) && focusSet.has(l.target.id) ? 0.95 : 0.05
        )
        .attr('stroke-width', (l) =>
          focusSet && focusSet.has(l.source.id) && focusSet.has(l.target.id) ? 1.3 : 0.7
        );
    };

    nodeSel
      .on('mouseenter', (_event, d) => focusOnNode(d.id))
      .on('mouseleave', () => focusOnNode(null));

    // Drag (pin until dragged again)
    nodeSel.call(
      d3
        .drag()
        .on('start', (event, d) => {
          if (!event.active) this.simulation.alphaTarget(0.3).restart();
          d.fx = d.x;
          d.fy = d.y;
        })
        .on('drag', (event, d) => {
          d.fx = event.x;
          d.fy = event.y;
        })
        .on('end', (event, d) => {
          if (!event.active) this.simulation.alphaTarget(0);
          // Pin in place — release with double-click below
          d.fx = event.x;
          d.fy = event.y;
        })
    );

    nodeSel.on('dblclick', (_event, d) => {
      d.fx = null;
      d.fy = null;
      this.simulation.alpha(0.4).restart();
    });

    // Category legend interactivity (buttons live in HEEx outside SVG)
    const legendButtons = document.querySelectorAll('.arch-legend-btn');
    legendButtons.forEach((btn) => {
      btn.addEventListener('mouseenter', () => {
        const cat = btn.dataset.category;
        nodeSel
          .select('circle')
          .attr('fill-opacity', (d) => (d.category === cat ? 1 : 0.15))
          .attr('filter', (d) => (d.category === cat ? 'url(#nodeGlow)' : null));
        linkSel.attr('stroke-opacity', (l) =>
          l.source.category === cat || l.target.category === cat ? 0.85 : 0.05
        );
      });
      btn.addEventListener('mouseleave', () => focusOnNode(null));
    });

    // Force simulation
    const simulation = d3
      .forceSimulation(nodes)
      .force(
        'link',
        d3
          .forceLink(links)
          .id((d) => d.id)
          .distance(50)
          .strength(0.5)
      )
      .force('charge', d3.forceManyBody().strength(-110))
      .force('center', d3.forceCenter(width / 2, height / 2))
      .force(
        'collide',
        d3.forceCollide().radius((d) => d.radius + 4)
      )
      .force('x', d3.forceX(width / 2).strength(0.04))
      .force('y', d3.forceY(height / 2).strength(0.06));

    if (this.reduceMotion) {
      simulation.alphaDecay(0.3); // settle fast, then sit still
    }

    simulation.on('tick', () => {
      linkSel
        .attr('x1', (l) => l.source.x)
        .attr('y1', (l) => l.source.y)
        .attr('x2', (l) => l.target.x)
        .attr('y2', (l) => l.target.y);
      nodeSel.attr('transform', (d) => `translate(${d.x},${d.y})`);
    });

    this.simulation = simulation;

    // Responsive resize: update viewBox + recenter force
    this.resizeHandler = () => {
      const w = container.clientWidth || width;
      const h = container.clientHeight || height;
      svg.attr('viewBox', `0 0 ${w} ${h}`);
      simulation.force('center', d3.forceCenter(w / 2, h / 2));
      simulation.alpha(0.3).restart();
    };
    window.addEventListener('resize', this.resizeHandler);
  },
};

export default LandingPlatformGraph;
