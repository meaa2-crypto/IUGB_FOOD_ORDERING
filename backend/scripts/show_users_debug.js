const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });
const { Users } = require('../src/models');

async function showUsers() {
  try {
    const users = await Users.findAll({
      attributes: ['userID', 'name', 'email', 'role', 'password']
    });
    console.table(users.map(u => u.toJSON()));
  } catch (e) {
    console.error(e);
  } finally {
    process.exit();
  }
}

showUsers();
