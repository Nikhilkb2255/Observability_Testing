const axios = require('axios');

const BASE_URL = 'http://localhost:5002';

async function testMetricsSpikes() {
  console.log('📊 Testing metrics endpoint spikes for Prometheus visibility...\n');
  
  // Test 1: Normal requests
  console.log('1️⃣ Normal requests (should be fast)...');
  for (let i = 1; i <= 5; i++) {
    const start = Date.now();
    try {
      await axios.get(`${BASE_URL}/metrics`);
      const latency = Date.now() - start;
      console.log(`   ✅ Request ${i}: ${latency}ms`);
    } catch (error) {
      console.log(`   ❌ Request ${i}: ${error.message}`);
    }
  }
  
  // Test 2: Create a spike by making many concurrent requests
  console.log('\n2️⃣ Creating latency spike with concurrent requests...');
  const concurrentRequests = 20;
  const promises = [];
  
  for (let i = 0; i < concurrentRequests; i++) {
    promises.push(
      axios.get(`${BASE_URL}/metrics`).then(response => {
        return { success: true, id: i + 1 };
      }).catch(error => {
        return { success: false, id: i + 1, error: error.message };
      })
    );
  }
  
  const results = await Promise.all(promises);
  const successful = results.filter(r => r.success).length;
  console.log(`   📊 ${successful}/${concurrentRequests} requests completed successfully`);
  
  // Test 3: Heavy load on metrics endpoint
  console.log('\n3️⃣ Heavy load on metrics endpoint...');
  for (let i = 1; i <= 10; i++) {
    const start = Date.now();
    try {
      await axios.get(`${BASE_URL}/metrics`);
      const latency = Date.now() - start;
      console.log(`   📊 Request ${i}: ${latency}ms`);
      
      // Small delay between requests
      await new Promise(resolve => setTimeout(resolve, 100));
    } catch (error) {
      console.log(`   ❌ Request ${i}: ${error.message}`);
    }
  }
  
  console.log('\n🎉 Metrics spike test completed!');
  console.log('📊 Check Prometheus now with:');
  console.log('   Query: histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))');
  console.log('   Time range: Last 15 minutes');
  console.log('   Look for spikes around the /metrics endpoint!');
}

// Run the test
testMetricsSpikes();
