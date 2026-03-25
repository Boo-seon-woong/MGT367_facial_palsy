const fs = require('fs');
const path = require('path');

const Database = require('better-sqlite3');

const { env } = require('../config/env');

const dbFilePath = path.isAbsolute(env.databasePath)
  ? env.databasePath
  : path.join(__dirname, '..', '..', env.databasePath.replace(/^\.\//, ''));
const dbDir = path.dirname(dbFilePath);

if (!fs.existsSync(dbDir)) {
  fs.mkdirSync(dbDir, { recursive: true });
}

const db = new Database(dbFilePath);
db.pragma('foreign_keys = ON');
db.pragma('journal_mode = WAL');

function query(sql, params = []) {
  const normalized = sql.trim().toLowerCase();
  const statement = db.prepare(sql);

  if (normalized.startsWith('select') || normalized.startsWith('pragma')) {
    const rows = statement.all(params);
    return { rows, rowCount: rows.length };
  }

  const result = statement.run(params);
  return {
    rows: [],
    rowCount: result.changes || 0,
    lastID: result.lastInsertRowid,
  };
}

function exec(sql) {
  db.exec(sql);
}

function close() {
  db.close();
}

const pool = {
  query: async (sql, params = []) => query(sql, params),
  exec: async (sql) => exec(sql),
  end: async () => close(),
};

module.exports = { pool };
