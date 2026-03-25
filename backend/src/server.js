const { createContainer } = require('./bootstrap/container');
const { createApp } = require('./bootstrap/createApp');

const container = createContainer();
const app = createApp(container);

const server = app.listen(container.env.port, container.env.host, () => {
  console.log(`Server listening on ${container.env.host}:${container.env.port}`);
});

async function shutdown() {
  server.close(async () => {
    await container.db.close();
    process.exit(0);
  });
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
