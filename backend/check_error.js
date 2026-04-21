const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });
try {
  require('./src/routes/adminExport.routes.js');
  console.log('Success');
} catch (e) {
  console.log('ERROR_START');
  console.log(e.message);
  console.log(e.stack);
  console.log('ERROR_END');
}
