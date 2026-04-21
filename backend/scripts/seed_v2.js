const bcrypt = require('bcryptjs');
const { 
  sequelize, 
  Users, 
  Wallet, 
  PaymentMethods, 
  DeliveryType, 
  TimeSlots, 
  Menu, 
  MenuItems, 
  MenuItemOptions 
} = require('../src/models');

async function seed() {
  try {
    await sequelize.authenticate();
    console.log('✅ Connected to database.');

    // 1. Payment Methods
    console.log('🌱 Seeding Payment Methods...');
    const pmNames = ['Wallet', 'Orange Money', 'Wave', 'MTN Money', 'Moov Money'];
    for (const name of pmNames) {
      await PaymentMethods.findOrCreate({
        where: { name },
        defaults: {
          paymentMethodID: `PM-${name.toUpperCase().replace(/\s+/g, '')}`,
          description: `Payment via ${name}`
        }
      });
    }

    // 2. Delivery Types
    console.log('🌱 Seeding Delivery Types...');
    const deliveryTypes = [
      { id: 'DT-PICKUP', name: 'Pickup', desc: 'On-site (Cafeteria)' },
      { id: 'DT-DELIVER', name: 'Delivery', desc: 'Home/Office delivery' },
      { id: 'DT-ONSITE', name: 'On-Site', desc: 'On-site — cash payment (QR)' }
    ];
    for (const dt of deliveryTypes) {
      await DeliveryType.findOrCreate({
        where: { name: dt.name },
        defaults: {
          deliveryTypeID: dt.id,
          description: dt.desc
        }
      });
    }

    // 3. Time Slots
    console.log('🌱 Seeding Time Slots...');
    const slots = [
      { start: '12:00:00', end: '12:30:00' },
      { start: '12:30:00', end: '13:00:00' },
      { start: '13:00:00', end: '13:30:00' },
      { start: '13:30:00', end: '14:00:00' }
    ];
    for (const s of slots) {
      await TimeSlots.findOrCreate({
        where: { startTime: s.start, endTime: s.end },
        defaults: { capacity: 20, isActive: true }
      });
    }

    // 4. Menu (Categories)
    console.log('🌱 Seeding Menus (Categories)...');
    const menus = [
      { id: 'M-LUNCH', name: 'Lunch', desc: 'Midday menu' },
      { id: 'M-BREAKFAST', name: 'Breakfast', desc: 'Served from 7am to 10am' }
    ];
    for (const m of menus) {
      await Menu.findOrCreate({
        where: { name: m.name },
        defaults: {
          menuID: m.id,
          description: m.desc
        }
      });
    }

    // 5. Menu Items
    console.log('🌱 Seeding Menu Items...');
    const items = [
      { id: 'I-BURGER', mid: 'M-LUNCH', name: 'Classic Burger', price: 2500, stock: 50, code: 'L001' },
      { id: 'I-FRITES', mid: 'M-LUNCH', name: 'French Fries', price: 1000, stock: 100, code: 'L002' },
      { id: 'I-POISSON', mid: 'M-LUNCH', name: 'Grilled Fish', price: 3500, stock: 30, code: 'L003' },
      { id: 'I-CAFE', mid: 'M-BREAKFAST', name: 'Black Coffee', price: 500, stock: 200, code: 'B001' },
      { id: 'I-CROISS', mid: 'M-BREAKFAST', name: 'Croissant', price: 800, stock: 60, code: 'B002' }
    ];
    for (const it of items) {
       const [item] = await MenuItems.findOrCreate({
        where: { code: it.code },
        defaults: {
          menuItemID: it.id,
          menuID: it.mid,
          name: it.name,
          price: it.price,
          stock: it.stock,
          isActive: true
        }
      });
      
      if (it.id === 'I-BURGER') {
          await MenuItemOptions.findOrCreate({
              where: { name: 'With Cheese', menuItemID: item.menuItemID },
              defaults: { priceDelta: 500, isActive: true }
          });
      }
    }

    // 6. Users & Wallets
    console.log('🌱 Seeding Admin & Student...');
    const users = [
      { id: 'U-ADMIN-01', name: 'Admin IUGB', email: 'admin@iugb.edu.ci', pass: 'admin1234', role: 'admin' },
      { id: 'U-STUDENT-01', name: 'Test Student', email: 'student@iugb.edu.ci', pass: 'student1234', role: 'student' }
    ];
    for (const u of users) {
      const passwordHash = await bcrypt.hash(u.pass, 10);
      const [user] = await Users.findOrCreate({
        where: { email: u.email },
        defaults: {
          userID: u.id,
          name: u.name,
          password: passwordHash,
          role: u.role,
          tickets: 10
        }
      });

      await Wallet.findOrCreate({
        where: { userID: user.userID },
        defaults: {
          walletID: `W-${user.userID.split('-')[1]}`,
          balance: 50000,
          code_bar: `BAR-${user.userID.split('-')[1]}`
        }
      });
    }

    console.log('✨ Database seeding successfully completed!');
  } catch (err) {
    console.error('❌ Error during seeding:', err);
  } finally {
    await sequelize.close();
  }
}

seed();
