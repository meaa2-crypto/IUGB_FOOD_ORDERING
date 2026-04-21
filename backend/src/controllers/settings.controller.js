const asyncHandler = require('../utils/asyncHandler');
const { Settings } = require('../models');
const { notFound, forbidden } = require('../utils/errors');

const getLowStockThreshold = asyncHandler(async (req, res) => {
  const setting = await Settings.findByPk('low_stock_threshold');
  return res.json({ value: setting ? Number(setting.value) : 10 });
});

const updateLowStockThreshold = asyncHandler(async (req, res) => {
  if (req.user.role !== 'admin' && req.user.role !== 'staff') throw forbidden();
  const { value } = req.body;
  await Settings.upsert({
    key: 'low_stock_threshold',
    value: String(value)
  });
  return res.json({ ok: true });
});

const getSetting = asyncHandler(async (req, res) => {
  const setting = await Settings.findByPk(req.params.key);
  if (!setting) throw notFound('Setting not found');
  return res.json({ key: setting.key, value: setting.value });
});

const updateSetting = asyncHandler(async (req, res) => {
  if (req.user.role !== 'admin') throw forbidden();
  const [setting] = await Settings.upsert({
    key: req.params.key,
    value: req.body.value
  });
  return res.json({ ok: true });
});

module.exports = {
  getLowStockThreshold,
  updateLowStockThreshold,
  getSetting,
  updateSetting,
};
