const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("user_device_tokens", {
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
    userID: { type: DataTypes.STRING(36), allowNull: false },
    token: { type: DataTypes.STRING(255), allowNull: false, unique: true },
    platform: { type: DataTypes.STRING(20), allowNull: true },
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
    lastSeenAt: { type: DataTypes.DATE, defaultValue: DataTypes.NOW },
  }, { timestamps: true });
};
