const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("wallet_transactions", {
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
    userID: { type: DataTypes.STRING(36), allowNull: false },
    type: { type: DataTypes.ENUM('topup', 'debit'), allowNull: false },
    amount: { type: DataTypes.DECIMAL(10, 2), allowNull: false },
    orderID: { type: DataTypes.STRING(10), allowNull: true },
  }, { timestamps: true });
};
