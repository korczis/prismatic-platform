// Landing hero 3D background — Three.js particle mesh + icosahedron.
// Dynamic import with MetaMask/SES lockdown fallback (mirrors D3 pattern in app.js).
// If Three.js fails to load (rare, but possible under browser-extension SES
// lockdown), the hook silently no-ops and the static hero remains intact.
export const LandingHero3D = {
  mounted() {
    this.destroyed_ = false;
    this.reduceMotion =
      window.matchMedia &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    if (this.reduceMotion) {
      this.el.setAttribute('data-motion', 'reduced');
      return;
    }

    import('three')
      .then((THREE) => {
        if (this.destroyed_) return;
        this.initScene(THREE);
      })
      .catch(() => {
        // Three.js unavailable — keep static gradient, flag for analytics.
        this.el.setAttribute('data-three', 'unavailable');
      });
  },

  destroyed() {
    this.destroyed_ = true;
    if (this.raf) cancelAnimationFrame(this.raf);
    if (this.renderer) {
      this.renderer.dispose();
      if (this.renderer.domElement && this.renderer.domElement.parentNode) {
        this.renderer.domElement.parentNode.removeChild(this.renderer.domElement);
      }
    }
    if (this.resizeHandler) {
      window.removeEventListener('resize', this.resizeHandler);
    }
  },

  initScene(THREE) {
    const container = this.el;
    const width = container.clientWidth || window.innerWidth;
    const height = container.clientHeight || 420;

    const scene = new THREE.Scene();
    scene.background = null;

    const camera = new THREE.PerspectiveCamera(55, width / height, 0.1, 100);
    camera.position.z = 6;

    const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    renderer.setSize(width, height);
    renderer.setClearColor(0x000000, 0);
    container.appendChild(renderer.domElement);
    renderer.domElement.style.display = 'block';
    renderer.domElement.style.width = '100%';
    renderer.domElement.style.height = '100%';
    renderer.domElement.style.pointerEvents = 'none';

    // Icosahedron wireframe — the "decision core"
    const geom = new THREE.IcosahedronGeometry(1.8, 1);
    const coreMat = new THREE.MeshBasicMaterial({
      color: 0xdc2626,
      wireframe: true,
      transparent: true,
      opacity: 0.55,
    });
    const core = new THREE.Mesh(geom, coreMat);
    scene.add(core);

    // Inner white shell
    const shellMat = new THREE.MeshBasicMaterial({
      color: 0xffffff,
      wireframe: true,
      transparent: true,
      opacity: 0.12,
    });
    const shell = new THREE.Mesh(new THREE.IcosahedronGeometry(2.6, 0), shellMat);
    scene.add(shell);

    // Particle field — evidence points orbiting the core
    const particleCount = 420;
    const positions = new Float32Array(particleCount * 3);
    for (let i = 0; i < particleCount; i++) {
      const r = 3 + Math.random() * 3.5;
      const theta = Math.random() * Math.PI * 2;
      const phi = Math.acos(2 * Math.random() - 1);
      positions[i * 3] = r * Math.sin(phi) * Math.cos(theta);
      positions[i * 3 + 1] = r * Math.sin(phi) * Math.sin(theta);
      positions[i * 3 + 2] = r * Math.cos(phi);
    }
    const particleGeom = new THREE.BufferGeometry();
    particleGeom.setAttribute('position', new THREE.BufferAttribute(positions, 3));
    const particleMat = new THREE.PointsMaterial({
      color: 0xffffff,
      size: 0.025,
      transparent: true,
      opacity: 0.65,
      sizeAttenuation: true,
    });
    const particles = new THREE.Points(particleGeom, particleMat);
    scene.add(particles);

    // Mouse-parallax
    this.mouse = { x: 0, y: 0 };
    this.onMouse = (e) => {
      this.mouse.x = (e.clientX / window.innerWidth) * 2 - 1;
      this.mouse.y = -(e.clientY / window.innerHeight) * 2 + 1;
    };
    window.addEventListener('mousemove', this.onMouse, { passive: true });

    this.resizeHandler = () => {
      const w = container.clientWidth || window.innerWidth;
      const h = container.clientHeight || 420;
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
      renderer.setSize(w, h);
    };
    window.addEventListener('resize', this.resizeHandler);

    this.renderer = renderer;
    this.camera = camera;

    const clock = new THREE.Clock();
    const tick = () => {
      if (this.destroyed_) return;
      const t = clock.getElapsedTime();
      core.rotation.x = t * 0.18;
      core.rotation.y = t * 0.24;
      shell.rotation.x = -t * 0.08;
      shell.rotation.y = -t * 0.12;
      particles.rotation.y = t * 0.04;
      particles.rotation.x = t * 0.02;

      camera.position.x += (this.mouse.x * 0.8 - camera.position.x) * 0.04;
      camera.position.y += (this.mouse.y * 0.6 - camera.position.y) * 0.04;
      camera.lookAt(scene.position);

      renderer.render(scene, camera);
      this.raf = requestAnimationFrame(tick);
    };
    tick();
  },
};

export default LandingHero3D;
