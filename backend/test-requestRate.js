const axios = require('axios');

const BASE_URL = 'http://localhost:5002';

async function testRequestRate() {
  console.log('📊 Testing request rate and throughput...\n');
  
  const testScenarios = [
    { name: 'Low Load', requestsPerSecond: 5, duration: 10 },
    { name: 'Medium Load', requestsPerSecond: 20, duration: 10 },
    { name: 'High Load', requestsPerSecond: 50, duration: 10 },
    // { name: 'Burst Load', requestsPerSecond: 100, duration: 5 },
    { name: 'Sustained Load', requestsPerSecond: 30, duration: 30 }
  ];

  for (const scenario of testScenarios) {
    console.log(`\n🚀 ${scenario.name}: ${scenario.requestsPerSecond} RPS for ${scenario.duration} seconds`);
    
    const startTime = Date.now();
    const totalRequests = scenario.requestsPerSecond * scenario.duration;
    const requests = [];
    
    // Create all requests for this scenario
    for (let i = 0; i < totalRequests; i++) {
      const request = makeRequest(i + 1, scenario.name);
      requests.push(request);
    }
    
    // Execute requests with rate limiting
    const results = await executeWithRateLimit(requests, scenario.requestsPerSecond);
    
    const endTime = Date.now();
    const actualDuration = (endTime - startTime) / 1000;
    
    // Calculate statistics
    const successful = results.filter(r => r.success).length;
    const failed = results.filter(r => !r.success).length;
    const latencies = results.filter(r => r.success).map(r => r.latency);
    
    const avgLatency = latencies.length > 0 ? 
      latencies.reduce((sum, lat) => sum + lat, 0) / latencies.length : 0;
    const maxLatency = Math.max(...latencies, 0);
    const minLatency = Math.min(...latencies, 0);
    
    const actualRPS = successful / actualDuration;
    
    console.log(`   📊 Results:`);
    console.log(`      ✅ Successful: ${successful}/${totalRequests}`);
    console.log(`      ❌ Failed: ${failed}/${totalRequests}`);
    console.log(`      ⏱️  Average latency: ${avgLatency.toFixed(2)}ms`);
    console.log(`      📈 Max latency: ${maxLatency}ms`);
    console.log(`      📉 Min latency: ${minLatency}ms`);
    console.log(`      🚀 Actual RPS: ${actualRPS.toFixed(2)}`);
    console.log(`      ⏰ Duration: ${actualDuration.toFixed(2)}s`);
    
    // Wait between scenarios
    if (scenario !== testScenarios[testScenarios.length - 1]) {
      console.log('   ⏳ Waiting 5 seconds before next scenario...');
      await new Promise(resolve => setTimeout(resolve, 5000));
    }
  }
  
  console.log('\n🎉 Request rate test completed!');
  console.log('📊 Check your Grafana dashboard for:');
  console.log('   - Request count metrics');
  console.log('   - Throughput patterns');
  console.log('   - Concurrency handling');
  console.log('   - Rate limiting effects');
}

async function makeRequest(requestId, scenarioName) {
  const startTime = Date.now();
  
  try {
    // Randomly choose endpoint to test different parts of your system
    const endpoints = [
      '/health',
      '/metrics',
      '/graphql'
    ];
    
    const endpoint = endpoints[Math.floor(Math.random() * endpoints.length)];
    let response;
    
    if (endpoint === '/graphql') {
      response = await axios.post(`${BASE_URL}${endpoint}`, {
        query: '{ __schema { queryType { name } } }'
      });
    } else {
      response = await axios.get(`${BASE_URL}${endpoint}`);
    }
    
    const latency = Date.now() - startTime;
    
    // Log every 10th request to avoid spam
    if (requestId % 10 === 0) {
      console.log(`      📊 Request ${requestId}: ${latency}ms`);
    }
    
    return { success: true, latency, id: requestId };
    
  } catch (error) {
    const latency = Date.now() - startTime;
    console.log(`      ❌ Request ${requestId}: ${latency}ms (Error: ${error.message})`);
    return { success: false, latency, id: requestId, error: error.message };
  }
}

async function executeWithRateLimit(requests, requestsPerSecond) {
  const results = [];
  const batchSize = Math.ceil(requestsPerSecond / 10); // 10 batches per second
  const batchDelay = 100; // 100ms between batches
  
  for (let i = 0; i < requests.length; i += batchSize) {
    const batch = requests.slice(i, i + batchSize);
    const batchPromises = batch.map(request => request);
    
    // Execute batch
    const batchResults = await Promise.allSettled(batchPromises);
    const resolvedResults = batchResults.map(result => 
      result.status === 'fulfilled' ? result.value : { success: false, latency: 0, error: 'Promise rejected' }
    );
    
    results.push(...resolvedResults);
    
    // Wait before next batch (except for the last batch)
    if (i + batchSize < requests.length) {
      await new Promise(resolve => setTimeout(resolve, batchDelay));
    }
  }
  
  return results;
}

// Run the request rate test
testRequestRate();
