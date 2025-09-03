// Simple frontend logger that sends logs to backend
class FrontendLogger {
  constructor() {
    this.service = 'student-marks-frontend';
    this.component = 'frontend';
    this.instance = process.env.REACT_APP_INSTANCE_ID || 'frontend-1';
    this.environment = process.env.NODE_ENV || 'development';
  }

  // Create structured log entry
  createLogEntry(level, message, meta = {}) {
    return {
      level,
      message,
      service: this.service,
      component: this.component,
      instance: this.instance,
      environment: this.environment,
      timestamp: new Date().toISOString(),
      ...meta
    };
  }

  // Send log to backend
  async sendLog(logEntry) {
    try {
      // In a real app, you'd send this to your backend logging endpoint
      // For now, we'll just log to console and could send to backend
      console.log(JSON.stringify(logEntry));
      
      // Optionally send to backend logging endpoint
      // await fetch('/api/logs', {
      //   method: 'POST',
      //   headers: { 'Content-Type': 'application/json' },
      //   body: JSON.stringify(logEntry)
      // });
    } catch (error) {
      console.error('Failed to send log:', error);
    }
  }

  // Logging methods
  info(message, meta = {}) {
    const logEntry = this.createLogEntry('info', message, meta);
    this.sendLog(logEntry);
  }

  error(message, error = null, meta = {}) {
    const logMeta = { ...meta };
    if (error) {
      logMeta.error = {
        message: error.message,
        stack: error.stack,
        name: error.name
      };
    }
    const logEntry = this.createLogEntry('error', message, logMeta);
    this.sendLog(logEntry);
  }

  warn(message, meta = {}) {
    const logEntry = this.createLogEntry('warn', message, meta);
    this.sendLog(logEntry);
  }

  debug(message, meta = {}) {
    const logEntry = this.createLogEntry('debug', message, meta);
    this.sendLog(logEntry);
  }
}

// Create component-specific loggers
const createComponentLogger = (component) => {
  const baseLogger = new FrontendLogger();
  return {
    info: (message, meta = {}) => baseLogger.info(message, { ...meta, component }),
    error: (message, error = null, meta = {}) => baseLogger.error(message, error, { ...meta, component }),
    warn: (message, meta = {}) => baseLogger.warn(message, { ...meta, component }),
    debug: (message, meta = {}) => baseLogger.debug(message, { ...meta, component })
  };
};

// Pre-configured component loggers
const authLogger = createComponentLogger('auth');
const apiLogger = createComponentLogger('api');
const uiLogger = createComponentLogger('ui');
const graphqlLogger = createComponentLogger('graphql');

// Default logger
const logger = new FrontendLogger();

export {
  logger,
  createComponentLogger,
  authLogger,
  apiLogger,
  uiLogger,
  graphqlLogger
};
