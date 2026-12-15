require('dotenv').config();
const mysql = require('mysql2/promise');

const pool = mysql.createPool({
  host: process.env.DB_HOST || '127.0.0.1',
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || '',
  database: process.env.DB_NAME || 'mesatrack',
  waitForConnections: true,
  connectionLimit: 10,
  decimalNumbers: true,
});

async function ensureSchema() {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS users (
      id            INT AUTO_INCREMENT PRIMARY KEY,
      name          VARCHAR(100) NOT NULL,
      email         VARCHAR(150) NOT NULL UNIQUE,
      password_hash VARCHAR(255) NOT NULL,
      role          ENUM('owner','service','kitchen') NOT NULL,
      active        TINYINT(1) NOT NULL DEFAULT 1,
      created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  `);

  await pool.query(`
    CREATE TABLE IF NOT EXISTS menu_items (
      id         INT AUTO_INCREMENT PRIMARY KEY,
      name       VARCHAR(100) NOT NULL,
      category   VARCHAR(50)  NOT NULL DEFAULT 'Mains',
      price      DECIMAL(10,2) NOT NULL,
      sold_out   TINYINT(1) NOT NULL DEFAULT 0,
      active     TINYINT(1) NOT NULL DEFAULT 1,
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  `);

  await pool.query(`
    CREATE TABLE IF NOT EXISTS day_closings (
      id               INT AUTO_INCREMENT PRIMARY KEY,
      closing_date     DATE          NOT NULL,
      total_sales      DECIMAL(10,2) NOT NULL DEFAULT 0,
      total_expenses   DECIMAL(10,2) NOT NULL DEFAULT 0,
      net_profit       DECIMAL(10,2) NOT NULL DEFAULT 0,
      paid_order_count INT           NOT NULL DEFAULT 0,
      notes            VARCHAR(255)  NULL,
      closed_by        INT           NOT NULL,
      closed_at        TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  `);

  await pool.query(`
    CREATE TABLE IF NOT EXISTS orders (
      id             INT AUTO_INCREMENT PRIMARY KEY,
      table_number   VARCHAR(30)  NOT NULL,
      notes          VARCHAR(255) NULL,
      status         ENUM('placed','preparing','ready','served','paid','cancelled') NOT NULL DEFAULT 'placed',
      ready_notified TINYINT(1) NOT NULL DEFAULT 0,
      day_closing_id INT          NULL,
      created_by     INT          NOT NULL,
      created_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
      updated_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    )
  `);

  // Ensure newer columns exist on older Part 3/Part 6 databases
  const [orderCols] = await pool.query("SHOW COLUMNS FROM orders");
  const colNames = new Set(orderCols.map((c) => c.Field));
  if (!colNames.has('ready_notified')) {
    await pool.query("ALTER TABLE orders ADD COLUMN ready_notified TINYINT(1) NOT NULL DEFAULT 0 AFTER status");
  }
  if (!colNames.has('day_closing_id')) {
    await pool.query("ALTER TABLE orders ADD COLUMN day_closing_id INT NULL AFTER ready_notified");
  }

  await pool.query(`
    CREATE TABLE IF NOT EXISTS order_items (
      id           INT AUTO_INCREMENT PRIMARY KEY,
      order_id     INT           NOT NULL,
      menu_item_id INT           NOT NULL,
      item_name    VARCHAR(100)  NOT NULL,
      unit_price   DECIMAL(10,2) NOT NULL,
      quantity     INT           NOT NULL DEFAULT 1,
      notes        VARCHAR(255)  NULL,
      created_at   TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  `);

  await pool.query(`
    CREATE TABLE IF NOT EXISTS payments (
      id               INT AUTO_INCREMENT PRIMARY KEY,
      order_id         INT           NOT NULL UNIQUE,
      total_amount     DECIMAL(10,2) NOT NULL,
      amount_tendered  DECIMAL(10,2) NOT NULL,
      change_amount    DECIMAL(10,2) NOT NULL,
      payment_method   VARCHAR(30)   NOT NULL DEFAULT 'Cash',
      paid_by          INT           NOT NULL,
      paid_at          TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  `);

  await pool.query(`
    CREATE TABLE IF NOT EXISTS ingredients (
      id         INT AUTO_INCREMENT PRIMARY KEY,
      name       VARCHAR(100)  NOT NULL UNIQUE,
      unit       VARCHAR(30)   NOT NULL DEFAULT 'unit',
      unit_cost  DECIMAL(10,4) NOT NULL,
      active     TINYINT(1)    NOT NULL DEFAULT 1,
      created_at TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  `);

  await pool.query(`
    CREATE TABLE IF NOT EXISTS dish_ingredients (
      id            INT AUTO_INCREMENT PRIMARY KEY,
      menu_item_id  INT           NOT NULL,
      ingredient_id INT           NOT NULL,
      quantity_used DECIMAL(10,4) NOT NULL,
      UNIQUE KEY uq_dish_ingredient (menu_item_id, ingredient_id)
    )
  `);

  await pool.query(`
    CREATE TABLE IF NOT EXISTS expenses (
      id             INT AUTO_INCREMENT PRIMARY KEY,
      description    VARCHAR(150)  NOT NULL,
      category       VARCHAR(50)   NOT NULL DEFAULT 'Supplies',
      amount         DECIMAL(10,2) NOT NULL,
      day_closing_id INT           NULL,
      recorded_by    INT           NOT NULL,
      created_at     TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  `);
}

pool.ensureSchema = ensureSchema;
module.exports = pool;
