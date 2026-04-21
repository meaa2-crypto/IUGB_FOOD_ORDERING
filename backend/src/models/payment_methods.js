const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("payment_methods", {
    paymentMethodID: { type: DataTypes.STRING(10), primaryKey: true },
    name: { type: DataTypes.STRING(50), allowNull: false },
    description: { type: DataTypes.STRING(255) },
  }, { timestamps: false });
};
