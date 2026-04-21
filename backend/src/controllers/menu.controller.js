const { z } = require('zod');
const crypto = require('crypto');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { badRequest, notFound, conflict } = require('../utils/errors');
const { Sequelize } = require('sequelize');
const { 
  Menu, 
  MenuItems, 
  MenuItemOptions, 
  WeeklyMenuItems, 
  DeliveryType, 
  sequelize 
} = require('../models');
const { generateID } = require('../utils/crypto');
const { Op } = Sequelize;

function _getWeekdayFromDate(d) {
  const day = d.getDay();
  return day === 0 ? 7 : day;
}

// Categories -> Menu in new schema
const listCategories = asyncHandler(async (req, res) => {
  const categories = await Menu.findAll();
  return res.json({
    categories: categories.map(c => ({
      id: c.menuID,
      name: c.name,
      description: c.description
    }))
  });
});

const createCategory = [
  validate({ body: z.object({ name: z.string().min(2), description: z.string().optional() }) }),
  asyncHandler(async (req, res) => {
    const menu = await Menu.create({
      menuID: generateID('M', 10),
      name: req.body.name,
      description: req.body.description || ''
    });
    return res.status(201).json({ id: menu.menuID });
  }),
];

const listMenuItems = asyncHandler(async (req, res) => {
  let weekday;
  const qDate = req.query?.date?.toString();
  if (qDate) {
    const parsed = new Date(qDate);
    if (Number.isNaN(parsed.getTime())) throw badRequest('Invalid date');
    weekday = _getWeekdayFromDate(parsed);
  } else {
    weekday = _getWeekdayFromDate(new Date());
  }

  const items = await MenuItems.findAll({
    include: [
      {
        model: WeeklyMenuItems,
        where: { weekday },
        attributes: []
      },
      { model: MenuItemOptions, where: { isActive: true }, required: false },
      { model: Menu }
    ],
    where: { isActive: true }
  });

  const formattedItems = items.map(item => ({
    id: item.menuItemID,
    code: item.code,
    name: item.name,
    category_id: item.menuID,
    category_name: item.menu?.name || '',
    price: item.price,
    stock: item.stock,
    is_active: item.isActive,
    image_url: item.imageUrl,
    description: item.description,
  }));

  return res.json({ items: formattedItems });
});

const getWeeklyMenu = asyncHandler(async (req, res) => {
  const rows = await WeeklyMenuItems.findAll();
  const byDay = { 1: [], 2: [], 3: [], 4: [], 5: [], 6: [], 7: [] };
  for (const r of rows) {
    if (r.weekday >= 1 && r.weekday <= 7) {
      byDay[r.weekday].push(r.menuItemID);
    }
  }
  return res.json({ week: byDay });
});

const updateWeeklyMenu = [
  validate({
    body: z.object({
      week: z.record(
        z.string(),
        z.array(z.string().min(1).max(10)).default([])
      ),
    }),
  }),
  asyncHandler(async (req, res) => {
    const week = req.body.week;

    await sequelize.transaction(async (t) => {
      await WeeklyMenuItems.destroy({ where: {}, transaction: t });

      for (const [weekdayStr, ids] of Object.entries(week)) {
        const weekday = Number(weekdayStr);
        if (!Number.isInteger(weekday) || weekday < 1 || weekday > 7) continue;
        
        for (const menuItemID of ids) {
          await WeeklyMenuItems.create({ weekday, menuItemID }, { transaction: t });
        }
      }
    });

    return res.json({ ok: true });
  }),
];

const getMenuItem = [
  validate({ params: z.object({ id: z.string().min(1).max(10) }) }),
  asyncHandler(async (req, res) => {
    const item = await MenuItems.findByPk(req.params.id, {
      include: [{ model: MenuItemOptions }, { model: Menu }]
    });
    if (!item) throw notFound('Menu item not found');
    
    const formattedItem = {
      id: item.menuItemID,
      code: item.code,
      name: item.name,
      category_id: item.menuID,
      category_name: item.menu?.name || '',
      price: item.price,
      stock: item.stock,
      is_active: item.isActive,
      image_url: item.imageUrl,
      description: item.description,
    };
    return res.json({ item: formattedItem });
  }),
];

