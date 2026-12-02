'use strict';
const express = require('express');
const { Pool } = require('pg');
const Redis = require('ioredis');

const app = express();
const port = Number(process.env.PORT || 3000);
app.disable('x-powered-by');
app.use(express.json({ limit: '32kb' }));
app.use(express.static('public', { extensions: ['html'] }));

const pool = new Pool({
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT || 5432),
  database: process.env.DB_NAME || 'tokonusa',
  user: process.env.DB_USER || 'tokonusa_app',
  password: process.env.DB_PASSWORD || 'local-only',
  max: 10,
  connectionTimeoutMillis: 5000,
  idleTimeoutMillis: 30000
});
const redis = new Redis({
  host: process.env.REDIS_HOST || 'localhost',
  port: Number(process.env.REDIS_PORT || 6379),
  password: process.env.REDIS_PASSWORD || undefined,
  maxRetriesPerRequest: 2,
  retryStrategy: times => Math.min(times * 500, 3000),
  lazyConnect: false
});
const queueName = process.env.QUEUE_NAME || 'tokonusa:notifications';

app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    await redis.ping();
    res.status(200).json({ status: 'ok', service: 'web', database: 'ok', redis: 'ok' });
  } catch (err) {
    res.status(503).json({ status: 'unhealthy', message: 'Dependency check failed' });
  }
});

app.get('/api/products', async (_req, res) => {
  try {
    const result = await pool.query('SELECT id, name, category, price, stock FROM products ORDER BY id');
    res.json(result.rows);
  } catch (err) {
    console.error('GET products failed:', err.message);
    res.status(500).json({ error: 'Produk belum dapat dimuat.' });
  }
});

app.get('/api/orders', async (_req, res) => {
  try {
    const result = await pool.query(
      `SELECT o.id, o.customer_name, p.name AS product_name, o.quantity,
              o.total_price, o.status, o.created_at
       FROM orders o JOIN products p ON p.id=o.product_id
       ORDER BY o.id DESC LIMIT 20`
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET orders failed:', err.message);
    res.status(500).json({ error: 'Pesanan belum dapat dimuat.' });
  }
});

app.post('/api/orders', async (req, res) => {
  const customerName = String(req.body.customerName || '').trim();
  const productId = Number(req.body.productId);
  const quantity = Number(req.body.quantity);
  if (customerName.length < 2 || customerName.length > 120 || !Number.isInteger(productId) || productId < 1 || !Number.isInteger(quantity) || quantity < 1 || quantity > 20) {
    return res.status(400).json({ error: 'Periksa nama pembeli, produk, dan jumlah (1-20).' });
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const productResult = await client.query('SELECT id, name, price, stock FROM products WHERE id=$1 FOR UPDATE', [productId]);
    if (!productResult.rowCount) {
      await client.query('ROLLBACK');
      return res.status(404).json({ error: 'Produk tidak ditemukan.' });
    }
    const product = productResult.rows[0];
    if (product.stock < quantity) {
      await client.query('ROLLBACK');
      return res.status(409).json({ error: 'Stok tidak mencukupi.' });
    }
    const total = Number(product.price) * quantity;
    const insert = await client.query(
      `INSERT INTO orders (customer_name, product_id, quantity, unit_price, total_price)
       VALUES ($1,$2,$3,$4,$5) RETURNING id, status, created_at`,
      [customerName, productId, quantity, product.price, total]
    );
    await client.query('UPDATE products SET stock=stock-$1 WHERE id=$2', [quantity, productId]);
    await client.query('COMMIT');

    const order = insert.rows[0];
    let queued = false;
    try {
      await redis.lpush(queueName, JSON.stringify({
        orderId: order.id, customerName, productName: product.name,
        quantity, totalPrice: total, createdAt: order.created_at
      }));
      queued = true;
    } catch (queueError) {
      // Pesanan tetap tercatat di database; kegagalan antrean dicatat untuk tindak lanjut.
      console.error('Notification enqueue failed for order', order.id, queueError.message);
    }
    res.status(201).json({
      message: queued ? 'Pesanan berhasil dibuat dan notifikasi masuk antrean.' : 'Pesanan tersimpan; antrean notifikasi perlu diperiksa.',
      orderId: order.id, status: order.status, notificationQueued: queued
    });
  } catch (err) {
    try { await client.query('ROLLBACK'); } catch (_) {}
    console.error('POST order failed:', err.message);
    res.status(500).json({ error: 'Terjadi kesalahan saat membuat pesanan.' });
  } finally {
    client.release();
  }
});

app.use((err, _req, res, _next) => {
  console.error('Unhandled request error:', err.message);
  res.status(500).json({ error: 'Kesalahan internal server.' });
});

const server = app.listen(port, '0.0.0.0', () => console.log(`TokoNusa web listening on ${port}`));
async function shutdown(signal) {
  console.log(`${signal} received; shutting down web service`);
  server.close(async () => {
    await Promise.allSettled([pool.end(), redis.quit()]);
    process.exit(0);
  });
  setTimeout(() => process.exit(1), 10000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
