const { io } = require('socket.io-client');

const token = process.argv[2];
const orderId = process.argv[3] ? Number(process.argv[3]) : 1;

if (!token) {
  process.stderr.write('Usage: node scripts/socket-test.js <JWT_TOKEN> [orderId]\n');
  process.exit(1);
}

const socket = io('http://localhost:5000', {
  auth: { token },
});

socket.on('connect', () => {
  process.stdout.write(`connected ${socket.id}\n`);
  socket.emit('join.order', orderId);
});

socket.on('connect_error', (e) => {
  process.stdout.write(`connect_error ${e.message}\n`);
});

socket.on('order.updated', (d) => process.stdout.write(`order.updated ${JSON.stringify(d)}\n`));
socket.on('payment.updated', (d) => process.stdout.write(`payment.updated ${JSON.stringify(d)}\n`));
socket.on('delivery.updated', (d) => process.stdout.write(`delivery.updated ${JSON.stringify(d)}\n`));
