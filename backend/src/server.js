const { createRuntime } = require('./runtime');

function startServer() {
  const runtime = createRuntime();
  const { app, container } = runtime;

  const server = app.listen(container.env.port, container.env.host, () => {
    console.log(`Server listening on ${container.env.host}:${container.env.port}`);
  });

  async function shutdown() {
    server.close(async () => {
      await runtime.close();
      process.exit(0);
    });
  }

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);

  return {
    ...runtime,
    server,
    shutdown,
  };
}

if (require.main === module) {
  startServer();
}

module.exports = { startServer };