const createMenuItem = [
  validate({
    body: z.object({
      code: z.string().min(2),
      name: z.string().min(2),
      menuID: z.string().min(1).max(10),
      price: z.number().positive(),
      imageUrl: z.string().url().nullable().optional(),
      stock: z.number().int().min(0).optional().default(0),
      description: z.string().optional().default(''),
      isActive: z.boolean().optional().default(true),
    }),
  }),
  asyncHandler(async (req, res) => {
    const item = await MenuItems.create({
      menuItemID: generateID('I', 10),
      ...req.body
    });
    return res.status(201).json({ id: item.menuItemID });
  }),
];

const updateMenuItem = [
  validate({
    params: z.object({ id: z.string().min(1).max(10) }),
    body: z.object({
      code: z.string().min(2),
      name: z.string().min(2),
      menuID: z.string().min(1).max(10),
      price: z.number().positive(),
      imageUrl: z.string().url().nullable().optional(),
      stock: z.number().int().min(0),
      isActive: z.boolean(),
    }),
  }),
  asyncHandler(async (req, res) => {
    const [updated] = await MenuItems.update(req.body, {
      where: { menuItemID: req.params.id }
    });
    if (!updated) throw notFound('Menu item not found');
    return res.json({ ok: true });
  }),
];

const deleteMenuItem = [
  validate({ params: z.object({ id: z.string().min(1).max(10) }) }),
  asyncHandler(async (req, res) => {
    const item = await MenuItems.findByPk(req.params.id);
    if (!item) throw notFound('Menu item not found');

    // Soft delete by deactivating
    item.isActive = false;
    await item.save();
    return res.json({ ok: true, archived: true });
  }),
];

// Delivery Zones -> DeliveryType
const listDeliveryZones = asyncHandler(async (req, res) => {
  const raw = req.query?.includeInactive;
  const includeInactive =
    raw === '1' || raw === 'true' || raw === true;
  const zones = await DeliveryType.findAll({
    ...(includeInactive ? {} : { where: { isActive: true } }),
    order: [['name', 'ASC']],
  });
  return res.json({ zones });
});

const createDeliveryZone = [
  validate({ body: z.object({ name: z.string().min(2), description: z.string().optional() }) }),
  asyncHandler(async (req, res) => {
    const zone = await DeliveryType.create({
      deliveryTypeID: generateID('D', 10),
      name: req.body.name,
      description: req.body.description || '',
      isActive: true,
    });
    return res.status(201).json({ id: zone.deliveryTypeID });
  }),
];

const listMenuItemsAdmin = asyncHandler(async (req, res) => {
  const raw = req.query?.includeInactive;
  const includeInactive =
    raw === '1' || raw === 'true' || raw === true;
  const items = await MenuItems.findAll({
    ...(includeInactive ? {} : { where: { isActive: true } }),
    include: [Menu],
  });
  
  const formattedItems = items.map(item => ({
    id: item.menuItemID,
    code: item.code,
    name: item.name,
    category_id: item.menuID,
    category_name: item.menu?.name || '',
    price: item.price,
    stock: item.stock,
    is_active: item.isActive,
    image_url: item.imageUrl,
    description: item.description,
  }));
  return res.json({ items: formattedItems });
});

const listLowStockMenuItems = asyncHandler(async (req, res) => {
  const threshold = 10; // Could come from settings
  const items = await MenuItems.findAll({
    where: {
      stock: { [Op.lte]: threshold },
      isActive: true
    },
    include: [Menu]
  });
  
  const formattedItems = items.map(item => ({
    id: item.menuItemID,
    code: item.code,
    name: item.name,
    category_id: item.menuID,
    category_name: item.menu?.name || '',
    price: item.price,
    stock: item.stock,
    is_active: item.isActive,
    image_url: item.imageUrl,
    description: item.description,
  }));
  return res.json({ items: formattedItems });
});

