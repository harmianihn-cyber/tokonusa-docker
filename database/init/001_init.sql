-- 1. MEMBUAT TABEL PRODUCTS

CREATE TABLE IF NOT EXISTS products (
    id SERIAL PRIMARY KEY,
    name VARCHAR(120) NOT NULL,
    category VARCHAR(60) NOT NULL,
    price BIGINT NOT NULL CHECK (price >= 0),
    stock INT NOT NULL DEFAULT 0 CHECK (stock >= 0)
);

-- 2. MEMBUAT TABEL ORDERS

CREATE TABLE IF NOT EXISTS orders (
    id SERIAL PRIMARY KEY,
    customer_name VARCHAR(120) NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price BIGINT NOT NULL CHECK (unit_price >= 0),
    total_price BIGINT NOT NULL CHECK (total_price >= 0),
    status VARCHAR(30) NOT NULL DEFAULT 'DIPROSES',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_orders_products
    FOREIGN KEY (product_id)
    REFERENCES products(id)
    ON UPDATE CASCADE
    ON DELETE RESTRICT
);

-- 3. MEMASUKKAN DATA PRODUK

INSERT INTO products (name, category, price, stock)
VALUES
('Kopi Arabika Toraja', 'Kopi Sulawesi', 85000, 45),
('Kain Tenun Mandar', 'Kerajinan', 275000, 18),
('Abon Ikan Tuna', 'Olahan Laut', 45000, 60),
('Kerajinan Anyaman', 'Kerajinan', 120000, 25),
('Kopi Robusta Mamasa', 'Kopi Sulawesi', 65000, 35),
('Minyak Kelapa Mandar', 'Produk Lokal', 55000, 40),
('Ikan Asin', 'Olahan Laut', 35000, 50),
('Sarung Sutra Mandar', 'Kerajinan', 180000, 20),
('Keripik Pisang', 'Makanan', 25000, 70),
('Gula Aren', 'Produk Lokal', 30000, 55)
ON CONFLICT DO NOTHING;

-- 4. MEMASUKKAN DATA PESANAN

INSERT INTO orders
(customer_name, product_id, quantity, unit_price, total_price, status)
VALUES
('Andi', 1, 2, 85000, 170000, 'DIPROSES'),
('Siti', 2, 1, 275000, 275000, 'SELESAI'),
('Budi', 3, 3, 45000, 135000, 'DIPROSES'),
('Maya', 4, 2, 120000, 240000, 'SELESAI'),
('Rina', 5, 1, 65000, 65000, 'DIKIRIM'),
('Dina', 6, 2, 55000, 110000, 'DIPROSES'),
('Rudi', 7, 4, 35000, 140000, 'SELESAI'),
('Ani', 8, 1, 180000, 180000, 'DIKIRIM'),
('Putri', 9, 3, 25000, 75000, 'DIPROSES'),
('Hasan', 10, 2, 30000, 60000, 'SELESAI');

-- 5. MENAMPILKAN SEMUA PRODUK

SELECT * FROM products;

-- 6. MENAMPILKAN SEMUA PESANAN

SELECT * FROM orders;

-- 7. MENAMPILKAN DETAIL PESANAN

SELECT
    orders.id,
    orders.customer_name,
    products.name AS nama_produk,
    orders.quantity,
    orders.unit_price,
    orders.total_price,
    orders.status,
    orders.created_at
FROM orders
JOIN products
ON orders.product_id = products.id;