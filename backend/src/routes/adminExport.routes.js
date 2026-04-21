const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const sequelize = require('../config/db');
const { QueryTypes } = require('sequelize');

router.get('/admin/export/csv', auth, requireRole(['admin', 'staff']), async (req, res) => {
  const period = String(req.query.period || 'today').toLowerCase();

  const dateFilter =
    {
      today: "DATE(o.createdAt) = CURDATE()",
      week:  "o.createdAt >= DATE_SUB(NOW(), INTERVAL 7 DAY)",
      month: "o.createdAt >= DATE_SUB(NOW(), INTERVAL 30 DAY)",
    }[period] || "DATE(o.createdAt) = CURDATE()";

  try {
    const orders = await sequelize.query(
      `SELECT
        o.orderID                                        AS 'Order ID',
        u.name                                           AS 'Customer',
        u.email                                          AS 'Email',
        o.status                                         AS 'Status',
        o.totalPrice                                     AS 'Total (XOF)',
        dt.name                                          AS 'Delivery Type',
        CONCAT(ts.startTime,' - ',ts.endTime)            AS 'Time Slot',
        pm.name                                          AS 'Payment Method',
        p.status                                         AS 'Payment Status',
        DATE_FORMAT(o.createdAt,'%d/%m/%Y %H:%i')        AS 'Date/Time'
      FROM orders o
      JOIN users u         ON u.userID          = o.userID
      JOIN delivery_type dt ON dt.deliveryTypeID = o.deliveryTypeID
      LEFT JOIN time_slots ts ON ts.id           = o.timeSlotID
      LEFT JOIN payments p    ON p.orderID       = o.orderID
      LEFT JOIN payment_methods pm ON pm.paymentMethodID = p.paymentMethodID
      WHERE ${dateFilter}
      ORDER BY o.createdAt DESC`,
      { type: QueryTypes.SELECT }
    );

    if (!orders || orders.length === 0) {
      return res.status(404).json({ message: 'No orders found for this period.' });
    }

    const headers = Object.keys(orders[0]);
    const csvRows = [
      headers.join(';'),
      ...orders.map((row) =>
        headers
          .map((h) => {
            const val = row[h] ?? '';
            const str = String(val).replace(/"/g, '""');
            return str.includes(';') || str.includes('"') || str.includes('\n')
              ? `"${str}"`
              : str;
          })
          .join(';')
      ),
    ];

    const csv = csvRows.join('\n');
    const filename = `orders_iugb_${period}_${_dateStamp()}.csv`;

    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
    res.setHeader('Access-Control-Expose-Headers', 'Content-Disposition');

    return res.send('\uFEFF' + csv);
  } catch (err) {
    console.error('[admin/export/csv]', err);
    return res.status(500).json({ message: 'Export error: ' + err.message });
  }
});

function _dateStamp() {
  return new Date().toISOString().slice(0, 10).replace(/-/g, '');
}

module.exports = router;
