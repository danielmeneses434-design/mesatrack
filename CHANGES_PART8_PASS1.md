# MesaTrack – Part 8, pass 1 (bug fixes)

## Backend (`backend/src/routes/orders.js`)
- **Pay only after Served.** `POST /orders/:id/pay` now returns 409 unless status is `served`
  (previously a Placed order could be paid and vanish from the kitchen board).
- **Payment method whitelist:** Cash, GCash, Card.
- **Race-safe status changes.** `PATCH /:id/status` and `/cancel` use `WHERE status = <expected>` and
  check `affectedRows`; a conflict returns 409 instead of a false success.
- **Kitchen ordering.** Active orders (placed/preparing/ready) are oldest-first; finished orders newest-first.
- **`GET /orders?status=placed,preparing,ready`** optional filter (kitchen uses it).
- **`ack-ready`** only by the waiter who took the order (or owner).

## Flutter
- `OrderStore`: one request at a time (queues a refresh), keeps last good data on a failed background poll
  (`connectionLost` banner instead of blanking the board), reloads after a failed action, dispose-safe.
- Kitchen: ticket age + late highlight (10+ min), no prices, connection banner, filtered polling.
- Service: Ready alert goes to the waiter who took the order (sound + haptic), alerts once per device
  (no loop if the acknowledge call fails), other waiters get a snackbar, Ready cards highlighted,
  Pay Bill appears only when Served, cart rows keyed so item notes stay with the right dish.
- `test/widget_test.dart`: replaced the default counter test with model tests.

## Not run
Dart/Flutter were not available where these edits were made, so run `flutter pub get && flutter analyze && flutter test`
and restart the backend (`npm start`) before relying on them.
