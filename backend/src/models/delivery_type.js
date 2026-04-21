const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("delivery_type", {
    deliveryTypeID: { type: DataTypes.STRING(10), primaryKey: true },
    name: { type: DataTypes.STRING(50), allowNull: false },
    description: { type: DataTypes.STRING(255) },
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true, field: "isActive" },
  }, { timestamps: false });
};
