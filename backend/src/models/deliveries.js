const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("deliveries", {
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
    orderID: { type: DataTypes.STRING(10), allowNull: false, unique: true },
    status: { type: DataTypes.STRING(50), allowNull: false, defaultValue: 'pending' },
    assignedTo: { type: DataTypes.STRING(36), allowNull: true },
  }, { timestamps: true });
};
