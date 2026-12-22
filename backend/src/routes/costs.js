const express = require('express');
const db = require('../db');
const { requireAuth, requireRole } = require('../auth');

const router = express.Router();
router.use(requireAuth, requireRole('owner'));

// List all active ingredients
router.get('/ingredients', async (req, res) => {
  const [rows] = await db.query('SELECT * FROM ingredients WHERE active = 1 ORDER BY name ASC');
  res.json({
    ingredients: rows.map((r) => ({
      id: r.id,
      name: r.name,
      unit: r.unit,
      unitCost: Number(r.unit_cost),
    })),
  });
});

// Add a new ingredient
router.post('/ingredients', async (req, res) => {
  const { name, unit, unitCost } = req.body || {};
  const cleanName = String(name || '').trim();
  const cleanUnit = String(unit || 'unit').trim() || 'unit';
  const cost = Number(unitCost);
  if (!cleanName || !Number.isFinite(cost) || cost < 0) {
    return res.status(400).json({ error: 'Ingredient name and non-negative unit cost are required.' });
  }
  try {
    // Re-adding a name that was deactivated earlier brings the old row back.
    const [old] = await db.query('SELECT id FROM ingredients WHERE name = ? AND active = 0', [cleanName]);
    if (old.length > 0) {
      await db.query('UPDATE ingredients SET active = 1, unit = ?, unit_cost = ? WHERE id = ?', [
        cleanUnit,
        Math.round(cost * 10000) / 10000,
        old[0].id,
      ]);
      const [back] = await db.query('SELECT * FROM ingredients WHERE id = ?', [old[0].id]);
      return res.status(201).json({
        ingredient: { id: back[0].id, name: back[0].name, unit: back[0].unit, unitCost: Number(back[0].unit_cost) },
      });
    }
    const [r] = await db.query(
      'INSERT INTO ingredients (name, unit, unit_cost) VALUES (?, ?, ?)',
      [cleanName, cleanUnit, Math.round(cost * 10000) / 10000]
    );
    const [rows] = await db.query('SELECT * FROM ingredients WHERE id = ?', [r.insertId]);
    const row = rows[0];
    res.status(201).json({
      ingredient: {
        id: row.id,
        name: row.name,
        unit: row.unit,
        unitCost: Number(row.unit_cost),
      },
    });
  } catch (e) {
    if (e.code === 'ER_DUP_ENTRY') {
      return res.status(409).json({ error: 'An ingredient with that name already exists.' });
    }
    throw e;
  }
});

// Update ingredient unit cost / unit / name
router.patch('/ingredients/:id', async (req, res) => {
  const id = Number(req.params.id);
  const { name, unit, unitCost } = req.body || {};
  const sets = [];
  const vals = [];
  if (name !== undefined) {
    if (!String(name).trim()) return res.status(400).json({ error: 'Name cannot be empty.' });
    sets.push('name = ?');
    vals.push(String(name).trim());
  }
  if (unit !== undefined) {
    sets.push('unit = ?');
    vals.push(String(unit).trim() || 'unit');
  }
  if (unitCost !== undefined) {
    const c = Number(unitCost);
    if (!Number.isFinite(c) || c < 0) return res.status(400).json({ error: 'Invalid unit cost.' });
    sets.push('unit_cost = ?');
    vals.push(Math.round(c * 10000) / 10000);
  }
  if (sets.length === 0) return res.status(400).json({ error: 'Nothing to update.' });
  const [u] = await db.query(`UPDATE ingredients SET ${sets.join(', ')} WHERE id = ? AND active = 1`, [...vals, id]);
  if (u.affectedRows === 0) return res.status(404).json({ error: 'Ingredient not found.' });
  const [rows] = await db.query('SELECT * FROM ingredients WHERE id = ?', [id]);
  const row = rows[0];
  res.json({
    ingredient: {
      id: row.id,
      name: row.name,
      unit: row.unit,
      unitCost: Number(row.unit_cost),
    },
  });
});

