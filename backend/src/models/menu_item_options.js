const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("menu_item_options", {
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
    menuItemID: { type: DataTypes.STRING(10), allowNull: false },
    name: { type: DataTypes.STRING(120), allowNull: false },
    priceDelta: { type: DataTypes.DECIMAL(10, 2), allowNull: false, defaultValue: 0 },
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
  }, { timestamps: true });
};
