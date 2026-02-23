// Enterprise Landing Page Hooks
// LiveView hooks for risk gauge and counter animations

const RiskGauge = {
  mounted() {
    this.animateRiskGauge();
  },

  animateRiskGauge() {
    const scoreElement = document.getElementById('risk-score');
    const gradeElement = document.getElementById('risk-grade');
    const targetScore = 847;

    // Animate main score counter
    let currentScore = 0;
    const scoreStep = () => {
      if (currentScore <= targetScore) {
        scoreElement.textContent = currentScore;
        currentScore += 7;
        requestAnimationFrame(scoreStep);
      } else {
        scoreElement.textContent = targetScore;
      }
    };

    setTimeout(scoreStep, 400);

    // Animate dimension bars
    const dimensions = [
      { target: 92 }, { target: 88 }, { target: 95 }, { target: 78 },
      { target: 84 }, { target: 91 }, { target: 86 }, { target: 94 }
    ];

    dimensions.forEach((dim, index) => {
      setTimeout(() => {
        const bar = document.getElementById(`dimension-bar-${index}`);
        const value = document.getElementById(`dimension-value-${index}`);
        if (bar && value) {
          bar.style.width = `${dim.target}%`;
          value.textContent = dim.target;
        }
      }, 600 + index * 100);
    });
  }
};

const CounterAnimation = {
  mounted() {
    this.startIntersectionObserver();
  },

  startIntersectionObserver() {
    const observer = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          this.animateCounters();
          observer.unobserve(entry.target);
        }
      });
    }, { threshold: 0.5 });

    observer.observe(this.el);
  },

  animateCounters() {
    this.animateCounter('counter-sources', 127, 40);
    this.animateCounter('counter-signals', 850, 30, (val) => `${val}K+`);
    this.animateCounter('counter-latency', 250, 35, (val) => `<${val}ms`);
  },

  animateCounter(elementId, target, duration, formatter = null) {
    const element = document.getElementById(elementId);
    if (!element) return;

    let current = 0;
    const step = target / duration;
    const timer = setInterval(() => {
      current += step;
      if (current >= target) {
        const finalValue = formatter ? formatter(target) : target;
        element.textContent = finalValue;
        clearInterval(timer);
      } else {
        const currentValue = formatter ? formatter(Math.floor(current)) : Math.floor(current);
        element.textContent = currentValue;
      }
    }, 16);
  }
};

export { RiskGauge, CounterAnimation };