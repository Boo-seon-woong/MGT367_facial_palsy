const fs = require('fs');
const path = require('path');

const Database = require('better-sqlite3');

class SqliteClient {
  constructor({ databasePath }) {
    const dbFilePath = path.isAbsolute(databasePath)
      ? databasePath
      : path.join(__dirname, '..', '..', '..', databasePath.replace(/^\.\//, ''));
    const dbDir = path.dirname(dbFilePath);

    if (!fs.existsSync(dbDir)) {
      fs.mkdirSync(dbDir, { recursive: true });
    }

    this.db = new Database(dbFilePath);
    this.db.pragma('foreign_keys = ON');
    this.db.pragma('journal_mode = WAL');
  }

  async query(sql, params = []) {
    const normalized = sql.trim().toLowerCase();
    const statement = this.db.prepare(sql);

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

  async exec(sql) {
    this.db.exec(sql);
  }

  async close() {
    this.db.close();
  }
}

module.exports = { SqliteClient };
