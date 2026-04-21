const { 
  sequelize, 
  Users, 
  Menu, 
  MenuItems, 
  Orders, 
  OrderItems, 
  DeliveryType, 
  PaymentMethods, 
  Wallet 
} = require('../src/models');

async function test() {
  try {
    await sequelize.authenticate();
    console.log('✅ Connection to Sequelize established.');

    // sync is not needed because we use init_db.js with raw SQL,
    // but we can check if models can at least describe themselves
    const usersCount = await Users.count();
    console.log(`✅ Users table accessible. Count: ${usersCount}`);

    const menuCount = await Menu.count();
    console.log(`✅ Menu table accessible. Count: ${menuCount}`);

    console.log('--- Smoke Test Passed ---');
  } catch (error) {
    console.error('❌ Smoke Test Failed:', error);
    process.exit(1);
  } finally {
    await sequelize.close();
  }
}

test();
