const asyncHandler = require('../utils/asyncHandler');
const { Users } = require('../models');
const { notFound } = require('../utils/errors');

const listUsers = asyncHandler(async (req, res) => {
  const users = await Users.findAll({
    attributes: ['userID', 'name', 'email', 'role', 'tickets']
  });
  return res.json({ users });
});

const getUser = asyncHandler(async (req, res) => {
  const user = await Users.findByPk(req.params.id, {
    attributes: ['userID', 'name', 'email', 'role', 'tickets']
  });
  if (!user) throw notFound('User not found');
  return res.json({ user });
});

const getUserByEmail = asyncHandler(async (req, res) => {
  const { email } = req.query;
  if (!email) throw new Error('Email is required');
  const user = await Users.findOne({
    where: { email },
    attributes: ['userID', 'name', 'email', 'role', 'tickets']
  });
  if (!user) throw notFound('User not found');
  return res.json({ user });
});

const patchRole = asyncHandler(async (req, res) => {
  const { role } = req.body;
  const user = await Users.findByPk(req.params.id);
  if (!user) throw notFound('User not found');
  
  user.role = role;
  await user.save();
  
  return res.json({ ok: true, user });
});

const patchTickets = asyncHandler(async (req, res) => {
  const { tickets } = req.body;
  const user = await Users.findByPk(req.params.id);
  if (!user) throw notFound('User not found');
  
  user.tickets = tickets;
  await user.save();
  
  return res.json({ ok: true, user });
});

module.exports = {
  listUsers,
  getUser,
  getUserByEmail,
  patchRole,
  patchTickets,
};
