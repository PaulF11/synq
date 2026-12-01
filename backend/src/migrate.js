const crypto = require('node:crypto');
const dotenv = require('dotenv');
const fs = require('node:fs');
const path = require('node:path');
const mysql = require('mysql2/promise');

const migrationDirectory = path.resolve(__dirname, '../migrations');
const migrationConfigPath = path.resolve(__dirname, '../.env.migrate');
const runtimeConfigPath = path.resolve(__dirname, '../.env');
const expectedDatabase = 'defaultdb';

function loadMigrationConfig() {
  let migrationConfig;
  try {
    migrationConfig = dotenv.parse(fs.readFileSync(migrationConfigPath));
  } catch (error) {
    if (error.code === 'ENOENT') {
      throw new Error('Copy backend/.env.migrate.example to backend/.env.migrate and configure the temporary migration account');
    }
    throw new Error('Could not read backend/.env.migrate');
  }

  const requiredSettings = [
    'SYNQ_MIGRATION_DB_HOST',
    'SYNQ_MIGRATION_DB_PORT',
    'SYNQ_MIGRATION_DB_NAME',
    'SYNQ_MIGRATION_DB_USER',
    'SYNQ_MIGRATION_DB_PASSWORD',
    'SYNQ_MIGRATION_DB_SSL',
    'SYNQ_MIGRATION_DB_SSL_CA_PATH',
  ];
  const passwordPlaceholder = '<set this locally; do not share it>';
  if (requiredSettings.some((key) =>
    !migrationConfig[key] || migrationConfig[key] === passwordPlaceholder)) {
    throw new Error('Complete all settings in backend/.env.migrate before running migrations');
  }

  const database = migrationConfig.SYNQ_MIGRATION_DB_NAME;
  if (database !== expectedDatabase) {
    throw new Error(`Refusing to migrate unexpected database: ${database}`);
  }
  if (migrationConfig.SYNQ_MIGRATION_DB_SSL !== 'true') {
    throw new Error('Migration connections must use verified TLS');
  }

  let runtimeUser = process.env.DB_USER || process.env.MYSQL_USER;
  try {
    const runtimeConfig = dotenv.parse(fs.readFileSync(runtimeConfigPath));
    runtimeUser = runtimeConfig.DB_USER || runtimeConfig.MYSQL_USER || runtimeUser;
  } catch (error) {
    if (error.code !== 'ENOENT') throw new Error('Could not read backend/.env');
  }
  if (runtimeUser && migrationConfig.SYNQ_MIGRATION_DB_USER === runtimeUser) {
    throw new Error('The migration account must be separate from the runtime database account');
  }

  const caPath = path.isAbsolute(migrationConfig.SYNQ_MIGRATION_DB_SSL_CA_PATH)
    ? migrationConfig.SYNQ_MIGRATION_DB_SSL_CA_PATH
    : path.resolve(path.dirname(migrationConfigPath), migrationConfig.SYNQ_MIGRATION_DB_SSL_CA_PATH);
  let ca;
  try {
    ca = fs.readFileSync(caPath);
  } catch {
    throw new Error('The migration CA certificate is missing or unreadable');
  }

  const port = Number(migrationConfig.SYNQ_MIGRATION_DB_PORT);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('SYNQ_MIGRATION_DB_PORT must be a valid TCP port');
  }
  return {
    database,
    host: migrationConfig.SYNQ_MIGRATION_DB_HOST,
    port,
    user: migrationConfig.SYNQ_MIGRATION_DB_USER,
    password: migrationConfig.SYNQ_MIGRATION_DB_PASSWORD,
    ssl: { ca, rejectUnauthorized: true },
  };
}

async function migrate(connectionConfig = loadMigrationConfig()) {
  const { database, host, port, user, password, ssl } = connectionConfig;
  if (database !== expectedDatabase) {
    throw new Error(`Refusing to migrate unexpected database: ${database}`);
  }
  if (!host) throw new Error('Migration database host is not configured');
  const connection = await mysql.createConnection({
    host,
    port,
    user,
    password,
    database,
    multipleStatements: true,
    ssl,
  });

  let migrationLock = false;
  try {
    const [identityRows] = await connection.query('SELECT DATABASE() AS database_name');
    if (identityRows[0]?.database_name !== expectedDatabase) {
      throw new Error('Connected database does not match the expected SYNQ database');
    }

    const [lockRows] = await connection.query("SELECT GET_LOCK('synq_migrations', 30) AS lock_acquired");
    migrationLock = Number(lockRows[0]?.lock_acquired) === 1;
    if (!migrationLock) throw new Error('Could not acquire the SYNQ migration lock');

    const [tables] = await connection.execute(
      `SELECT TABLE_NAME
       FROM INFORMATION_SCHEMA.TABLES
       WHERE TABLE_SCHEMA = DATABASE()
         AND TABLE_NAME LIKE 'synq!_%' ESCAPE '!'
       ORDER BY TABLE_NAME`,
    );
    const existingSynqTables = tables.map((row) => row.TABLE_NAME);
    console.log(`Existing SYNQ-owned tables: ${existingSynqTables.join(', ') || '(none)'}`);

    const trackingTableExists = existingSynqTables.includes('synq_schema_migrations');
    if (!trackingTableExists && existingSynqTables.length > 0) {
      throw new Error(
        'Untracked SYNQ-owned tables already exist; inspect them before applying migrations',
      );
    }

    await connection.query(
      `CREATE TABLE IF NOT EXISTS synq_schema_migrations (
        migration_name VARCHAR(255) PRIMARY KEY,
        checksum CHAR(64) NOT NULL,
        applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
      ) ENGINE=InnoDB`,
    );

    const migrationFiles = fs.readdirSync(migrationDirectory)
      .filter((name) => name.endsWith('.sql'))
      .sort();
    for (const migrationName of migrationFiles) {
      const sql = fs.readFileSync(path.join(migrationDirectory, migrationName), 'utf8');
      const checksum = crypto.createHash('sha256').update(sql).digest('hex');
      const [appliedRows] = await connection.execute(
        'SELECT checksum FROM synq_schema_migrations WHERE migration_name = ?',
        [migrationName],
      );
      if (appliedRows.length > 0) {
        if (appliedRows[0].checksum !== checksum) {
          throw new Error(`Applied migration checksum changed: ${migrationName}`);
        }
        console.log(`Already applied: ${migrationName}`);
        continue;
      }

      await connection.query(sql);
      await connection.execute(
        'INSERT INTO synq_schema_migrations (migration_name, checksum) VALUES (?, ?)',
        [migrationName, checksum],
      );
      console.log(`Applied: ${migrationName}`);
    }
    console.log('SYNQ MySQL migrations complete.');
  } finally {
    try {
      if (migrationLock) {
        await connection.query("SELECT RELEASE_LOCK('synq_migrations')");
      }
    } finally {
      await connection.end();
    }
  }
}

if (require.main === module) {
  migrate().catch((error) => {
    console.error(`Migration failed: ${error.code || error.message}`);
    process.exitCode = 1;
  });
}

module.exports = { loadMigrationConfig, migrate };
