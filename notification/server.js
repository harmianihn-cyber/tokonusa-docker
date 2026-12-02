'use strict';
const express = require('express');
const Redis = require('ioredis');
const app = express();
const port = Number(process.env.PORT || 4000);
const queueName = process.env.QUEUE_NAME || 'tokonusa:notifications';
const redisOptions = {
  host: process.env.REDIS_HOST || 'localhost',
  port: Number(process.env.REDIS_PORT || 6379),
  password: process.env.REDIS_PASSWORD || undefined,
  maxRetriesPerRequest: null,
  retryStrategy: times => Math.min(times * 1000, 10000)
};
const workerRedis = new Redis(redisOptions);
const healthRedis = new Redis({ ...redisOptions, maxRetriesPerRequest: 1 });
let isStopping = false;
let processed = 0;
app.disable('x-powered-by');
app.get('/health', async (_req, res) => {
  try { await healthRedis.ping(); res.json({status:'ok', service:'notification', processed}); }
  catch (_) { res.status(503).json({status:'unhealthy'}); }
});
const server = app.listen(port, '0.0.0.0', () => console.log(`Notification worker health endpoint on ${port}`));

async function runWorker() {
  console.log(`Waiting for queue: ${queueName}`);
  while (!isStopping) {
    try {
      const item = await workerRedis.brpop(queueName, 2);
      if (!item) continue;
      const payload = JSON.parse(item[1]);
      processed += 1;
      // Simulasi notifikasi: production dapat menghubungkan SMTP/WhatsApp provider.
      console.log(JSON.stringify({
        event: 'ORDER_NOTIFICATION_PROCESSED',
        orderId: payload.orderId,
        customerName: payload.customerName,
        productName: payload.productName,
        quantity: payload.quantity,
        totalPrice: payload.totalPrice,
        processedAt: new Date().toISOString()
      }));
    } catch (err) {
      if (!isStopping) {
        console.error('Worker error:', err.message);
        await new Promise(resolve => setTimeout(resolve, 1500));
      }
    }
  }
}
runWorker();
async function shutdown(signal) {
  if (isStopping) return;
  isStopping = true;
  console.log(`${signal} received; stopping worker`);
  server.close();
  await Promise.allSettled([workerRedis.quit(), healthRedis.quit()]);
  process.exit(0);
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
