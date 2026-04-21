const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("payments", {
    paymentID: { type: DataTypes.STRING(10), primaryKey: true },
    amount: { type: DataTypes.DECIMAL(10, 2), allowNull: false },
    paymentMethodID: { type: DataTypes.STRING(10), allowNull: false },
    walletID: { type: DataTypes.STRING(10) },
    status: { type: DataTypes.STRING(25), allowNull: false, defaultValue: "pending" },
    orderID: { type: DataTypes.STRING(10), allowNull: false },
  }, { timestamps: true });
};
