const fs = require('fs');
const path = require('path');

const { env } = require('../../config/env');
const { SqliteClient } = require('./sqliteClient');

async function migrate() {
  const schemaPath = path.join(__dirname, 'schema.sql');
  const sql = fs.readFileSync(schemaPath, 'utf8');
  const client = new SqliteClient({ databasePath: env.databasePath });

  try {
    await client.exec(sql);
    console.log('Migration completed.');
  } catch (error) {
    console.error('Migration failed:', error.message);
    process.exitCode = 1;
  } finally {
    await client.close();
  }
}

migrate();
