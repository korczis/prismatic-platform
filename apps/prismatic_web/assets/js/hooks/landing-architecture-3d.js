// Landing architecture diagram — Three.js animated pipeline.
// 8 stage nodes in two rows (Input/Context/Agents/Orchestration →
// Validation/Decision/Audit/Calibration), connected by edges with
// pulse-particles flowing along them. Mouse-orbit + auto-rotate.
// Mirrors the LandingHero3D dynamic-import + reduced-motion guards
// so SES lockdown / accessibility flags degrade gracefully.
export const LandingArchitecture3D = {
  mounted() {
    this.destroyed_ = false;
    this.reduceMotion =
      window.matchMedia &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    import('three')
      .then((THREE) => {
        if (this.destroyed_) return;
        this.initScene(THREE);
      })
      .catch(() => {
        this.el.setAttribute('data-three', 'unavailable');
      });
  },

  destroyed() {
    this.destroyed_ = true;
    if (this.raf) cancelAnimationFrame(this.raf);
    if (this.renderer) {
      this.renderer.dispose();
      if (this.renderer.domElement?.parentNode) {
        this.renderer.domElement.parentNode.removeChild(this.renderer.domElement);
      }
    }
    if (this.resizeHandler) window.removeEventListener('resize', this.resizeHandler);
  },

  initScene(THREE) {
    const container = this.el;
    const width = container.clientWidth || 900;
    const height = container.clientHeight || 360;

    const stages = [
      // Top row — input/processing flow
      { x: -3, y: 1.0, z: 0, label: 'INPUT', color: 0xffffff, accent: false },
      { x: -1, y: 1.0, z: 0, label: 'CONTEXT', color: 0xffffff, accent: false },
      { x: 1, y: 1.0, z: 0, label: 'AGENTS', color: 0xffffff, accent: false },
      { x: 3, y: 1.0, z: 0, label: 'ORCHESTRATION', color: 0xffffff, accent: false },
      // Bottom row — decision/audit flow
      { x: -3, y: -1.0, z: 0, label: 'VALIDATION', color: 0xffffff, accent: false },
      { x: -1, y: -1.0, z: 0, label: 'DECISION', color: 0xffffff, accent: false },
      { x: 1, y: -1.0, z: 0, label: 'AUDIT', color: 0xffffff, accent: false },
      { x: 3, y: -1.0, z: 0, label: 'CALIBRATION', color: 0xdc2626, accent: true },
    ];

    // Edges — top row L→R, descend to bottom row, bottom row L→R
    const edges = [
      [0, 1], [1, 2], [2, 3],
      [3, 7],
      [4, 5], [5, 6], [6, 7],
      [3, 4],
    ];

    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(45, width / height, 0.1, 100);
    camera.position.set(0, 0, 8.5);

    const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    renderer.setSize(width, height);
    renderer.setClearColor(0x000000, 0);
    container.appendChild(renderer.domElement);
    renderer.domElement.style.display = 'block';
    renderer.domElement.style.width = '100%';
    renderer.domElement.style.height = '100%';

    // Build node spheres
    const nodeMeshes = stages.map((s) => {
      const geo = new THREE.IcosahedronGeometry(0.32, 0);
      const mat = new THREE.MeshBasicMaterial({
        color: s.accent ? 0xdc2626 : 0xffffff,
        wireframe: true,
        transparent: true,
        opacity: s.accent ? 0.95 : 0.55,
      });
      const m = new THREE.Mesh(geo, mat);
      m.position.set(s.x, s.y, s.z);
      m.userData = { stage: s };
      scene.add(m);

      // Halo
      const haloGeo = new THREE.RingGeometry(0.42, 0.5, 24);
      const haloMat = new THREE.MeshBasicMaterial({
        color: s.accent ? 0xdc2626 : 0x666666,
        transparent: true,
        opacity: 0.25,
        side: THREE.DoubleSide,
      });
      const halo = new THREE.Mesh(haloGeo, haloMat);
      halo.position.set(s.x, s.y, s.z - 0.05);
      scene.add(halo);

      return m;
    });

    // Build edge lines
    const edgeMaterial = new THREE.LineBasicMaterial({
      color: 0xffffff,
      transparent: true,
      opacity: 0.18,
    });
    const edgeLines = edges.map(([a, b]) => {
      const pa = stages[a];
      const pb = stages[b];
      const geo = new THREE.BufferGeometry().setFromPoints([
        new THREE.Vector3(pa.x, pa.y, pa.z),
        new THREE.Vector3(pb.x, pb.y, pb.z),
      ]);
      const line = new THREE.Line(geo, edgeMaterial);
      scene.add(line);
      return { line, from: pa, to: pb };
    });

    // Particles flowing along edges
    const particleGeo = new THREE.SphereGeometry(0.06, 8, 8);
    const particles = [];
    const spawnParticle = () => {
      const edge = edgeLines[Math.floor(Math.random() * edgeLines.length)];
      const isContradiction = Math.random() < 0.15;
      const mat = new THREE.MeshBasicMaterial({
        color: isContradiction ? 0xdc2626 : 0xffffff,
        transparent: true,
        opacity: 0.85,
      });
      const m = new THREE.Mesh(particleGeo, mat);
      scene.add(m);
      particles.push({
        mesh: m,
        edge,
        t: 0,
        speed: 0.005 + Math.random() * 0.01,
      });
    };
    for (let i = 0; i < 14; i++) spawnParticle();

    // Sprite-based labels (stage names)
    const makeLabel = (text, color) => {
      const canvas = document.createElement('canvas');
      canvas.width = 256;
      canvas.height = 64;
      const ctx = canvas.getContext('2d');
      ctx.fillStyle = color;
      ctx.font = 'bold 22px Inter, system-ui, sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(text, 128, 32);
      const tex = new THREE.CanvasTexture(canvas);
      tex.minFilter = THREE.LinearFilter;
      const mat = new THREE.SpriteMaterial({ map: tex, transparent: true });
      const sprite = new THREE.Sprite(mat);
      sprite.scale.set(2.0, 0.5, 1);
      return sprite;
    };
    stages.forEach((s) => {
      const label = makeLabel(s.label, s.accent ? '#dc2626' : '#cccccc');
      label.position.set(s.x, s.y - 0.62, s.z);
      scene.add(label);
    });

    // Mouse orbit (subtle)
    this.mouse = { x: 0, y: 0 };
    this.onMouse = (e) => {
      const rect = container.getBoundingClientRect();
      const cx = rect.left + rect.width / 2;
      const cy = rect.top + rect.height / 2;
      this.mouse.x = (e.clientX - cx) / rect.width;
      this.mouse.y = (e.clientY - cy) / rect.height;
    };
    container.addEventListener('mousemove', this.onMouse, { passive: true });

    this.resizeHandler = () => {
      const w = container.clientWidth || 900;
      const h = container.clientHeight || 360;
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
      renderer.setSize(w, h);
    };
    window.addEventListener('resize', this.resizeHandler);

    this.renderer = renderer;
    const reduceMotion = this.reduceMotion;
    const clock = new THREE.Clock();

    const tick = () => {
      if (this.destroyed_) return;
      const t = clock.getElapsedTime();

      // Auto-rotate scene gently (paused under reduce-motion)
      const rotationSpeed = reduceMotion ? 0 : 0.08;
      scene.rotation.y = Math.sin(t * 0.3) * 0.15 + this.mouse.x * 0.5;
      scene.rotation.x = Math.cos(t * 0.2) * 0.05 + this.mouse.y * 0.3;

      // Pulse nodes
      nodeMeshes.forEach((m, i) => {
        m.rotation.x = t * 0.4 + i;
        m.rotation.y = t * 0.5 + i;
        const pulse = 1 + 0.08 * Math.sin(t * 2 + i);
        m.scale.setScalar(pulse);
      });

      // Advance particles
      if (!reduceMotion) {
        for (let i = particles.length - 1; i >= 0; i--) {
          const p = particles[i];
          p.t += p.speed;
          if (p.t >= 1) {
            scene.remove(p.mesh);
            p.mesh.geometry.dispose();
            p.mesh.material.dispose();
            particles.splice(i, 1);
            continue;
          }
          const a = p.edge.from;
          const b = p.edge.to;
          p.mesh.position.set(
            a.x + (b.x - a.x) * p.t,
            a.y + (b.y - a.y) * p.t,
            a.z + (b.z - a.z) * p.t
          );
        }
        if (particles.length < 18 && Math.random() < 0.08) spawnParticle();
      }

      renderer.render(scene, camera);
      this.raf = requestAnimationFrame(tick);
    };
    tick();
  },
};

export default LandingArchitecture3D;
