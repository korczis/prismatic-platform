// Professional Hero Carousel with smooth animations and mobile support
export const HeroCarousel = {
  mounted() {
    this.currentIndex = 0;
    this.isTransitioning = false;
    this.autoAdvanceTimer = null;
    this.touchStartX = 0;
    this.touchEndX = 0;

    this.initializeCarousel();
    this.bindEvents();
    this.startAutoAdvance();
  },

  initializeCarousel() {
    // Get all carousel items by looking for the slides in the carousel
    this.carouselItems = this.el.querySelectorAll('.absolute.inset-0');
    this.indicators = this.el.querySelectorAll('[phx-value-index]');

    // Set initial state
    this.showSlide(0);
  },

  bindEvents() {
    // Touch/swipe support for mobile
    this.el.addEventListener('touchstart', (e) => {
      this.touchStartX = e.changedTouches[0].screenX;
    });

    this.el.addEventListener('touchend', (e) => {
      this.touchEndX = e.changedTouches[0].screenX;
      this.handleSwipe();
    });

    // Keyboard navigation
    document.addEventListener('keydown', (e) => {
      if (this.el.contains(document.activeElement)) {
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          this.previousSlide();
        } else if (e.key === 'ArrowRight') {
          e.preventDefault();
          this.nextSlide();
        }
      }
    });

    // Pause auto-advance on hover
    this.el.addEventListener('mouseenter', () => this.pauseAutoAdvance());
    this.el.addEventListener('mouseleave', () => this.resumeAutoAdvance());

    // Listen for LiveView events
    this.handleEvent('carousel_advance', ({ index }) => {
      this.showSlide(index);
    });
  },

  showSlide(index) {
    if (this.isTransitioning || !this.carouselItems.length) {
      return;
    }

    this.isTransitioning = true;
    const totalSlides = this.carouselItems.length;

    // Normalize index
    if (index >= totalSlides) {
      index = 0;
    }
    if (index < 0) {
      index = totalSlides - 1;
    }

    // Update all slides visibility and animations
    this.carouselItems.forEach((slide, i) => {
      if (!slide) {
        return;
      }
      if (i === index) {
        // Show current slide
        slide.classList.remove('opacity-0', 'translate-x-full');
        slide.classList.add('opacity-100', 'translate-x-0');
      } else {
        // Hide other slides
        slide.classList.remove('opacity-100', 'translate-x-0');
        slide.classList.add('opacity-0', 'translate-x-full');
      }
    });

    // Update indicators
    this.updateIndicators(index);

    this.currentIndex = index;

    // Reset transition flag
    setTimeout(() => {
      this.isTransitioning = false;
    }, 1000);
  },

  updateIndicators(activeIndex) {
    this.indicators.forEach((indicator, index) => {
      if (!indicator) {
        return;
      }
      if (index === activeIndex) {
        indicator.classList.add('bg-white', 'scale-125');
        indicator.classList.remove('bg-white/50');
      } else {
        indicator.classList.add('bg-white/50');
        indicator.classList.remove('bg-white', 'scale-125');
      }
    });
  },

  nextSlide() {
    this.showSlide(this.currentIndex + 1);
    this.resetAutoAdvance();
  },

  previousSlide() {
    this.showSlide(this.currentIndex - 1);
    this.resetAutoAdvance();
  },

  handleSwipe() {
    const swipeThreshold = 50;
    const swipeDistance = this.touchEndX - this.touchStartX;

    if (Math.abs(swipeDistance) > swipeThreshold) {
      if (swipeDistance > 0) {
        this.previousSlide();
      } else {
        this.nextSlide();
      }
    }
  },

  startAutoAdvance() {
    this.autoAdvanceTimer = setInterval(() => {
      this.nextSlide();
    }, 5000); // 5 seconds between slides
  },

  pauseAutoAdvance() {
    if (this.autoAdvanceTimer) {
      clearInterval(this.autoAdvanceTimer);
      this.autoAdvanceTimer = null;
    }
  },

  resumeAutoAdvance() {
    if (!this.autoAdvanceTimer) {
      this.startAutoAdvance();
    }
  },

  resetAutoAdvance() {
    this.pauseAutoAdvance();
    this.resumeAutoAdvance();
  },

  updated() {
    // Handle LiveView updates
    this.initializeCarousel();
  },

  destroyed() {
    this.pauseAutoAdvance();
  },
};
