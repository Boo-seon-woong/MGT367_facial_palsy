const { createContainer } = require('./bootstrap/container');
const { createApp } = require('./bootstrap/createApp');

function createRuntime() {
  const container = createContainer();
  const app = createApp(container);

  async function close() {
    await container.db.close();
  }

  return {
    app,
    container,
    close,
  };
}

module.exports = { createRuntime };
