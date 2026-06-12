const fs = require('fs');
const path = require('path');

const rootDir = path.join(__dirname, '..');
const srcDir = path.join(rootDir, 'src');
const mlDir = path.join(rootDir, 'ml');
const distDir = path.join(rootDir, 'dist');

function readServerMode() {
  const arg = process.argv.slice(2).find((item) => item.startsWith('--server-mode='));
  const rawValue = (arg ? arg.split('=')[1] : process.env.SERVER_MODE || 'off').toLowerCase();

  if (['on', 'true', '1'].includes(rawValue)) {
    return true;
  }

  if (['off', 'false', '0'].includes(rawValue)) {
    return false;
  }

  throw new Error(`Invalid server mode "${rawValue}". Use on or off.`);
}

function writeIndex({ serverMode }) {
  const content = serverMode
    ? `'use strict';

const { startServer } = require('./src/server');

module.exports = {
  mode: 'server',
  serverMode: true,
  startServer,
};

if (require.main === module) {
  startServer();
}
`
    : `'use strict';

const {
  handler,
  createServerlessHandler,
  getRuntime,
  closeRuntime,
} = require('./src/serverless');

module.exports = {
  mode: 'serverless',
  serverMode: false,
  handler,
  createServerlessHandler,
  getRuntime,
  closeRuntime,
};
`;

  fs.writeFileSync(path.join(distDir, 'index.js'), content);
}

function writePackageJson({ serverMode }) {
  const packageJson = JSON.parse(fs.readFileSync(path.join(rootDir, 'package.json'), 'utf8'));
  const distPackageJson = {
    name: `${packageJson.name}-${serverMode ? 'server' : 'serverless'}`,
    version: packageJson.version,
    private: true,
    type: packageJson.type,
    main: 'index.js',
    scripts: {
      start: 'node index.js',
    },
    dependencies: packageJson.dependencies,
    optionalDependencies: packageJson.optionalDependencies,
  };

  fs.writeFileSync(
    path.join(distDir, 'package.json'),
    `${JSON.stringify(distPackageJson, null, 2)}\n`,
  );
}

function writeBuildInfo({ serverMode }) {
  const buildInfo = {
    serverMode,
    mode: serverMode ? 'server' : 'serverless',
    builtAt: new Date().toISOString(),
    entrypoint: 'index.js',
  };

  fs.writeFileSync(
    path.join(distDir, 'build-info.json'),
    `${JSON.stringify(buildInfo, null, 2)}\n`,
  );
}

function build() {
  const serverMode = readServerMode();

  fs.rmSync(distDir, { recursive: true, force: true });
  fs.mkdirSync(distDir, { recursive: true });
  fs.cpSync(srcDir, path.join(distDir, 'src'), { recursive: true });
  if (fs.existsSync(mlDir)) {
    fs.cpSync(mlDir, path.join(distDir, 'ml'), { recursive: true });
  }

  writeIndex({ serverMode });
  writePackageJson({ serverMode });
  writeBuildInfo({ serverMode });

  console.log(`Build complete: server mode ${serverMode ? 'on' : 'off'} (${path.relative(rootDir, distDir)})`);
}

build();
