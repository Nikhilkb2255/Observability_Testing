# Logging Source Identification Guide

## Problem Solved

Your original logs only showed basic information:
```json
{
  "level": "info",
  "message": "Server started successfully",
  "service": "student-marks-api",
  "timestamp": "2025-09-03T07:08:46.743Z"
}
```

**Issues:**
- No component identification (auth, database, api, etc.)
- No instance identification (backend-1, backend-2, etc.)
- No environment context
- Hard to filter logs from multiple sources

## Enhanced Logging Structure

Now your logs include comprehensive source identification:

```json
{
  "level": "info",
  "message": "Server started successfully",
  "service": "student-marks-api",
  "component": "api",
  "instance": "backend-1",
  "environment": "development",
  "timestamp": "2025-09-03T07:08:46.743Z",
  "port": 5002,
  "graphqlEndpoint": "http://localhost:5002/graphql",
  "metricsEndpoint": "http://localhost:5002/metrics"
}
```

## Source Identification Fields

### 1. **Service** (`service`)
Identifies the application/service:
- `student-marks-api` (backend)
- `student-marks-frontend` (frontend)
- `student-marks-database` (database)
- `student-marks-cache` (Redis)

### 2. **Component** (`component`)
Identifies the specific component within a service:
- `auth` - Authentication related logs
- `graphql` - GraphQL operations
- `database` - Database operations
- `api` - REST API endpoints
- `ui` - Frontend UI events
- `payment` - Payment processing

### 3. **Instance** (`instance`)
Identifies specific instances (for scaling):
- `backend-1`, `backend-2`, `backend-3`
- `frontend-1`, `frontend-2`
- `database-primary`, `database-replica`

### 4. **Environment** (`environment`)
Identifies the deployment environment:
- `development`
- `staging`
- `production`

## Grafana Filtering Examples

### Filter by Service
```logql
{service="student-marks-api"}
```

### Filter by Component
```logql
{component="auth"}
```

### Filter by Instance
```logql
{instance="backend-1"}
```

### Filter by Environment
```logql
{environment="production"}
```

### Complex Filtering
```logql
{service="student-marks-api", component="database", level="error"}
```

## Multi-Source Logging Examples

### Backend Logs
```json
{
  "level": "info",
  "message": "User authentication successful",
  "service": "student-marks-api",
  "component": "auth",
  "instance": "backend-1",
  "environment": "development",
  "userId": "user123",
  "method": "jwt"
}
```

### Frontend Logs
```json
{
  "level": "info",
  "message": "User logged in successfully",
  "service": "student-marks-frontend",
  "component": "auth",
  "instance": "frontend-1",
  "environment": "development",
  "userId": "user123",
  "userAgent": "Chrome/91.0"
}
```

### Database Logs
```json
{
  "level": "warn",
  "message": "Slow query detected",
  "service": "student-marks-database",
  "component": "query",
  "instance": "database-primary",
  "environment": "production",
  "query": "findStudents",
  "duration": 5000
}
```

## Usage in Code

### Backend Component Logging
```javascript
const { authLogger, databaseLogger, apiLogger } = require('./logger');

// Authentication logs
authLogger.info('User login successful', { userId: 'user123' });
authLogger.error('Login failed', error, { username: 'admin' });

// Database logs
databaseLogger.info('Query executed', { collection: 'students', count: 25 });
databaseLogger.warn('Slow query', { duration: 5000 });

// API logs
apiLogger.info('Endpoint called', { endpoint: '/api/students', method: 'GET' });
```

### Frontend Component Logging
```javascript
import { authLogger, uiLogger, apiLogger } from './utils/logger';

// Authentication logs
authLogger.info('User logged in', { userId: 'user123' });

// UI logs
uiLogger.info('Page loaded', { page: '/dashboard' });

// API logs
apiLogger.error('API call failed', error, { endpoint: '/api/students' });
```

## Benefits

1. **Clear Source Identification**: Know exactly where each log comes from
2. **Easy Filtering**: Filter logs by service, component, instance, or environment
3. **Better Debugging**: Quickly identify which component is causing issues
4. **Scalability**: Handle multiple instances of the same service
5. **Environment Separation**: Distinguish between dev, staging, and production logs

## Testing

Run the test script to see the enhanced logging in action:

```bash
cd backend
node test-logging.js
```

Check the generated logs in `logs/app.log` to see the structured output with proper source identification.
