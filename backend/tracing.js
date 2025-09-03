const { trace, context, SpanStatusCode } = require('@opentelemetry/api');

// Get the tracer - this will now use the configured SDK
const tracer = trace.getTracer('student-marks-api');

// Helper function to create spans
const createSpan = (name, attributes = {}) => {
  return tracer.startSpan(name, { attributes });
};

// Helper function to add events to spans
const addSpanEvent = (span, name, attributes = {}) => {
  if (span && span.addEvent) {
    span.addEvent(name, attributes);
  }
};

// Helper function to set span attributes
const setSpanAttributes = (span, attributes = {}) => {
  if (span && span.setAttributes) {
    span.setAttributes(attributes);
  }
};

// Helper function to set span status
const setSpanStatus = (span, code, message = '') => {
  if (span && span.setStatus) {
    span.setStatus({ code, message });
  }
};

// Helper function to create child spans
const createChildSpan = (parentSpan, name, attributes = {}) => {
  return tracer.startSpan(name, { attributes }, trace.setSpan(context.active(), parentSpan));
};

module.exports = {
  tracer,
  createSpan,
  addSpanEvent,
  setSpanAttributes,
  setSpanStatus,
  createChildSpan,
  trace,
  SpanStatusCode
};
