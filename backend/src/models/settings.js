const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("settings", {
    key: { type: DataTypes.STRING(100), primaryKey: true },
    value: { type: DataTypes.STRING(255), allowNull: false },
  }, { timestamps: true });
};
