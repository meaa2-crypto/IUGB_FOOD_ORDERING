const { 
  sequelize, 
  Users, 
  Menu, 
  MenuItems, 
  Orders, 
  Payments, 
  Wallet,
  PaymentMethods,
  DeliveryType
} = require('../src/models');

async function showDB() {
  try {
    await sequelize.authenticate();
    console.log('--- DATABASE SUMMARY ---');

    const counts = {
      Users: await Users.count(),
      Menus: await Menu.count(),
      MenuItems: await MenuItems.count(),
      Orders: await Orders.count(),
      Payments: await Payments.count(),
      PaymentMethods: await PaymentMethods.count(),
      DeliveryTypes: await DeliveryType.count(),
      Wallets: await Wallet.count(),
    };

    console.table(counts);

    console.log('\n--- SAMPLE USERS ---');
    const users = await Users.findAll({ limit: 5, attributes: ['userID', 'name', 'email', 'role', 'tickets'] });
    console.table(users.map(u => u.toJSON()));

    console.log('\n--- SAMPLE MENU ITEMS ---');
    const items = await MenuItems.findAll({ limit: 5, attributes: ['menuItemID', 'name', 'price', 'stock', 'isActive'] });
    console.table(items.map(i => i.toJSON()));

    console.log('\n--- PAYMENT METHODS ---');
    const pms = await PaymentMethods.findAll({ attributes: ['paymentMethodID', 'name'] });
    console.table(pms.map(p => p.toJSON()));

  } catch (err) {
    console.error('Error fetching DB state:', err);
  } finally {
    await sequelize.close();
  }
}

showDB();
