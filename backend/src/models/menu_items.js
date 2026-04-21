const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("menu_items", {
    menuItemID: { type: DataTypes.STRING(10), primaryKey: true },
    menuID: { type: DataTypes.STRING(10), allowNull: false },
    name: { type: DataTypes.STRING(50), allowNull: false },
    description: { type: DataTypes.STRING(255) },
    price: { type: DataTypes.DECIMAL(10, 2), allowNull: false },
    code: { type: DataTypes.STRING(50), allowNull: false, unique: true },
    imageUrl: { type: DataTypes.STRING(500), allowNull: true },
    stock: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 0 },
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
  }, { timestamps: true });
};
