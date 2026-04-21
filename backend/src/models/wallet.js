const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("wallet", {
    walletID: { type: DataTypes.STRING(10), primaryKey: true },
    userID: { type: DataTypes.STRING(36), allowNull: false, unique: true },
    balance: { type: DataTypes.DECIMAL(10, 2), allowNull: false, defaultValue: 0.00 },
    code_bar: { type: DataTypes.STRING(255) },
  }, { timestamps: false });
};
