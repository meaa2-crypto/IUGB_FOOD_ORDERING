const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("reviews", {
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
    userID: { type: DataTypes.STRING(36), allowNull: false },
    orderID: { type: DataTypes.STRING(10), allowNull: false, unique: true },
    rating: { type: DataTypes.INTEGER, allowNull: false },
    comment: { type: DataTypes.TEXT, allowNull: true },
  }, { timestamps: true });
};
