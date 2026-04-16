const serverless = require('serverless-http');

const { createRuntime } = require('./runtime');

let runtime;
let cachedHandler;

function getRuntime() {
  if (!runtime) {
    runtime = createRuntime();
  }

  return runtime;
}

function createServerlessHandler(options = {}) {
  return serverless(getRuntime().app, options);
}

async function handler(event, context) {
  if (context) {
    context.callbackWaitsForEmptyEventLoop = false;
  }

  if (!cachedHandler) {
    cachedHandler = createServerlessHandler();
  }

  return cachedHandler(event, context);
}

async function closeRuntime() {
  if (!runtime) {
    return;
  }

  await runtime.close();
  runtime = undefined;
  cachedHandler = undefined;
}

module.exports = {
  handler,
  createServerlessHandler,
  getRuntime,
  closeRuntime,
};
