+++
title = "Three.js"
weight = 24
[extra]
category = "frontend"
description = "JavaScript library for creating and displaying 3D graphics in the browser using WebGL"
url = "https://threejs.org"
version = "0.160+"
icon = "threejs"
color = "gray"
+++

## Overview

Three.js is the 3D graphics library used in the Prismatic Platform for creating immersive visualizations of complex data relationships. It leverages WebGL to render hardware-accelerated 3D scenes directly in the browser, enabling the platform to display network topologies, agent interaction graphs, and [attack surface](@/glossary/attack-surface.md) maps in an intuitive three-dimensional space.

The Prismatic Platform uses Three.js for its hero animations on the promotional site, 3D network topology views in the [Perimeter EASM](@/apps/prismatic-perimeter.md) dashboard, and interactive agent constellation visualizations where each of the platform's 404 agents is represented as a node in a force-directed 3D graph. These 3D representations help users understand complex relationships between agents, data sources, and security entities that would be difficult to convey in traditional 2D charts.

Three.js's scene graph architecture and extensive geometry, material, and lighting systems provide the flexibility needed to create both decorative visual elements (the animated particle background on the landing page) and functional data exploration interfaces (the rotatable, zoomable intelligence graph).

## Key Features

- **WebGL Rendering**: Hardware-accelerated 3D graphics in the browser with fallback detection
- **Scene Graph**: Hierarchical object management with cameras, lights, and nested groups
- **Geometries**: Built-in shapes (sphere, box, torus) and custom BufferGeometry for efficient data visualization
- **Materials**: PBR materials, custom shaders, and post-processing effects for polished visuals
- **Animation**: Keyframe animation system with mixer/clip architecture for smooth transitions
- **Controls**: OrbitControls for interactive camera rotation, zoom, and pan
- **Performance**: Instanced rendering for thousands of identical objects (agent nodes) without per-object draw calls

## Platform Integration

Three.js powers the platform's 3D visualizations. Agent constellation views use force-directed layout to position nodes and render connecting edges.

```javascript
// Agent constellation visualization with force-directed layout
const scene = new THREE.Scene();
scene.background = new THREE.Color(0x0a0a0f);
const camera = new THREE.PerspectiveCamera(75, width / height, 0.1, 1000);
const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
renderer.setPixelRatio(window.devicePixelRatio);

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.dampingFactor = 0.05;

// Domain color mapping
const domainColors = {
    security: 0x3b82f6,
    intelligence: 0x8b5cf6,
    infrastructure: 0x22c55e,
    analysis: 0xeab308,
    defense: 0xef4444
};

// Create agent nodes using instanced mesh for performance
const nodeGeometry = new THREE.SphereGeometry(0.3, 16, 16);
const instancedMesh = new THREE.InstancedMesh(
    nodeGeometry,
    new THREE.MeshPhongMaterial({ shininess: 80 }),
    agents.length
);

const matrix = new THREE.Matrix4();
const color = new THREE.Color();

agents.forEach((agent, i) => {
    matrix.setPosition(agent.x, agent.y, agent.z);
    instancedMesh.setMatrixAt(i, matrix);
    color.setHex(domainColors[agent.domain] || 0x6b7280);
    instancedMesh.setColorAt(i, color);
});
scene.add(instancedMesh);

// Render connection edges between related agents
const edgeMaterial = new THREE.LineBasicMaterial({
    color: 0x374151, transparent: true, opacity: 0.3
});
connections.forEach(([from, to]) => {
    const geometry = new THREE.BufferGeometry().setFromPoints([
        new THREE.Vector3(from.x, from.y, from.z),
        new THREE.Vector3(to.x, to.y, to.z)
    ]);
    scene.add(new THREE.Line(geometry, edgeMaterial));
});
```

The promotional site uses a particle animation on the landing page that responds to mouse movement, creating an atmospheric background effect.

## Configuration

```html
<!-- Three.js loaded via CDN with OrbitControls -->
<script src="https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.min.js"></script>
<script src="https://cdn.jsdelivr.net/npm/three@0.160.0/examples/js/controls/OrbitControls.js">
</script>
```

For [LiveView](@/glossary/liveview.md) integration, Three.js scenes are managed through [Phoenix](@/glossary/phoenix.md) hooks that handle initialization, data updates, and cleanup:

```javascript
Hooks.AgentConstellation = {
    mounted() {
        this.initScene();
        this.handleEvent("agents_updated", ({agents}) => {
            this.updateNodes(agents);
        });
    },
    destroyed() {
        this.renderer.dispose();
        cancelAnimationFrame(this.animationId);
    }
};
```

## Best Practices

- **Use InstancedMesh for many similar objects** -- rendering 404 agent nodes individually would be far too slow; instanced rendering batches them into a single draw call
- **Dispose resources in `destroyed` hooks** -- Three.js geometries, materials, and textures must be explicitly disposed to prevent WebGL memory leaks
- **Enable damping on OrbitControls** -- damped controls feel more natural and prevent disorienting sudden camera jumps
- **Detect WebGL support** -- fall back to a 2D [Chart.js](@/technologies/chartjs.md) visualization on devices without WebGL
- **Keep polygon counts low** -- use `SphereGeometry(0.3, 16, 16)` not `(0.3, 64, 64)` for data nodes that do not need high detail

## Related Technologies

- [Chart.js](@/technologies/chartjs.md) - 2D chart visualizations and fallback for non-WebGL devices
- [Mermaid.js](@/technologies/mermaidjs.md) - 2D diagram rendering for documentation
- [Alpine.js](@/technologies/alpinejs.md) - UI interaction handling alongside 3D scenes
- [KuzuDB](@/technologies/kuzudb.md) - Graph data source for entity relationship visualization

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - 3D visualizations on LiveView dashboards
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Attack surface topology visualization
