const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });
const fs = require('fs');

const routesDir = path.join(__dirname, 'src/routes');
const files = fs.readdirSync(routesDir).filter(f => f.endsWith('.routes.js'));

for (const file of files) {
  try {
    console.log(`Loading ${file}...`);
    require(path.join(routesDir, file));
    console.log(`Success: ${file}`);
  } catch (e) {
    console.error(`Error loading ${file}:`);
    console.error(e.stack);
  }
}
