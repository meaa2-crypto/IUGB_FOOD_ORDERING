function getEnv(name, { required = true, defaultValue } = {}) {
  const value = process.env[name];
  if ((value === undefined || value === '') && required && defaultValue === undefined) {
    throw new Error(`Missing env var: ${name}`);
  }
  if (value === undefined || value === '') return defaultValue;
  return value;
}

module.exports = {
  getEnv,
};
