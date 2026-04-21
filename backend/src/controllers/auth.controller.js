const bcrypt = require('bcryptjs');
const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { badRequest, unauthorized } = require('../utils/errors');
const { signAccessToken } = require('../config/jwt');
const { Users, RefreshTokens, sequelize } = require('../models');
const { generateID, sha256Hex, generateToken } = require('../utils/crypto');

const registerSchema = {
  body: z.object({
    name: z.string().min(2),
    email: z.string().email(),
    password: z.string().min(6),
  }),
};

const loginSchema = {
  body: z.object({
    email: z.string().email(),
    password: z.string().min(1),
  }),
};

const refreshSchema = {
  body: z.object({ refreshToken: z.string().min(10) }),
};

const logoutSchema = {
  body: z.object({ refreshToken: z.string().min(10) }),
};

const register = [
  validate(registerSchema),
  asyncHandler(async (req, res) => {
    const { name, email, password } = req.body;

    const existing = await Users.findOne({ where: { email } });
    if (existing) throw badRequest('Email already exists');

    const passwordHash = await bcrypt.hash(password, 10);
    
    const user = await Users.create({
      userID: generateID('U', 10),
      name,
      email,
      password: passwordHash,
      role: 'student',
      tickets: 10
    });

    const token = signAccessToken({ id: user.userID, role: user.role });
    
    // Issue refresh token
    const refreshToken = generateToken();
    const expiresAt = new Date();
    expiresAt.setDate(expiresAt.getDate() + 30);
    
    await RefreshTokens.create({
      userID: user.userID,
      tokenHash: sha256Hex(refreshToken),
      expiresAt
    });

    return res.status(201).json({ 
      user: {
        id: user.userID,
        name: user.name,
        email: user.email,
        role: user.role,
        tickets: user.tickets
      }, 
      token, 
      refreshToken 
    });
  }),
];

const login = [
  validate(loginSchema),
  asyncHandler(async (req, res) => {
    const { email, password } = req.body;

    const user = await Users.findOne({ where: { email } });
    if (!user) throw unauthorized('Invalid credentials');

    const ok = await bcrypt.compare(password, user.password);
    if (!ok) throw unauthorized('Invalid credentials');

    const token = signAccessToken({ id: user.userID, role: user.role });
    
    // Issue refresh token
    const refreshToken = generateToken();
    const expiresAt = new Date();
    expiresAt.setDate(expiresAt.getDate() + 30);
    
    await RefreshTokens.create({
      userID: user.userID,
      tokenHash: sha256Hex(refreshToken),
      expiresAt
    });

    const safeUser = {
      id: user.userID,
      name: user.name,
      email: user.email,
      tickets: user.tickets,
      role: user.role,
    };

    return res.json({ user: safeUser, token, refreshToken });
  }),
];

const refresh = [
  validate(refreshSchema),
  asyncHandler(async (req, res) => {
    const { refreshToken } = req.body;
    const tokenHash = sha256Hex(refreshToken);

    const existing = await RefreshTokens.findOne({ 
      where: { 
        tokenHash,
        revokedAt: null
      } 
    });

    if (!existing || existing.expiresAt < new Date()) {
      throw unauthorized('Invalid refresh token');
    }

    // Revoke old token
    existing.revokedAt = new Date();
    await existing.save();

    const user = await Users.findByPk(existing.userID);
    if (!user) throw unauthorized('Invalid refresh token');

    const token = signAccessToken({ id: user.userID, role: user.role });
    
    // Issue NEW refresh token
    const newRefreshToken = generateToken();
    const expiresAt = new Date();
    expiresAt.setDate(expiresAt.getDate() + 30);
    
    await RefreshTokens.create({
      userID: user.userID,
      tokenHash: sha256Hex(newRefreshToken),
      expiresAt
    });

    return res.json({ token, refreshToken: newRefreshToken });
  }),
];

const logout = [
  validate(logoutSchema),
  asyncHandler(async (req, res) => {
    const { refreshToken } = req.body;
    const tokenHash = sha256Hex(refreshToken);
    
    await RefreshTokens.update(
      { revokedAt: new Date() },
      { where: { tokenHash } }
    );
    
    return res.json({ ok: true });
  }),
];

const me = asyncHandler(async (req, res) => {
  const user = await Users.findByPk(req.user.id);
  if (!user) throw unauthorized();
  return res.json({ 
    user: {
      id: user.userID,
      name: user.name,
      email: user.email,
      role: user.role,
      tickets: user.tickets
    } 
  });
});

module.exports = {
  register,
  login,
  me,
  refresh,
  logout,
};