const listMenuItemOptions = asyncHandler(async (req, res) => {
  const options = await MenuItemOptions.findAll({
    where: { menuItemID: req.params.id, isActive: true }
  });
  const formattedOptions = options.map(o => ({
    id: o.id,
    menu_item_id: o.menuItemID,
    name: o.name,
    price_delta: o.priceDelta,
    is_active: o.isActive
  }));
  return res.json({ options: formattedOptions });
});

const listMenuItemOptionsAdmin = asyncHandler(async (req, res) => {
  const options = await MenuItemOptions.findAll({
    where: { menuItemID: req.params.id }
  });
  const formattedOptions = options.map(o => ({
    id: o.id,
    menu_item_id: o.menuItemID,
    name: o.name,
    price_delta: o.priceDelta,
    is_active: o.isActive
  }));
  return res.json({ options: formattedOptions });
});

const createMenuItemOption = [
  validate({
    body: z.object({
      name: z.string().min(1),
      price: z.number().min(0),
      isAvailable: z.boolean().optional().default(true),
    })
  }),
  asyncHandler(async (req, res) => {
    const option = await MenuItemOptions.create({
      optionID: generateID('OPT', 10),
      menuItemID: req.params.id,
      ...req.body
    });
    return res.status(201).json({ id: option.optionID });
  }),
];

const updateMenuItemOption = [
  validate({
    body: z.object({
      name: z.string().min(1).optional(),
      price: z.number().min(0).optional(),
      isAvailable: z.boolean().optional(),
    })
  }),
  asyncHandler(async (req, res) => {
    const [updated] = await MenuItemOptions.update(req.body, {
      where: { optionID: req.params.optionId, menuItemID: req.params.id }
    });
    if (!updated) throw notFound('Option not found');
    return res.json({ ok: true });
  }),
];

const deleteMenuItemOption = asyncHandler(async (req, res) => {
  const [updated] = await MenuItemOptions.update(
    { isActive: false },
    { where: { optionID: req.params.optionId, menuItemID: req.params.id } }
  );
  if (!updated) throw notFound('Option not found');
  return res.json({ ok: true });
});

const updateMenuItemStock = [
  validate({ body: z.object({ stock: z.number().int().min(0) }) }),
  asyncHandler(async (req, res) => {
    const [updated] = await MenuItems.update(
      { stock: req.body.stock },
      { where: { menuItemID: req.params.id } }
    );
    if (!updated) throw notFound('Menu item not found');
    return res.json({ ok: true });
  }),
];

const updateDeliveryZone = [
  validate({
    body: z.object({
      name: z.string().min(2).optional(),
      description: z.string().optional(),
      isActive: z.boolean().optional(),
    }),
  }),
  asyncHandler(async (req, res) => {
    const [updated] = await DeliveryType.update(req.body, {
      where: { deliveryTypeID: req.params.id }
    });
    if (!updated) throw notFound('Delivery zone not found');
    return res.json({ ok: true });
  }),
];

const deleteDeliveryZone = asyncHandler(async (req, res) => {
  const zone = await DeliveryType.findByPk(req.params.id);
  if (!zone) throw notFound('Delivery zone not found');
  // Soft delete: orders reference deliveryTypeID (FK) — hard delete would fail.
  zone.isActive = false;
  await zone.save();
  return res.json({ ok: true, archived: true });
});

module.exports = {
  listCategories,
  createCategory,
  listMenuItems,
  listMenuItemsAdmin,
  listLowStockMenuItems,
  getWeeklyMenu,
  updateWeeklyMenu,
  getMenuItem,
  createMenuItem,
  updateMenuItem,
  updateMenuItemStock,
  deleteMenuItem,
  listMenuItemOptions,
  listMenuItemOptionsAdmin,
  createMenuItemOption,
  updateMenuItemOption,
  deleteMenuItemOption,
  listDeliveryZones,
  createDeliveryZone,
  updateDeliveryZone,
  deleteDeliveryZone,
};
