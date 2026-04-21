const { Menu, DeliveryType, PaymentMethods, MenuItems, MenuItemOptions, sequelize } = require('../src/models');

/**
 * MAPPING OF FRENCH STRINGS TO ENGLISH
 */
const MAPPINGS = {
  menu: [
    { from: 'Déjeuner', to: 'Lunch', desc: 'Midday menu' },
    { from: 'Lunch', to: 'Lunch', desc: 'Midday menu' },
    { from: 'Petit Déjeuner', to: 'Breakfast', desc: 'Served from 7am to 10am' },
    { from: 'Breakfast', to: 'Breakfast', desc: 'Served from 7am to 10am' },
    { from: 'Snack', to: 'Snacks', desc: 'Quick bites and snacks' },
    { from: 'Dîner', to: 'Dinner', desc: 'Evening meals' },
    { from: 'Plats', to: 'Main Dishes', desc: 'Daily specialties' },
    { from: 'Boissons', to: 'Drinks', desc: 'Cold and hot beverages' },
  ],
  delivery_type: [
    { from: 'Pickup', to: 'Pickup', desc: 'On-site (Cafeteria)' },
    { from: 'Delivery', to: 'Delivery', desc: 'Home/Office delivery' },
    { from: 'On-Site', to: 'On-Site', desc: 'On-site — cash payment (QR)' },
    { from: 'Sur place (Cafétéria)', to: 'On-site (Cafeteria)', isDesc: true },
    { from: 'Livraison à domicile/bureau', to: 'Home/Office delivery', isDesc: true },
    { from: 'Sur place — paiement caisse (QR)', to: 'On-site — cash payment (QR)', isDesc: true },
  ],
  payment_methods: [
      { from: 'Wallet', to: 'Wallet', desc: 'Direct payment from your university wallet' },
      { from: 'Paiement via Wallet', to: 'Payment via Wallet', isDesc: true },
      { from: 'Paiement via Orange Money', to: 'Payment via Orange Money', isDesc: true },
      { from: 'Paiement via Wave', to: 'Payment via Wave', isDesc: true },
      { from: 'Paiement via MTN Money', to: 'Payment via MTN Money', isDesc: true },
      { from: 'Paiement via Moov Money', to: 'Payment via Moov Money', isDesc: true },
  ],
  menu_items: [
      { from: 'Burger Classique', to: 'Classic Burger' },
      { from: 'Portion de Frites', to: 'French Fries' },
      { from: 'Poisson Brisé', to: 'Grilled Fish' },
      { from: 'Café Noir', to: 'Black Coffee' },
      { from: 'Riz sauce', to: 'Rice with Sauce' },
      { from: 'Poulet braisé', to: 'Grilled Chicken' },
      { from: 'Eau', to: 'Water' },
  ],
  options: [
      { from: 'Avec Fromage', to: 'With Cheese' },
      { from: 'Sans oignon', to: 'No Onion' },
      { from: 'Extra fromage', to: 'Extra Cheese' },
      { from: 'Sauce piquante', to: 'Spicy Sauce' },
      { from: 'Portion extra', to: 'Extra Portion' },
  ]
};

async function fix() {
  try {
    await sequelize.authenticate();
    console.log('✅ Connected to database. Starting translation fix...');

    // 1. Categories (Menu)
    for (const m of MAPPINGS.menu) {
      const res = await Menu.update(
        { name: m.to, description: m.desc },
        { where: { name: m.from } }
      );
      if (res[0] > 0) console.log(`  Updated Category: ${m.from} -> ${m.to}`);
    }

    // 2. Delivery Types
    for (const d of MAPPINGS.delivery_type) {
        if (d.isDesc) {
            const res = await DeliveryType.update(
                { description: d.to },
                { where: { description: d.from } }
            );
            if (res[0] > 0) console.log(`  Updated DT Description: ${d.from} -> ${d.to}`);
        } else {
            const res = await DeliveryType.update(
                { name: d.to, description: d.desc },
                { where: { name: d.from } }
            );
            if (res[0] > 0) console.log(`  Updated DT Name: ${d.from} -> ${d.to}`);
        }
    }

    // 3. Payment Methods
    for (const p of MAPPINGS.payment_methods) {
        if (p.isDesc) {
            const res = await PaymentMethods.update(
                { description: p.to },
                { where: { description: p.from } }
            );
            if (res[0] > 0) console.log(`  Updated PM Description: ${p.from} -> ${p.to}`);
        } else {
            const res = await PaymentMethods.update(
                { name: p.to, description: p.desc },
                { where: { name: p.from } }
            );
            if (res[0] > 0) console.log(`  Updated PM Name: ${p.from} -> ${p.to}`);
        }
    }

    // 4. Menu Items
    for (const i of MAPPINGS.menu_items) {
        const res = await MenuItems.update(
            { name: i.to },
            { where: { name: i.from } }
        );
        if (res[0] > 0) console.log(`  Updated Item: ${i.from} -> ${i.to}`);
    }

    // 5. Options
    for (const o of MAPPINGS.options) {
        const res = await MenuItemOptions.update(
            { name: o.to },
            { where: { name: o.from } }
        );
        if (res[0] > 0) console.log(`  Updated Option: ${o.from} -> ${o.to}`);
    }

    console.log('✨ Data translation successfully completed!');
  } catch (err) {
    console.error('❌ Error during fix:', err);
  } finally {
    await sequelize.close();
  }
}

fix();
