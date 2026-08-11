/**
 * Prismatic Platform - Main JavaScript
 * Handles interactive components, form validation, and accessibility features
 */

// ============================================================================
// THEME MANAGEMENT
// ============================================================================

const ThemeManager = {
  init() {
    this.updateTheme();
    document.getElementById('theme-toggle')?.addEventListener('click', () => this.toggle());
    // Listen for system theme changes
    window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => this.updateTheme());
  },

  toggle() {
    const isDark = document.documentElement.classList.contains('dark');
    if (isDark) {
      localStorage.setItem('theme', 'light');
    } else {
      localStorage.setItem('theme', 'dark');
    }
    this.updateTheme();
  },

  updateTheme() {
    const stored = localStorage.getItem('theme');
    const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
    const isDark = stored ? stored === 'dark' : prefersDark;

    if (isDark) {
      document.documentElement.classList.add('dark');
    } else {
      document.documentElement.classList.remove('dark');
    }

    // Update theme icon
    const themeIcon = document.getElementById('theme-icon');
    if (themeIcon) {
      if (isDark) {
        themeIcon.innerHTML = '<path d="M12 3v1m0 16v1m9-9h-1m-16 0H3m15.364 1.636l-.707.707M6.343 6.343l-.707-.707m12.728 0l-.707.707M6.343 17.657l-.707.707M16 12a4 4 0 11-8 0 4 4 0 018 0z"></path>';
      } else {
        themeIcon.innerHTML = '<path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z"></path>';
      }
    }
  }
};

// ============================================================================
// MOBILE NAVIGATION
// ============================================================================

const MobileNav = {
  init() {
    const toggle = document.getElementById('nav-toggle');
    const menu = document.getElementById('nav-menu');

    if (toggle && menu) {
      toggle.addEventListener('click', () => this.toggleMenu());

      // Close menu when clicking a link
      menu.querySelectorAll('a').forEach(link => {
        link.addEventListener('click', () => this.closeMenu());
      });

      // Close menu when clicking outside
      document.addEventListener('click', (e) => {
        if (!toggle.contains(e.target) && !menu.contains(e.target)) {
          this.closeMenu();
        }
      });

      // Close menu on window resize
      window.addEventListener('resize', () => {
        if (window.innerWidth >= 768) {
          this.closeMenu();
        }
      });
    }
  },

  toggleMenu() {
    const menu = document.getElementById('nav-menu');
    menu?.classList.toggle('hidden');
  },

  closeMenu() {
    const menu = document.getElementById('nav-menu');
    menu?.classList.add('hidden');
  }
};

// ============================================================================
// MODAL MANAGEMENT
// ============================================================================

const ModalManager = {
  init() {
    // Modal triggers
    document.querySelectorAll('.modal-trigger').forEach(btn => {
      btn.addEventListener('click', (e) => {
        const modalId = btn.getAttribute('data-modal');
        this.open(modalId);
      });
    });

    // Modal close buttons and background click
    document.querySelectorAll('.modal').forEach(modal => {
      // Close button
      modal.querySelector('.modal-close')?.addEventListener('click', () => {
        this.close(modal.id);
      });

      // Background click
      modal.addEventListener('click', (e) => {
        if (e.target === modal) {
          this.close(modal.id);
        }
      });
    });

    // Keyboard navigation
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        const openModal = document.querySelector('.modal:not(.hidden)');
        if (openModal) {
          this.close(openModal.id);
        }
      }
    });
  },

  open(modalId) {
    const modal = document.getElementById(modalId);
    if (modal) {
      modal.classList.remove('hidden');
      document.body.style.overflow = 'hidden';

      // Focus management
      const firstInput = modal.querySelector('input, button, a');
      firstInput?.focus();

      // Trap focus within modal
      this.trapFocus(modal);
    }
  },

  close(modalId) {
    const modal = document.getElementById(modalId);
    if (modal) {
      modal.classList.add('hidden');
      document.body.style.overflow = 'auto';
    }
  },

  trapFocus(modal) {
    const focusableElements = modal.querySelectorAll(
      'a, button, input, select, textarea, [tabindex]'
    );
    const firstElement = focusableElements[0];
    const lastElement = focusableElements[focusableElements.length - 1];

    modal.addEventListener('keydown', (e) => {
      if (e.key !== 'Tab') return;

      if (e.shiftKey) {
        if (document.activeElement === firstElement) {
          lastElement?.focus();
          e.preventDefault();
        }
      } else {
        if (document.activeElement === lastElement) {
          firstElement?.focus();
          e.preventDefault();
        }
      }
    });
  }
};

// ============================================================================
// CAROUSEL / TESTIMONIALS
// ============================================================================

