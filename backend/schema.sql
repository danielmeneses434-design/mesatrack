-- MesaTrack Complete Database Schema (Parts 1 - 8)
-- Import in phpMyAdmin (Import tab) or run in the SQL tab. Safe to re-import.

CREATE DATABASE IF NOT EXISTS mesatrack
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE mesatrack;

CREATE TABLE IF NOT EXISTS users (
  id            INT AUTO_INCREMENT PRIMARY KEY,
  name          VARCHAR(100) NOT NULL,
  email         VARCHAR(150) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role          ENUM('owner','service','kitchen') NOT NULL,
  active        TINYINT(1) NOT NULL DEFAULT 1,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS menu_items (
  id         INT AUTO_INCREMENT PRIMARY KEY,
  name       VARCHAR(100) NOT NULL,
  category   VARCHAR(50)  NOT NULL DEFAULT 'Mains',
  price      DECIMAL(10,2) NOT NULL,
  sold_out   TINYINT(1) NOT NULL DEFAULT 0,
  active     TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS day_closings (
  id              INT AUTO_INCREMENT PRIMARY KEY,
  closing_date    DATE          NOT NULL,
  total_sales     DECIMAL(10,2) NOT NULL DEFAULT 0,
  total_expenses  DECIMAL(10,2) NOT NULL DEFAULT 0,
  net_profit      DECIMAL(10,2) NOT NULL DEFAULT 0,
  paid_order_count INT          NOT NULL DEFAULT 0,
  food_cost       DECIMAL(10,2) NOT NULL DEFAULT 0,
  notes           VARCHAR(255)  NULL,
  closed_by       INT           NOT NULL,
  closed_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_closings_closed_by FOREIGN KEY (closed_by) REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS orders (
  id             INT AUTO_INCREMENT PRIMARY KEY,
  table_number   VARCHAR(30)  NOT NULL,
  notes          VARCHAR(255) NULL,
  status         ENUM('placed','preparing','ready','served','paid','cancelled') NOT NULL DEFAULT 'placed',
  ready_notified TINYINT(1) NOT NULL DEFAULT 0,
  day_closing_id INT          NULL,
  created_by     INT          NOT NULL,
  created_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_orders_created_by FOREIGN KEY (created_by) REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS order_items (
  id           INT AUTO_INCREMENT PRIMARY KEY,
  order_id     INT           NOT NULL,
  menu_item_id INT           NOT NULL,
  item_name    VARCHAR(100)  NOT NULL,
  unit_price   DECIMAL(10,2) NOT NULL,
  quantity     INT           NOT NULL DEFAULT 1,
  unit_cost    DECIMAL(10,2) NOT NULL DEFAULT 0,  -- recipe cost per unit when ordered (snapshot)
  notes        VARCHAR(255)  NULL,
  created_at   TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_order_items_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  CONSTRAINT fk_order_items_menu FOREIGN KEY (menu_item_id) REFERENCES menu_items(id)
);

CREATE TABLE IF NOT EXISTS payments (
  id               INT AUTO_INCREMENT PRIMARY KEY,
  order_id         INT           NOT NULL UNIQUE,
  total_amount     DECIMAL(10,2) NOT NULL,
  amount_tendered  DECIMAL(10,2) NOT NULL,
  change_amount    DECIMAL(10,2) NOT NULL,
  payment_method   VARCHAR(30)   NOT NULL DEFAULT 'Cash',
  paid_by          INT           NOT NULL,
  paid_at          TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES orders(id),
  CONSTRAINT fk_payments_paid_by FOREIGN KEY (paid_by) REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS ingredients (
  id         INT AUTO_INCREMENT PRIMARY KEY,
  name       VARCHAR(100)  NOT NULL UNIQUE,
  unit       VARCHAR(30)   NOT NULL DEFAULT 'unit',
  unit_cost  DECIMAL(10,4) NOT NULL,
  active     TINYINT(1)    NOT NULL DEFAULT 1,
  created_at TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS dish_ingredients (
  id            INT AUTO_INCREMENT PRIMARY KEY,
  menu_item_id  INT           NOT NULL,
  ingredient_id INT           NOT NULL,
  quantity_used DECIMAL(10,4) NOT NULL,
  CONSTRAINT fk_dish_ing_menu FOREIGN KEY (menu_item_id) REFERENCES menu_items(id) ON DELETE CASCADE,
  CONSTRAINT fk_dish_ing_ing FOREIGN KEY (ingredient_id) REFERENCES ingredients(id),
  UNIQUE KEY uq_dish_ingredient (menu_item_id, ingredient_id)
);

-- Part 7: Daily expenses (archived on day close via day_closing_id)
CREATE TABLE IF NOT EXISTS expenses (
  id             INT AUTO_INCREMENT PRIMARY KEY,
  description    VARCHAR(150)  NOT NULL,
  category       VARCHAR(50)   NOT NULL DEFAULT 'Supplies',
  amount         DECIMAL(10,2) NOT NULL,
  day_closing_id INT           NULL,
  recorded_by    INT           NOT NULL,
  created_at     TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_expenses_recorded_by FOREIGN KEY (recorded_by) REFERENCES users(id)
);
