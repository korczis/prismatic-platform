/**
 * AudioVisualizer - Real-time audio waveform and level visualization
 * 
 * Features:
 * - Animated waveform using Canvas API
 * - Audio level meter (VU meter)
 * - Speaking detection with threshold
 * - Smooth animations with requestAnimationFrame
 */

export class AudioVisualizer {
  constructor(canvasElement, options = {}) {
    this.canvas = canvasElement;
    this.ctx = this.canvas.getContext('2d');
    this.audioContext = null;
    this.analyser = null;
    this.dataArray = null;
    this.animationId = null;
    this.isActive = false;
    
    // Options
    this.options = {
      fftSize: options.fftSize || 2048,
      smoothingTimeConstant: options.smoothingTimeConstant || 0.8,
      speakingThreshold: options.speakingThreshold || 0.1,
      waveColor: options.waveColor || '#3b82f6',
      backgroundColor: options.backgroundColor || '#1f2937',
      ...options
    };
    
    // Callbacks
    this.onSpeakingStart = null;
    this.onSpeakingStop = null;
    this.onLevelChange = null;
    
    this.isSpeaking = false;
    this.currentLevel = 0;
  }

  async start(mediaStream) {
    if (!mediaStream) {
      throw new Error('MediaStream required');
    }

    try {
      // Create audio context
      this.audioContext = new (window.AudioContext || window.webkitAudioContext)();
      this.analyser = this.audioContext.createAnalyser();
      
      // Configure analyser
      this.analyser.fftSize = this.options.fftSize;
      this.analyser.smoothingTimeConstant = this.options.smoothingTimeConstant;
      
      // Connect media stream to analyser
      const source = this.audioContext.createMediaStreamSource(mediaStream);
      source.connect(this.analyser);
      
      // Create data array for frequency data
      const bufferLength = this.analyser.frequencyBinCount;
      this.dataArray = new Uint8Array(bufferLength);
      
      // Resize canvas to match container
      this.resizeCanvas();
      
      // Start animation loop
      this.isActive = true;
      this.animate();
      
      console.debug('Audio visualizer started');
      return { success: true };

    } catch (error) {
      console.error('Failed to start audio visualizer:', error);
      return { success: false, error };
    }
  }

  animate() {
    if (!this.isActive) return;

    this.animationId = requestAnimationFrame(() => this.animate());

    // Get frequency data
    this.analyser.getByteTimeDomainData(this.dataArray);
    
    // Calculate audio level
    const level = this.calculateLevel(this.dataArray);
    this.currentLevel = level;
    
    // Detect speaking
    const wasSpeaking = this.isSpeaking;
    this.isSpeaking = level > this.options.speakingThreshold;
    
    if (this.isSpeaking && !wasSpeaking && this.onSpeakingStart) {
      this.onSpeakingStart();
    } else if (!this.isSpeaking && wasSpeaking && this.onSpeakingStop) {
      this.onSpeakingStop();
    }
    
    if (this.onLevelChange) {
      this.onLevelChange(level);
    }
    
    // Draw waveform
    this.drawWaveform(this.dataArray);
  }

  calculateLevel(dataArray) {
    let sum = 0;
    for (let i = 0; i < dataArray.length; i++) {
      const normalized = (dataArray[i] - 128) / 128;
      sum += normalized * normalized;
    }
    return Math.sqrt(sum / dataArray.length);
  }

  drawWaveform(dataArray) {
    const { width, height } = this.canvas;
    const ctx = this.ctx;
    
    // Clear canvas
    ctx.fillStyle = this.options.backgroundColor;
    ctx.fillRect(0, 0, width, height);
    
    // Draw waveform
    ctx.lineWidth = 2;
    ctx.strokeStyle = this.isSpeaking 
      ? '#22c55e'  // Green when speaking
      : this.options.waveColor;  // Blue when silent
    ctx.beginPath();
    
    const sliceWidth = width / dataArray.length;
    let x = 0;
    
    for (let i = 0; i < dataArray.length; i++) {
      const v = dataArray[i] / 128.0;
      const y = (v * height) / 2;
      
      if (i === 0) {
        ctx.moveTo(x, y);
      } else {
        ctx.lineTo(x, y);
      }
      
      x += sliceWidth;
    }
    
    ctx.lineTo(width, height / 2);
    ctx.stroke();
    
    // Draw center line
    ctx.strokeStyle = this.options.backgroundColor === '#1f2937' 
      ? '#374151'  // Dark mode
      : '#e5e7eb';  // Light mode
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(0, height / 2);
    ctx.lineTo(width, height / 2);
    ctx.stroke();
  }

  resizeCanvas() {
    const container = this.canvas.parentElement;
    this.canvas.width = container.clientWidth;
    this.canvas.height = container.clientHeight || 200;
  }

  stop() {
    this.isActive = false;
    
    if (this.animationId) {
      cancelAnimationFrame(this.animationId);
      this.animationId = null;
    }
    
    if (this.audioContext) {
      this.audioContext.close();
      this.audioContext = null;
    }
    
    // Clear canvas
    if (this.canvas && this.ctx) {
      this.ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
    }
    
    console.debug('Audio visualizer stopped');
  }
}

export default AudioVisualizer;