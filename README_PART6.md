# MesaTrack – Parts 4, 5 & 6 (MySQL + Node.js + Flutter)

## What's Added
- **Part 4 (Kitchen Live Order Board & Ready Alerts):**
  - Kitchen live order board auto-refreshes every 3 seconds and transitions orders from `placed` -> `preparing` -> `ready`.
  - Service screen polls orders and pops a `Ready` alert dialog (`PATCH /api/orders/:id/ack-ready`), with `Mark Served` action (`PATCH /api/orders/:id/status`).
- **Part 5 (Billing & Payments):**
  - `payments` table in `backend/schema.sql` and `POST /api/orders/:id/pay` endpoint.
  - Service **Pay Bill** dialog computes change from amount tendered, supports payment method selection (`Cash`, `GCash`, `Card`), and marks the order `paid`.
- **Part 6 (Ingredient Costs & Dish Profitability):**
  - `ingredients` and `dish_ingredients` tables in `backend/schema.sql` and `/api/costs/*` routes.
  - Owner **Costs** tab manages ingredients and dish recipes, calculating total ingredient cost, profit, and profit margin per dish.

## Update Steps
1. **Database:** Open `http://localhost/phpmyadmin` and import `backend/schema.sql`.
2. **Backend:** Copy `backend/` files over your backend folder (keep `.env`), then run `npm install` and `npm start` inside `backend/`.
3. **Flutter:** Copy `lib/` files over your Flutter project's `lib/` folder, then run `flutter run -d chrome`.
