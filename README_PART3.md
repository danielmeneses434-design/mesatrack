# MesaTrack – Part 3: Service – table orders with notes, cancel while Placed

## What's new
- **MySQL (`backend/schema.sql`)**: adds `orders` and `order_items` tables safely (`IF NOT EXISTS`).
- **Backend API (`backend/src/routes/orders.js`)**:
  - `GET /api/orders`: lists table orders with line items, notes, and totals.
  - `POST /api/orders`: creates a table order with order-level and item-level notes, blocking sold-out or inactive items.
  - `PATCH /api/orders/:id/cancel`: cancels an order **only** while its status is `'placed'` (returns `409` if already preparing/ready/etc.).
- **Menu Category Dropdown (`lib/screens/owner/menu_tab.dart`)**: replaces the category text field with a category dropdown (`Mains`, `Appetizers`, `Sides`, `Drinks`, `Desserts`).
- **Service Screen (`lib/screens/service/service_home.dart`)**: take table orders, attach order/item notes, view order lists, and cancel orders while `placed`.

## Update steps
1. **Database**: In phpMyAdmin (`http://localhost/phpmyadmin`), select `mesatrack` or import `backend/schema.sql` again to create `orders` and `order_items`.
2. **Backend**: Copy updated `backend/` files over your backend folder (keep `.env`), then in `backend/`:
   ```bash
   npm install
   npm start
   ```
3. **Flutter**: Copy updated `lib/` files over your Flutter `lib/` folder, then run:
   ```bash
   flutter run -d chrome
   ```
