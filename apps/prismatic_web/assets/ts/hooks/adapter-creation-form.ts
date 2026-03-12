import { LiveViewHook, ValidationRule, FieldValidation } from '../types';

export interface AdapterCreationFormHook extends LiveViewHook {
  validationRules: Record<string, ValidationRule>;
  initializeFormValidation(): void;
  bindFormEvents(): void;
  validateField(field: HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement): boolean;
  updateFieldValidation(field: HTMLElement, isValid: boolean, errorMessage?: string): void;
  clearFieldErrors(field: HTMLElement): void;
  getFieldLabel(field: HTMLElement): string;
  setLoadingState(button: HTMLButtonElement, loading: boolean): void;
}

export const AdapterCreationFormHook: AdapterCreationFormHook = {
  validationRules: {},
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    this.initializeFormValidation();
    this.bindFormEvents();
  },

  initializeFormValidation() {
    // Real-time form validation
    const form = this.el;
    const inputs = form.querySelectorAll('input, select, textarea');

    inputs.forEach((input) => {
      input.addEventListener('blur', () => {
        this.validateField(input as HTMLInputElement);
      });

      input.addEventListener('input', () => {
        this.clearFieldErrors(input as HTMLElement);
      });
    });
  },

  bindFormEvents() {
    // Handle form submission with loading states
    const submitButtons = this.el.querySelectorAll('button[type="submit"]');

    submitButtons.forEach((button) => {
      button.addEventListener('click', () => {
        this.setLoadingState(button as HTMLButtonElement, true);
      });
    });
  },

  validateField(field: HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement): boolean {
    // Client-side validation for immediate feedback
    const value = field.value.trim();
    const fieldName = field.name;
    let isValid = true;
    let errorMessage = '';

    // Required field validation
    if (field.hasAttribute('required') && !value) {
      isValid = false;
      errorMessage = `${this.getFieldLabel(field)} is required`;
    }

    // Specific validations
    switch (fieldName) {
      case 'name':
        if (value && !/^[a-zA-Z0-9_-]+$/.test(value)) {
          isValid = false;
          errorMessage = 'Name can only contain letters, numbers, underscores, and dashes';
        }
        break;

      case 'port':
        if (value && (isNaN(Number(value)) || Number(value) < 1 || Number(value) > 65535)) {
          isValid = false;
          errorMessage = 'Port must be a number between 1 and 65535';
        }
        break;

      case 'email':
        if (value && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) {
          isValid = false;
          errorMessage = 'Please enter a valid email address';
        }
        break;

      case 'url':
        if (value) {
          try {
            new URL(value);
          } catch {
            isValid = false;
            errorMessage = 'Please enter a valid URL';
          }
        }
        break;
    }

    this.updateFieldValidation(field, isValid, errorMessage);
    return isValid;
  },

  updateFieldValidation(field: HTMLElement, isValid: boolean, errorMessage?: string) {
    const container = field.closest('div');
    if (!container) return;

    const existingError = container.querySelector('.validation-error');

    // Remove existing error
    if (existingError) {
      existingError.remove();
    }

    // Update field styling
    if (isValid) {
      field.classList.remove('border-red-300', 'dark:border-red-500');
      field.classList.add('border-gray-300', 'dark:border-gray-600');
    } else {
      field.classList.remove('border-gray-300', 'dark:border-gray-600');
      field.classList.add('border-red-300', 'dark:border-red-500');

      // Add error message
      if (errorMessage) {
        const errorDiv = document.createElement('p');
        errorDiv.className =
          'mt-1 text-sm text-red-600 dark:text-red-400 flex items-center validation-error';
        errorDiv.innerHTML = `
          <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z" clip-rule="evenodd"/>
          </svg>
          ${errorMessage}
        `;
        container.appendChild(errorDiv);
      }
    }
  },

  clearFieldErrors(field: HTMLElement) {
    const container = field.closest('div');
    if (!container) return;

    const existingError = container.querySelector('.validation-error');

    if (existingError) {
      existingError.remove();
    }

    field.classList.remove('border-red-300', 'dark:border-red-500');
    field.classList.add('border-gray-300', 'dark:border-gray-600');
  },

  getFieldLabel(field: HTMLElement): string {
    const container = field.closest('div');
    if (!container) return 'Field';

    const label = container.querySelector('label');
    return label ? (label.textContent && label.textContent.replace('*', '').trim()) || 'Field' : 'Field';
  },

  setLoadingState(button: HTMLButtonElement, loading: boolean) {
    if (loading) {
      button.disabled = true;
      button.classList.add('opacity-50', 'cursor-not-allowed');
    } else {
      button.disabled = false;
      button.classList.remove('opacity-50', 'cursor-not-allowed');
    }
  },

  updated() {
    // Re-initialize components after LiveView updates
  },
};
