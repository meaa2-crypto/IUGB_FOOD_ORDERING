const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("orders", {
    orderID: { type: DataTypes.STRING(10), primaryKey: true },
    userID: { type: DataTypes.STRING(36), allowNull: false },
    status: { type: DataTypes.STRING(20), allowNull: false, defaultValue: "pending" },
    deliveryTypeID: { type: DataTypes.STRING(10), allowNull: false },
    totalPrice: { type: DataTypes.DECIMAL(10, 2), allowNull: false, defaultValue: 0 },
    timeSlotID: { type: DataTypes.INTEGER, allowNull: true },
  }, { timestamps: true });
};
