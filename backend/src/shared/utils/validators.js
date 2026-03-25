function isValidEmail(value) {
  return typeof value === 'string' && value.includes('@') && value.length <= 320;
}

function clampInteger(value, min, max, fallback) {
  const numeric = Number(value);
  if (!Number.isFinite(numeric)) {
    return fallback;
  }
  return Math.min(Math.max(Math.round(numeric), min), max);
}

module.exports = {
  isValidEmail,
  clampInteger,
};
