const http = require('http');

require('./src/config/envBootstrap');

const createApp = require('./src/app');
const { initSocket } = require('./src/config/socket');

const PORT = process.env.PORT || 5000;

const app = createApp();
const server = http.createServer(app);

initSocket(server, app);

server.listen(PORT, () => {
  console.log(`Backend listening on port ${PORT}`);
});
