const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');

require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

async function init() {
  const connection = await mysql.createConnection({
    host: process.env.DB_HOST,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    multipleStatements: true
  });

  console.log('Connected to MySQL.');

  const sqlPath = path.join(__dirname, 'schema_v2.sql');
  const sql = fs.readFileSync(sqlPath, 'utf8');

  console.log('Executing schema_v2.sql...');
  await connection.query(sql);

  console.log('Database initialized successfully.');
  await connection.end();
}

init().catch(err => {
  console.error('Error initializing database:', err);
  process.exit(1);
});
