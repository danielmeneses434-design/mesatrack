require('dotenv').config();
const mysql = require('mysql2/promise');
const { schemaStatements } = require('./schemaSql');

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

async function addColumnIfMissing(table, column, ddl) {
  const [cols] = await pool.query(`SHOW COLUMNS FROM \`${table}\` LIKE ?`, [column]);
  if (cols.length === 0) {
    await pool.query(`ALTER TABLE \`${table}\` ADD COLUMN ${ddl}`);
  }
}

/**
 * schema.sql is the single source of truth, so a fresh install built here is
 * identical (including foreign keys) to one imported by hand in phpMyAdmin.
 * Existing databases are only topped up with columns added in later parts.
 */
async function ensureSchema() {
  for (const stmt of schemaStatements()) {
    await pool.query(stmt);
  }

  // Columns added after the first releases (older databases may lack them).
  await addColumnIfMissing('orders', 'ready_notified', 'ready_notified TINYINT(1) NOT NULL DEFAULT 0 AFTER status');
  await addColumnIfMissing('orders', 'day_closing_id', 'day_closing_id INT NULL AFTER ready_notified');
  await addColumnIfMissing('order_items', 'unit_cost', 'unit_cost DECIMAL(10,2) NOT NULL DEFAULT 0 AFTER quantity');
  await addColumnIfMissing('day_closings', 'food_cost', 'food_cost DECIMAL(10,2) NOT NULL DEFAULT 0 AFTER paid_order_count');
}

pool.ensureSchema = ensureSchema;
module.exports = pool;
