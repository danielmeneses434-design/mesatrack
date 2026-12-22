const fs = require('fs');
const path = require('path');

/**
 * Splits schema.sql into single statements. Comment-only lines and trailing
 * "-- comments" are removed; CREATE DATABASE / USE are skipped because the
 * pool is already connected to the right database.
 */
function schemaStatements() {
  const sql = fs.readFileSync(path.join(__dirname, '..', 'schema.sql'), 'utf8');
  return sql
    .split('\n')
    .map((line) => line.replace(/--.*$/, ''))
    .join('\n')
    .split(';')
    .map((s) => s.trim())
    .filter((s) => s && !/^(CREATE DATABASE|USE)\b/i.test(s));
}

module.exports = { schemaStatements };
