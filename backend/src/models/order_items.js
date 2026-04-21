const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("order_items", {
    orderItemID: { type: DataTypes.STRING(10), primaryKey: true },
    orderID: { type: DataTypes.STRING(10), allowNull: false },
    menuItemID: { type: DataTypes.STRING(10), allowNull: false },
    quantity: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 1 },
    unit_price: { type: DataTypes.DECIMAL(10, 2), allowNull: false },
  }, { timestamps: false });
};
