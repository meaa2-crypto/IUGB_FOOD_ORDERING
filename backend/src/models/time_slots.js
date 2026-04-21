const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("time_slots", {
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
    startTime: { type: DataTypes.TIME, allowNull: false },
    endTime: { type: DataTypes.TIME, allowNull: false },
    capacity: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 10 },
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
  }, { timestamps: false });
};