const Carousel = {
  currentSlide: 0,
  slides: [],
  autoplayInterval: null,

  init() {
    const container = document.querySelector('.carousel-container');
    if (!container) return;

    this.slides = container.querySelectorAll('.carousel-slide');
    if (this.slides.length === 0) return;

    // Set first slide as active
    this.showSlide(0);

    // Navigation buttons
    const prevBtn = document.querySelector('.carousel-prev');
    const nextBtn = document.querySelector('.carousel-next');

    prevBtn?.addEventListener('click', () => this.prev());
    nextBtn?.addEventListener('click', () => this.next());

    // Keyboard navigation
    document.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowLeft') this.prev();
      if (e.key === 'ArrowRight') this.next();
    });

    // Autoplay
    this.startAutoplay();

    // Pause autoplay on hover
    container.addEventListener('mouseenter', () => this.stopAutoplay());
    container.addEventListener('mouseleave', () => this.startAutoplay());
  },

  showSlide(n) {
    this.slides.forEach(slide => slide.classList.remove('active'));
    this.slides[n].classList.add('active');
    this.currentSlide = n;
  },

  next() {
    const n = (this.currentSlide + 1) % this.slides.length;
    this.showSlide(n);
  },

  prev() {
    const n = (this.currentSlide - 1 + this.slides.length) % this.slides.length;
    this.showSlide(n);
  },

  startAutoplay() {
    this.autoplayInterval = setInterval(() => this.next(), 5000);
  },

  stopAutoplay() {
    clearInterval(this.autoplayInterval);
  }
};

// ============================================================================
// FORM HANDLING
// ============================================================================

const FormHandler = {
  init() {
    // Contact form
    const contactForm = document.getElementById('contact-form');
    if (contactForm) {
      contactForm.addEventListener('submit', (e) => this.handleSubmit(e, contactForm));
    }

    // Newsletter form
    const newsletterForm = document.getElementById('newsletter-form');
    if (newsletterForm) {
      newsletterForm.addEventListener('submit', (e) => this.handleSubmit(e, newsletterForm));
    }

    // Signup form
    const signupForm = document.getElementById('signup-form');
    if (signupForm) {
      signupForm.addEventListener('submit', (e) => this.handleSubmit(e, signupForm));
    }

    // Real-time validation
    document.querySelectorAll('input, textarea').forEach(field => {
      field.addEventListener('blur', (e) => this.validateField(e.target));
      field.addEventListener('input', (e) => this.validateField(e.target));
    });
  },

  handleSubmit(e, form) {
    e.preventDefault();

    // Validate all fields
    const fields = form.querySelectorAll('input, textarea');
    let isValid = true;

    fields.forEach(field => {
      if (!this.validateField(field)) {
        isValid = false;
      }
    });

    if (!isValid) {
      this.showToast('Please fix all errors', 'error');
      return;
    }

    // Get form data
    const formData = new FormData(form);
    const data = Object.fromEntries(formData);

    // Log (in real app, send to server)
    console.log('Form submitted:', data);

    // Show success message
    this.showToast('Success! Thank you for your submission.', 'success');

    // Reset form
    form.reset();

    // Close modal if it's inside one
    const modal = form.closest('.modal');
    if (modal) {
      setTimeout(() => ModalManager.close(modal.id), 1500);
    }
  },

  validateField(field) {
    const value = field.value.trim();
    const type = field.type;
    const name = field.name;

    // Check required
    if (!value && field.required) {
      this.setFieldError(field, 'This field is required');
      return false;
    }

    // Check email
    if (type === 'email' && value) {
      const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
      if (!emailRegex.test(value)) {
        this.setFieldError(field, 'Please enter a valid email');
        return false;
      }
    }

    // Check password strength
    if (name === 'password' && value) {
      if (value.length < 8) {
        this.setFieldError(field, 'Password must be at least 8 characters');
        return false;
      }
    }

    // Clear error
    this.clearFieldError(field);
    return true;
  },

  setFieldError(field, message) {
    field.classList.add('border-red-500', 'focus:ring-red-500');
    let error = field.parentElement.querySelector('.field-error');
    if (!error) {
      error = document.createElement('div');
      error.className = 'field-error text-red-500 text-sm mt-1';
      field.parentElement.appendChild(error);
    }
    error.textContent = message;
  },

  clearFieldError(field) {
    field.classList.remove('border-red-500', 'focus:ring-red-500');
    const error = field.parentElement.querySelector('.field-error');
    if (error) error.remove();
  },

  showToast(message, type = 'success') {
    const toast = document.getElementById('toast');
    const toastMessage = document.getElementById('toast-message');

    if (!toast) return;

    toastMessage.textContent = message;
    toast.classList.remove('hidden', 'bg-green-500', 'bg-red-500');

    if (type === 'error') {
      toast.classList.add('bg-red-500');
    } else {
      toast.classList.add('bg-green-500');
    }

    setTimeout(() => toast.classList.add('hidden'), 3000);
  }
};

// ============================================================================
// TABS
// ============================================================================

