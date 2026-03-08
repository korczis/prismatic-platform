// Prismatic Platform p5.js Creative Coding Manager
// L2-Learning Layer: p5.js Integration with MCP + Flowbite LLM Best Practices
// Version: 1.0.0 | 3NL Architecture Compliant
(function() {
    'use strict';

    // p5.js Configuration for Flowbite Dark Theme
    const P5_DEFAULTS = {
        renderer: 'P2D', // or 'WEBGL' for 3D
        background: '#111827', // gray-900
        strokeColor: '#6366f1', // indigo-500
        fillColor: '#8b5cf6', // violet-500
        textColor: '#f9fafb', // gray-50
        frameRate: 60,
        responsive: true
    };

    // Creative Color Palettes (Flowbite Compatible)
    const CREATIVE_PALETTES = {
        prismatic: ['#6366f1', '#8b5cf6', '#ec4899', '#06b6d4', '#10b981'],
        neon: ['#ff0080', '#00ffff', '#ffff00', '#ff8000', '#8000ff'],
        ocean: ['#0066cc', '#0099ff', '#00ccff', '#66ddff', '#99eeff'],
        fire: ['#ff4444', '#ff6600', '#ff9900', '#ffcc00', '#ffff44'],
        nature: ['#228b22', '#32cd32', '#66bb6a', '#81c784', '#a5d6a7']
    };

    // MCP Data Source Integration for Creative Coding
    class MCPCreativeSource {
        constructor() {
            this.cache = new Map();
            this.refreshInterval = 5000; // 5 seconds for dynamic visuals
        }

        async fetchCreativeData(endpoint, params = {}) {
            const cacheKey = `${endpoint}_${JSON.stringify(params)}`;

            // Check cache first
            if (this.cache.has(cacheKey)) {
                const cached = this.cache.get(cacheKey);
                if (Date.now() - cached.timestamp < this.refreshInterval) {
                    return cached.data;
                }
            }

            try {
                // Use PrismaticMCP client for real-time data
                const response = await window.PrismaticMCP.request('creative.data', {
                    endpoint: endpoint,
                    params: params,
                    context: window.PrismaticMCP.getPageContext()
                });

                const data = {
                    data: response.result,
                    timestamp: Date.now()
                };

                this.cache.set(cacheKey, data);
                return data.data;
            } catch (error) {
                console.warn('MCP creative data fetch failed, using fallback:', error);
                return this.getFallbackData(endpoint);
            }
        }

        getFallbackData(endpoint) {
            // Procedural/algorithmic fallback data for creative coding
            const fallbacks = {
                'platform.heartbeat': this.generateHeartbeatData(),
                'network.topology': this.generateNetworkData(),
                'agent.activity': this.generateAgentActivityData(),
                'quality.waves': this.generateQualityWaveData(),
                'performance.particles': this.generatePerformanceParticles()
            };
            return fallbacks[endpoint] || fallbacks['platform.heartbeat'];
        }

        generateHeartbeatData() {
            const time = Date.now() / 1000;
            return {
                frequency: 1.2,
                amplitude: 50,
                phase: time * 0.001,
                noise: Array.from({length: 100}, (_, i) =>
                    Math.sin(time * 0.01 + i * 0.1) * 10 + Math.random() * 5
                )
            };
        }

        generateNetworkData() {
            return {
                nodes: Array.from({length: 50}, (_, i) => ({
                    id: i,
                    x: Math.random() * 800,
                    y: Math.random() * 600,
                    size: Math.random() * 20 + 5,
                    type: ['agent', 'app', 'command'][Math.floor(Math.random() * 3)],
                    connections: Math.floor(Math.random() * 5)
                })),
                edges: Array.from({length: 80}, (_, i) => ({
                    from: Math.floor(Math.random() * 50),
                    to: Math.floor(Math.random() * 50),
                    weight: Math.random()
                }))
            };
        }

        generateAgentActivityData() {
            return Array.from({length: 535}, (_, i) => ({
                id: `agent_${i}`,
                activity: Math.random(),
                x: Math.random() * 800,
                y: Math.random() * 600,
                velocity: {
                    x: (Math.random() - 0.5) * 2,
                    y: (Math.random() - 0.5) * 2
                },
                domain: ['osint', 'quality', 'security', 'development'][Math.floor(Math.random() * 4)]
            }));
        }

        generateQualityWaveData() {
            const time = Date.now() / 1000;
            return {
                waves: Array.from({length: 5}, (_, i) => ({
                    frequency: 0.02 + i * 0.01,
                    amplitude: 30 + i * 10,
                    phase: time * (0.001 + i * 0.0005),
                    color: CREATIVE_PALETTES.prismatic[i]
                }))
            };
        }

        generatePerformanceParticles() {
            return Array.from({length: 200}, (_, i) => ({
                x: Math.random() * 800,
                y: Math.random() * 600,
                vx: (Math.random() - 0.5) * 4,
                vy: (Math.random() - 0.5) * 4,
                life: Math.random() * 100,
                size: Math.random() * 8 + 2,
                performance: Math.random() * 100
            }));
        }
    }

    // p5.js Creative Sketch Manager
    class PrismaticCreativeManager {
        constructor() {
            this.dataSource = new MCPCreativeSource();
            this.sketches = new Map();
            this.autoRefresh = true;
            this.refreshInterval = 5000;
            this.init();
        }

        init() {
            // Auto-discover p5 containers
            this.discoverSketches();

            // Setup auto-refresh for dynamic data
            if (this.autoRefresh) {
                setInterval(() => this.refreshAllSketches(), this.refreshInterval);
            }

            // Listen for MCP events
            if (window.PrismaticMCP) {
                window.PrismaticMCP.stream('creative.update', (event) => {
                    this.handleCreativeUpdate(event);
                });
            }
        }

        discoverSketches() {
            document.querySelectorAll('[data-p5-sketch]').forEach(element => {
                this.createSketch(element);
            });
        }

        async createSketch(element) {
            const sketchType = element.dataset.p5Sketch;
            const dataSource = element.dataset.p5Data || 'platform.heartbeat';
            const options = element.dataset.p5Options;
            const sketchId = element.dataset.p5Id || `sketch_${Date.now()}`;

            try {
                // Fetch initial data
                const data = await this.dataSource.fetchCreativeData(dataSource);
                const config = this.parseOptions(options);

                // Create p5 sketch
                const sketch = this.createP5Sketch(sketchType, data, config);

                // Mount to element
                const p5Instance = new p5(sketch, element);

                this.sketches.set(sketchId, {
                    p5: p5Instance,
                    element: element,
                    dataSource: dataSource,
                    sketchType: sketchType,
                    config: config,
                    lastUpdate: Date.now()
                });

                // Trigger success event
                element.dispatchEvent(new CustomEvent('p5:created', {
                    detail: { sketchId: sketchId, p5: p5Instance }
                }));

            } catch (error) {
                console.error('p5 sketch creation failed:', error);
                this.renderError(element, error);
            }
        }

        createP5Sketch(type, data, config) {
            const sketches = {
                heartbeat: this.createHeartbeatSketch(data, config),
                network: this.createNetworkSketch(data, config),
                particles: this.createParticlesSketch(data, config),
                waves: this.createWavesSketch(data, config),
                agents: this.createAgentsSketch(data, config),
                generative: this.createGenerativeSketch(data, config)
            };

            return sketches[type] || sketches.heartbeat;
        }

        createHeartbeatSketch(data, config) {
            let time = 0;

            return (p) => {
                p.setup = () => {
                    const width = config.width || p._userNode.offsetWidth;
                    const height = config.height || 200;
                    p.createCanvas(width, height);
                    p.background(P5_DEFAULTS.background);
                };

                p.draw = () => {
                    p.background(P5_DEFAULTS.background);
                    p.stroke(P5_DEFAULTS.strokeColor);
                    p.strokeWeight(2);
                    p.noFill();

                    // Draw heartbeat line
                    p.beginShape();
                    for (let i = 0; i < p.width; i++) {
                        const x = i;
                        const baseY = p.height / 2;
                        const heartbeat = Math.sin(time * 0.02 + i * 0.01) * 30;
                        const noise = (data.noise && data.noise[i % data.noise.length]) || 0;
                        const y = baseY + heartbeat + noise;
                        p.vertex(x, y);
                    }
                    p.endShape();

                    time += 1;
                };

                p.windowResized = () => {
                    const width = p._userNode.offsetWidth;
                    p.resizeCanvas(width, 200);
                };
            };
        }

        createNetworkSketch(data, config) {
            return (p) => {
                p.setup = () => {
                    const width = config.width || p._userNode.offsetWidth;
                    const height = config.height || 400;
                    p.createCanvas(width, height);
                };

                p.draw = () => {
                    p.background(P5_DEFAULTS.background);

                    // Draw edges
                    p.stroke(P5_DEFAULTS.strokeColor);
                    p.strokeWeight(1);
                    if (data.edges) {
                        data.edges.forEach(edge => {
                            const fromNode = data.nodes[edge.from];
                            const toNode = data.nodes[edge.to];
                            if (fromNode && toNode) {
                                p.line(fromNode.x, fromNode.y, toNode.x, toNode.y);
                            }
                        });
                    }

                    // Draw nodes
                    if (data.nodes) {
                        data.nodes.forEach(node => {
                            const colors = CREATIVE_PALETTES.prismatic;
                            const colorIndex = ['agent', 'app', 'command'].indexOf(node.type);
                            p.fill(colors[colorIndex] || colors[0]);
                            p.noStroke();
                            p.circle(node.x * (p.width / 800), node.y * (p.height / 600), node.size);
                        });
                    }
                };

                p.windowResized = () => {
                    const width = p._userNode.offsetWidth;
                    p.resizeCanvas(width, 400);
                };
            };
        }

        createParticlesSketch(data, config) {
            return (p) => {
                let particles = [];

                p.setup = () => {
                    const width = config.width || p._userNode.offsetWidth;
                    const height = config.height || 300;
                    p.createCanvas(width, height);

                    // Initialize particles from data
                    if (data.length) {
                        particles = data.map(d => ({
                            x: d.x * (p.width / 800),
                            y: d.y * (p.height / 600),
                            vx: d.vx,
                            vy: d.vy,
                            life: d.life,
                            size: d.size,
                            performance: d.performance
                        }));
                    }
                };

                p.draw = () => {
                    p.background(P5_DEFAULTS.background);

                    particles.forEach((particle, i) => {
                        // Update position
                        particle.x += particle.vx;
                        particle.y += particle.vy;

                        // Wrap around edges
                        if (particle.x > p.width) particle.x = 0;
                        if (particle.x < 0) particle.x = p.width;
                        if (particle.y > p.height) particle.y = 0;
                        if (particle.y < 0) particle.y = p.height;

                        // Performance-based coloring
                        const alpha = p.map(particle.performance, 0, 100, 50, 255);
                        const colorIndex = Math.floor(particle.performance / 20);
                        const color = CREATIVE_PALETTES.prismatic[colorIndex] || CREATIVE_PALETTES.prismatic[0];

                        p.fill(p.color(color + p.hex(alpha, 2)));
                        p.noStroke();
                        p.circle(particle.x, particle.y, particle.size);
                    });
                };

                p.windowResized = () => {
                    const width = p._userNode.offsetWidth;
                    p.resizeCanvas(width, 300);
                };
            };
        }

        createWavesSketch(data, config) {
            let time = 0;

            return (p) => {
                p.setup = () => {
                    const width = config.width || p._userNode.offsetWidth;
                    const height = config.height || 250;
                    p.createCanvas(width, height);
                };

                p.draw = () => {
                    p.background(P5_DEFAULTS.background);

                    if (data.waves) {
                        data.waves.forEach((wave, index) => {
                            p.stroke(wave.color || CREATIVE_PALETTES.prismatic[index]);
                            p.strokeWeight(2);
                            p.noFill();

                            p.beginShape();
                            for (let x = 0; x < p.width; x += 2) {
                                const y = p.height / 2 +
                                    Math.sin(time * wave.frequency + x * 0.01 + wave.phase) * wave.amplitude;
                                p.vertex(x, y);
                            }
                            p.endShape();
                        });
                    }

                    time += 1;
                };

                p.windowResized = () => {
                    const width = p._userNode.offsetWidth;
                    p.resizeCanvas(width, 250);
                };
            };
        }

        createAgentsSketch(data, config) {
            return (p) => {
                p.setup = () => {
                    const width = config.width || p._userNode.offsetWidth;
                    const height = config.height || 400;
                    p.createCanvas(width, height);
                };

                p.draw = () => {
                    p.background(P5_DEFAULTS.background);

                    if (data.length) {
                        data.forEach(agent => {
                            // Update agent position
                            agent.x += agent.velocity.x;
                            agent.y += agent.velocity.y;

                            // Bounce off edges
                            if (agent.x > p.width || agent.x < 0) agent.velocity.x *= -1;
                            if (agent.y > p.height || agent.y < 0) agent.velocity.y *= -1;

                            // Keep in bounds
                            agent.x = p.constrain(agent.x, 0, p.width);
                            agent.y = p.constrain(agent.y, 0, p.height);

                            // Domain-based coloring
                            const domainColors = {
                                osint: CREATIVE_PALETTES.prismatic[0],
                                quality: CREATIVE_PALETTES.prismatic[1],
                                security: CREATIVE_PALETTES.prismatic[2],
                                development: CREATIVE_PALETTES.prismatic[3]
                            };

                            p.fill(domainColors[agent.domain] || CREATIVE_PALETTES.prismatic[4]);
                            p.noStroke();
                            p.circle(agent.x, agent.y, 4 + agent.activity * 6);
                        });
                    }
                };

                p.windowResized = () => {
                    const width = p._userNode.offsetWidth;
                    p.resizeCanvas(width, 400);
                };
            };
        }

        createGenerativeSketch(data, config) {
            let seed = 12345;

            return (p) => {
                p.setup = () => {
                    const width = config.width || p._userNode.offsetWidth;
                    const height = config.height || 350;
                    p.createCanvas(width, height);
                    p.randomSeed(seed);
                };

                p.draw = () => {
                    p.background(P5_DEFAULTS.background);

                    // Generative art based on platform metrics
                    for (let i = 0; i < 100; i++) {
                        const x = p.random(p.width);
                        const y = p.random(p.height);
                        const size = p.random(2, 12);
                        const colorIndex = Math.floor(p.random(CREATIVE_PALETTES.prismatic.length));

                        p.fill(CREATIVE_PALETTES.prismatic[colorIndex]);
                        p.noStroke();
                        p.circle(x, y, size);
                    }

                    // Only redraw on data changes
                    p.noLoop();
                };

                p.windowResized = () => {
                    const width = p._userNode.offsetWidth;
                    p.resizeCanvas(width, 350);
                    p.redraw();
                };
            };
        }

        parseOptions(options) {
            if (!options) return {};
            try {
                return typeof options === 'string' ? JSON.parse(options) : options;
            } catch (e) {
                console.warn('Invalid p5 options:', options);
                return {};
            }
        }

        async refreshSketch(sketchId) {
            const sketchInfo = this.sketches.get(sketchId);
            if (!sketchInfo) return;

            try {
                const newData = await this.dataSource.fetchCreativeData(sketchInfo.dataSource);
                // Update sketch data and redraw
                if (sketchInfo.p5) {
                    sketchInfo.p5.redraw();
                }
                sketchInfo.lastUpdate = Date.now();

                // Trigger refresh event
                sketchInfo.element.dispatchEvent(new CustomEvent('p5:refreshed', {
                    detail: { sketchId: sketchId, data: newData }
                }));

            } catch (error) {
                console.error('p5 sketch refresh failed:', sketchId, error);
            }
        }

        async refreshAllSketches() {
            const promises = Array.from(this.sketches.keys()).map(id => this.refreshSketch(id));
            await Promise.all(promises);
        }

        handleCreativeUpdate(event) {
            if (event.sketchId && this.sketches.has(event.sketchId)) {
                this.refreshSketch(event.sketchId);
            } else if (event.type === 'refresh_all') {
                this.refreshAllSketches();
            }
        }

        renderError(element, error) {
            // Clear element safely
            element.textContent = '';

            const errorDiv = document.createElement('div');
            errorDiv.className = 'flex items-center justify-center h-48 bg-gray-800 border border-gray-700 rounded-lg';

            const contentDiv = document.createElement('div');
            contentDiv.className = 'text-center text-gray-400';

            const title = document.createElement('h3');
            title.className = 'text-lg font-medium text-gray-300 mb-2';
            title.textContent = 'p5.js Sketch Error';

            const desc = document.createElement('p');
            desc.className = 'text-sm';
            desc.textContent = 'Failed to load creative sketch';

            contentDiv.appendChild(title);
            contentDiv.appendChild(desc);
            errorDiv.appendChild(contentDiv);
            element.appendChild(errorDiv);
        }

        // Public API
        getSketch(sketchId) {
            return this.sketches.get(sketchId)?.p5;
        }

        destroySketch(sketchId) {
            const sketchInfo = this.sketches.get(sketchId);
            if (sketchInfo && sketchInfo.p5) {
                sketchInfo.p5.remove();
                this.sketches.delete(sketchId);
            }
        }

        pauseSketch(sketchId) {
            const sketchInfo = this.sketches.get(sketchId);
            if (sketchInfo && sketchInfo.p5) {
                sketchInfo.p5.noLoop();
            }
        }

        resumeSketch(sketchId) {
            const sketchInfo = this.sketches.get(sketchId);
            if (sketchInfo && sketchInfo.p5) {
                sketchInfo.p5.loop();
            }
        }
    }

    // Initialize when p5.js is available
    function initializeCreativeManager() {
        if (typeof p5 !== 'undefined') {
            window.PrismaticCreative = new PrismaticCreativeManager();

            // Trigger ready event
            document.dispatchEvent(new CustomEvent('creative:ready'));
            console.log('🎨 Prismatic Creative Manager initialized');
        } else {
            setTimeout(initializeCreativeManager, 100);
        }
    }

    // Auto-initialize on DOM ready
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', initializeCreativeManager);
    } else {
        initializeCreativeManager();
    }

})();