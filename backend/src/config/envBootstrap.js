const path = require('path');
const dotenv = require('dotenv');

// backend/.env — même si node est lancé depuis la racine du repo
dotenv.config({ path: path.join(__dirname, '..', '..', '.env') });
