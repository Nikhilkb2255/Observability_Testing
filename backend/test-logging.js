// Test script to demonstrate enhanced logging with source identification
const { authLogger, graphqlLogger, databaseLogger, apiLogger, createComponentLogger } = require('./logger');

console.log('🧪 Testing enhanced logging with source identification...\n');

// Test different component loggers
console.log('1. Testing component-specific loggers:');
authLogger.info('User authentication successful', { userId: 'user123', method: 'jwt' });
authLogger.warn('Failed login attempt', { username: 'admin', ip: '192.168.1.100' });
authLogger.error('Token validation failed', new Error('Invalid token format'));

graphqlLogger.info('GraphQL query executed', { operation: 'getStudents', duration: 150 });
graphqlLogger.error('GraphQL mutation failed', new Error('Database connection timeout'));

databaseLogger.info('Database query completed', { collection: 'students', count: 25 });
databaseLogger.warn('Slow query detected', { query: 'findStudents', duration: 5000 });

apiLogger.info('API endpoint called', { endpoint: '/api/students', method: 'GET', status: 200 });
apiLogger.error('API endpoint failed', new Error('Internal server error'));

console.log('\n2. Testing custom component logger:');
const customLogger = createComponentLogger('payment');
customLogger.info('Payment processed', { amount: 100, currency: 'USD' });
customLogger.error('Payment failed', new Error('Insufficient funds'));

console.log('\n3. Testing with different instances:');
// Simulate different instances by setting environment variable
process.env.INSTANCE_ID = 'backend-2';
const { authLogger: authLogger2 } = require('./logger');
authLogger2.info('User login from instance 2', { userId: 'user456' });

process.env.INSTANCE_ID = 'backend-3';
const { databaseLogger: dbLogger3 } = require('./logger');
dbLogger3.info('Database backup completed', { size: '2.5GB' });

console.log('\n✅ Logging test completed! Check your logs/app.log file to see the structured output.');
console.log('📊 In Grafana, you can now filter logs by:');
console.log('   - service: student-marks-api');
console.log('   - component: auth, graphql, database, api, payment');
console.log('   - instance: backend-1, backend-2, backend-3');
console.log('   - environment: development');
