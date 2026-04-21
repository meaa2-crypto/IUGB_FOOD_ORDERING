const { Menu, sequelize } = require('../src/models');
const { generateID } = require('../src/utils/crypto');

async function addCategories() {
  try {
    await sequelize.authenticate();
    console.log('Database connection successful.');

    const categoriesToAdd = [
      { name: 'Snack', description: 'Quick bites and snacks' },
      { name: 'Dinner', description: 'Evening meals' }
    ];

    for (const cat of categoriesToAdd) {
      // Check if it already exists
      const existing = await Menu.findOne({ where: { name: cat.name } });
      
      if (!existing) {
        await Menu.create({
          menuID: generateID('M', 10),
          name: cat.name,
          description: cat.description
        });
        console.log(`Category "${cat.name}" added successfully.`);
      } else {
        console.log(`The category "${cat.name}" already exists.`);
      }
    }

  } catch (error) {
    console.error('Error while adding categories:', error);
  } finally {
    await sequelize.close();
  }
}

addCategories();
