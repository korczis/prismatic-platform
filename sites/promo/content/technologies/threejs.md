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

Three.js is the 3D graphics library used in the Prismatic Platform for creating immersive visualizations of complex data relationships. It leverages WebGL to render hardware-accelerated 3D scenes directly in the browser, enabling the platform to display network topologies, agent interaction graphs, and attack surface maps in an intuitive three-dimensional space.

The Prismatic Platform uses Three.js for its hero animations, 3D network topology views, and interactive agent constellation visualizations. These 3D representations help users understand complex relationships between agents, data sources, and security entities that would be difficult to convey in traditional 2D charts.

Three.js's scene graph architecture and extensive geometry, material, and lighting systems provide the flexibility needed to create both decorative visual elements and functional data exploration interfaces.

## Key Features

- **WebGL Rendering**: Hardware-accelerated 3D graphics in the browser
- **Scene Graph**: Hierarchical object management with cameras and lights
- **Geometries**: Built-in shapes and custom geometry support
- **Materials**: PBR materials, shaders, and post-processing effects
- **Animation**: Keyframe animation system with mixer/clip architecture
- **Controls**: OrbitControls, FlyControls for interactive camera movement

## Platform Integration

Three.js powers the platform's 3D visualizations and hero animations.

```javascript
// Agent constellation visualization
const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(75, width / height, 0.1, 1000);
const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });

// Create agent nodes
agents.forEach(agent => {
    const geometry = new THREE.SphereGeometry(0.5);
    const material = new THREE.MeshPhongMaterial({
        color: getAgentColor(agent.domain)
    });
    const mesh = new THREE.Mesh(geometry, material);
    mesh.position.set(agent.x, agent.y, agent.z);
    scene.add(mesh);
});
```

## Configuration

```html
<!-- Three.js loaded via CDN -->
<script src="https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.min.js"></script>
```

## Related Technologies

- [Chart.js](@/technologies/chartjs.md) - 2D chart visualizations
- [Mermaid.js](@/technologies/mermaidjs.md) - Diagram rendering
- [Alpine.js](@/technologies/alpinejs.md) - UI interaction handling

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - 3D visualizations on dashboards