// Deactivate an ingredient. It disappears from lists and recipes, but old
// recipe/cost snapshots keep working because the row is never removed.
router.delete('/ingredients/:id', async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) return res.status(400).json({ error: 'Invalid ingredient ID.' });
  const [u] = await db.query('UPDATE ingredients SET active = 0 WHERE id = ? AND active = 1', [id]);
  if (u.affectedRows === 0) return res.status(404).json({ error: 'Ingredient not found.' });
  res.json({ ok: true });
});

// Add or update ingredient quantity used in a dish recipe
router.post('/dishes/:menuItemId/ingredients', async (req, res) => {
  const menuItemId = Number(req.params.menuItemId);
  const ingredientId = Number((req.body || {}).ingredientId);
  const quantityUsed = Number((req.body || {}).quantityUsed);

  if (!Number.isInteger(menuItemId) || menuItemId <= 0 || !Number.isInteger(ingredientId) || ingredientId <= 0) {
    return res.status(400).json({ error: 'Valid dish and ingredient are required.' });
  }
  if (!Number.isFinite(quantityUsed) || quantityUsed <= 0) {
    return res.status(400).json({ error: 'Quantity used must be greater than 0.' });
  }

  const [dishRows] = await db.query('SELECT id FROM menu_items WHERE id = ? AND active = 1', [menuItemId]);
  if (dishRows.length === 0) return res.status(404).json({ error: 'Menu item not found.' });

  const [ingRows] = await db.query('SELECT id FROM ingredients WHERE id = ? AND active = 1', [ingredientId]);
  if (ingRows.length === 0) return res.status(404).json({ error: 'Ingredient not found.' });

  await db.query(
    `INSERT INTO dish_ingredients (menu_item_id, ingredient_id, quantity_used)
     VALUES (?, ?, ?)
     ON DUPLICATE KEY UPDATE quantity_used = VALUES(quantity_used)`,
    [menuItemId, ingredientId, Math.round(quantityUsed * 10000) / 10000]
  );
  res.status(201).json({ ok: true });
});

// Remove ingredient from a dish recipe
router.delete('/dishes/:menuItemId/ingredients/:ingredientId', async (req, res) => {
  const menuItemId = Number(req.params.menuItemId);
  const ingredientId = Number(req.params.ingredientId);
  await db.query(
    'DELETE FROM dish_ingredients WHERE menu_item_id = ? AND ingredient_id = ?',
    [menuItemId, ingredientId]
  );
  res.json({ ok: true });
});

// Cost & profit summary for every active menu item
router.get('/dishes', async (req, res) => {
  const [dishes] = await db.query(
    'SELECT id, name, category, price, sold_out FROM menu_items WHERE active = 1 ORDER BY category, name'
  );
  const [links] = await db.query(
    `SELECT di.menu_item_id, di.ingredient_id, di.quantity_used,
            i.name AS ingredient_name, i.unit, i.unit_cost
     FROM dish_ingredients di
     JOIN ingredients i ON i.id = di.ingredient_id
     WHERE i.active = 1
     ORDER BY i.name ASC`
  );

  const linksByDish = new Map();
  for (const row of links) {
    const list = linksByDish.get(row.menu_item_id) || [];
    const lineCost = Number(row.quantity_used) * Number(row.unit_cost);
    list.push({
      ingredientId: row.ingredient_id,
      name: row.ingredient_name,
      unit: row.unit,
      unitCost: Number(row.unit_cost),
      quantityUsed: Number(row.quantity_used),
      lineCost: Math.round(lineCost * 100) / 100,
    });
    linksByDish.set(row.menu_item_id, list);
  }

  const summaries = dishes.map((d) => {
    const recipe = linksByDish.get(d.id) || [];
    const rawCost = recipe.reduce((sum, r) => sum + Number(r.quantityUsed) * Number(r.unitCost), 0);
    const dishCost = Math.round(rawCost * 100) / 100;
    const price = Number(d.price);
    const profit = Math.round((price - dishCost) * 100) / 100;
    const marginPct = price > 0 ? Math.round(((price - dishCost) / price) * 1000) / 10 : 0;
    return {
      menuItemId: d.id,
      name: d.name,
      category: d.category,
      price,
      soldOut: !!d.sold_out,
      dishCost,
      profit,
      marginPct,
      ingredients: recipe,
    };
  });

  res.json({ dishes: summaries });
});

module.exports = router;
