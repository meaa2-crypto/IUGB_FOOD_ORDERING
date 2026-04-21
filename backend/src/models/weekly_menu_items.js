const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("weekly_menu_items", {
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
    weekday: { type: DataTypes.INTEGER, allowNull: false },
    menuItemID: { type: DataTypes.STRING(10), allowNull: false },
  }, { timestamps: true });
};
