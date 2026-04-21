const { DataTypes } = require("sequelize");

module.exports = (sequelize) => {
  return sequelize.define("users", {
    userID: { type: DataTypes.STRING(36), primaryKey: true },
    name: { type: DataTypes.STRING(50), allowNull: false },
    email: { type: DataTypes.STRING(100), allowNull: false, unique: true },
    password: { type: DataTypes.STRING(255), allowNull: false },
    role: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'student' },
    tickets: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 10 },
  }, { timestamps: true });
};