const TabManager = {
  init() {
    document.querySelectorAll('.tab-btn').forEach(btn => {
      btn.addEventListener('click', (e) => {
        const tabId = btn.getAttribute('data-tab');
        this.showTab(tabId);

        // Update active state
        document.querySelectorAll('.tab-btn').forEach(b => {
          b.classList.remove('active', 'border-blue-600', 'text-blue-600');
          b.classList.add('border-transparent', 'text-gray-600');
        });
        btn.classList.add('active', 'border-blue-600', 'text-blue-600');
        btn.classList.remove('border-transparent', 'text-gray-600');
      });
    });
  },

  showTab(tabId) {
    document.querySelectorAll('.tab-content').forEach(content => {
      content.classList.add('hidden');
    });
    const tab = document.getElementById(tabId);
    if (tab) {
      tab.classList.remove('hidden');
    }
  }
};

// ============================================================================
// SMOOTH SCROLLING
// ============================================================================

const SmoothScroll = {
  init() {
    document.querySelectorAll('a[href^="#"]').forEach(link => {
      link.addEventListener('click', (e) => {
        const href = link.getAttribute('href');
        if (href === '#') return;

        e.preventDefault();
        const target = document.querySelector(href);
        if (target) {
          const offset = 80; // Header height
          const top = target.offsetTop - offset;
          window.scrollTo({
            top,
            behavior: 'smooth'
          });
        }
      });
    });
  }
};

// ============================================================================
// ACCESSIBILITY
// ============================================================================

const Accessibility = {
  init() {
    this.setupKeyboardNavigation();
    this.setupAriaLabels();
    this.setupSkipLink();
  },

  setupKeyboardNavigation() {
    // Tab trap in modals (handled by ModalManager)
    // Add focus visible styles
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Tab') {
        document.body.classList.add('keyboard-active');
      }
    });

    document.addEventListener('mousedown', () => {
      document.body.classList.remove('keyboard-active');
    });
  },

  setupAriaLabels() {
    // Ensure all interactive elements have proper ARIA labels
    document.querySelectorAll('button:not([aria-label])').forEach(btn => {
      if (!btn.textContent.trim()) {
        const svg = btn.querySelector('svg');
        if (svg && svg.getAttribute('aria-label')) {
          btn.setAttribute('aria-label', svg.getAttribute('aria-label'));
        }
      }
    });
  },

  setupSkipLink() {
    const skipLink = document.createElement('a');
    skipLink.href = '#main';
    skipLink.className = 'skip-link';
    skipLink.textContent = 'Skip to main content';
    document.body.insertBefore(skipLink, document.body.firstChild);
  }
};

// ============================================================================
// LAZY LOADING IMAGES
// ============================================================================

const LazyLoad = {
  init() {
    const observer = new IntersectionObserver((entries, observer) => {
      entries.forEach(entry => {
        if (entry.isIntersecting) {
          const img = entry.target;
          if (img.dataset.src) {
            img.src = img.dataset.src;
            img.classList.add('fade-in');
            observer.unobserve(img);
          }
        }
      });
    }, {
      rootMargin: '50px'
    });

    document.querySelectorAll('img[data-src]').forEach(img => {
      observer.observe(img);
    });
  }
};

// ============================================================================
// SCROLL ANIMATIONS
// ============================================================================

const ScrollAnimations = {
  init() {
    const observer = new IntersectionObserver((entries) => {
      entries.forEach(entry => {
        if (entry.isIntersecting) {
          entry.target.classList.add('slide-up');
        }
      });
    }, {
      threshold: 0.1
    });

    document.querySelectorAll('.feature-card').forEach(card => {
      observer.observe(card);
    });
  }
};

// ============================================================================
// PAGE PERFORMANCE MONITORING
// ============================================================================

const PerformanceMonitor = {
  init() {
    // Log Core Web Vitals
    if ('web-vital' in window) {
      window.addEventListener('web-vital', (e) => {
        const {name, value} = e.detail;
        console.log(`${name}:`, value);
      });
    }

    // Log page load time
    window.addEventListener('load', () => {
      if (window.performance && window.performance.timing) {
        const {navigationStart, loadEventEnd} = window.performance.timing;
        const loadTime = loadEventEnd - navigationStart;
        console.log(`Page load time: ${loadTime}ms`);
      }
    });
  }
};

// ============================================================================
// INITIALIZATION
// ============================================================================

document.addEventListener('DOMContentLoaded', () => {
  ThemeManager.init();
  MobileNav.init();
  ModalManager.init();
  Carousel.init();
  FormHandler.init();
  TabManager.init();
  SmoothScroll.init();
  Accessibility.init();
  LazyLoad.init();
  ScrollAnimations.init();
  PerformanceMonitor.init();

  console.log('Prismatic Platform - All components initialized');
});

// Handle errors gracefully
window.addEventListener('error', (e) => {
  console.error('An error occurred:', e.error);
});

window.addEventListener('unhandledrejection', (event) => {
  console.error('Unhandled promise rejection:', event.reason);
});
