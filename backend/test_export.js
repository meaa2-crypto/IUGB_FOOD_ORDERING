const { sequelize } = require('./src/models');
const { QueryTypes } = require('sequelize');

async function test() {
  try {
    const rows = await sequelize.query(
      `SELECT
        o.orderID                                        AS 'ID Commande',
        u.name                                           AS 'Client',
        u.email                                          AS 'Email',
        o.status                                         AS 'Statut',
        o.totalPrice                                     AS 'Total (XOF)',
        dt.name                                          AS 'Type livraison',
        CONCAT(ts.startTime,' - ',ts.endTime)            AS 'Créneau',
        pm.name                                          AS 'Méthode paiement',
        p.status                                         AS 'Statut paiement',
        DATE_FORMAT(o.createdAt,'%d/%m/%Y %H:%i')        AS 'Date/Heure'
      FROM orders o
      JOIN users u          ON u.userID          = o.userID
      JOIN delivery_type dt ON dt.deliveryTypeID = o.deliveryTypeID
      LEFT JOIN time_slots ts  ON ts.id          = o.timeSlotID
      LEFT JOIN payments p     ON p.orderID      = o.orderID
      LEFT JOIN payment_methods pm ON pm.paymentMethodID = p.paymentMethodID
      ORDER BY o.createdAt DESC
      LIMIT 5`,
      { type: QueryTypes.SELECT }
    );
    console.log('✅ SQL OK - rows:', rows.length);
    if (rows[0]) console.log('Colonnes:', Object.keys(rows[0]).join(', '));
    if (rows[0]) console.log('Sample row:', JSON.stringify(rows[0]));
  } catch (e) {
    console.error('❌ ERROR:', e.message);
  } finally {
    await sequelize.close();
  }
}
test();
