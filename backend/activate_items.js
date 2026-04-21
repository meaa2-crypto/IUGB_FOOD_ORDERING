const mysql = require('mysql2/promise');
const dotenv = require('dotenv');
const path = require('path');

dotenv.config({ path: path.join(__dirname, '.env') });

async function activate() {
  const connection = await mysql.createConnection({
    host: process.env.DB_HOST,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,
    port: process.env.DB_PORT
  });

  try {
    const [result] = await connection.execute(
      'UPDATE menu_items SET isActive = 1 WHERE name = ? OR name = ?',
      ['Placali', 'Attiéké']
    );
    console.log(`Updated ${result.affectedRows} rows.`);
  } catch (err) {
    console.error(err);
  } finally {
    await connection.end();
  }
}

activate();
