const sequelize = require("../config/db");

const Users        = require("./users")(sequelize);
const Menu         = require("./menu")(sequelize);
const MenuItems    = require("./menu_items")(sequelize);
const PaymentMethods = require("./payment_methods")(sequelize);
const Wallet       = require("./wallet")(sequelize);
const DeliveryType = require("./delivery_type")(sequelize);
const Orders       = require("./orders")(sequelize);
const OrderItems   = require("./order_items")(sequelize);
const Payments     = require("./payments")(sequelize);
const RefreshTokens = require("./refresh_tokens")(sequelize);
const MenuItemOptions = require("./menu_item_options")(sequelize);
const WeeklyMenuItems = require("./weekly_menu_items")(sequelize);
const WalletTransactions = require("./wallet_transactions")(sequelize);
const Deliveries = require("./deliveries")(sequelize);
const Reviews = require("./reviews")(sequelize);
const TimeSlots = require("./time_slots")(sequelize);
const Settings = require("./settings")(sequelize);
const UserDeviceTokens = require("./user_device_tokens")(sequelize);

// Menu <-> MenuItems
Menu.hasMany(MenuItems,     { foreignKey: "menuID" });
MenuItems.belongsTo(Menu,   { foreignKey: "menuID" });

// Users <-> Wallet (1-1)
Users.hasOne(Wallet,        { foreignKey: "userID" });
Wallet.belongsTo(Users,     { foreignKey: "userID" });

// Users <-> Orders
Users.hasMany(Orders,       { foreignKey: "userID" });
Orders.belongsTo(Users,     { foreignKey: "userID" });

// DeliveryType <-> Orders
DeliveryType.hasMany(Orders,  { foreignKey: "deliveryTypeID" });
Orders.belongsTo(DeliveryType,{ foreignKey: "deliveryTypeID" });

// Orders <-> OrderItems <-> MenuItems (many-to-many via order_items)
Orders.hasMany(OrderItems,    { foreignKey: "orderID" });
OrderItems.belongsTo(Orders,  { foreignKey: "orderID" });

MenuItems.hasMany(OrderItems,    { foreignKey: "menuItemID" });
OrderItems.belongsTo(MenuItems,  { foreignKey: "menuItemID" });

// Orders <-> Payments
Orders.hasMany(Payments,      { foreignKey: "orderID" });
Payments.belongsTo(Orders,    { foreignKey: "orderID" });

// PaymentMethods <-> Payments
PaymentMethods.hasMany(Payments,  { foreignKey: "paymentMethodID" });
Payments.belongsTo(PaymentMethods,{ foreignKey: "paymentMethodID" });

// Wallet <-> Payments
Wallet.hasMany(Payments,    { foreignKey: "walletID" });
Payments.belongsTo(Wallet,  { foreignKey: "walletID" });

// Users <-> RefreshTokens
Users.hasMany(RefreshTokens, { foreignKey: "userID" });
RefreshTokens.belongsTo(Users, { foreignKey: "userID" });

// MenuItems <-> MenuItemOptions
MenuItems.hasMany(MenuItemOptions, { foreignKey: "menuItemID" });
MenuItemOptions.belongsTo(MenuItems, { foreignKey: "menuItemID" });

// MenuItems <-> WeeklyMenuItems
MenuItems.hasMany(WeeklyMenuItems, { foreignKey: "menuItemID" });
WeeklyMenuItems.belongsTo(MenuItems, { foreignKey: "menuItemID" });

// Users <-> WalletTransactions
Users.hasMany(WalletTransactions, { foreignKey: "userID" });
WalletTransactions.belongsTo(Users, { foreignKey: "userID" });

// Orders <-> Deliveries
Orders.hasOne(Deliveries, { foreignKey: "orderID" });
Deliveries.belongsTo(Orders, { foreignKey: "orderID" });

// Users <-> Deliveries (Assigned to)
Users.hasMany(Deliveries, { foreignKey: "assignedTo", as: 'DeliveredBy' });
Deliveries.belongsTo(Users, { foreignKey: "assignedTo", as: 'Livreur' });

// Orders <-> Reviews
Orders.hasOne(Reviews, { foreignKey: "orderID" });
Reviews.belongsTo(Orders, { foreignKey: "orderID" });

// Users <-> Reviews
Users.hasMany(Reviews, { foreignKey: "userID" });
Reviews.belongsTo(Users, { foreignKey: "userID" });

// Orders <-> TimeSlots
TimeSlots.hasMany(Orders, { foreignKey: "timeSlotID" });
Orders.belongsTo(TimeSlots, { foreignKey: "timeSlotID" });

// Users <-> UserDeviceTokens
Users.hasMany(UserDeviceTokens, { foreignKey: "userID" });
UserDeviceTokens.belongsTo(Users, { foreignKey: "userID" });

module.exports = {
  sequelize,
  Users,
  Menu,
  MenuItems,
  PaymentMethods,
  Wallet,
  DeliveryType,
  Orders,
  OrderItems,
  Payments,
  RefreshTokens,
  MenuItemOptions,
  WeeklyMenuItems,
  WalletTransactions,
  Deliveries,
  Reviews,
  TimeSlots,
  Settings,
  UserDeviceTokens,
};
