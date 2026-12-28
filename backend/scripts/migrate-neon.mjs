import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { neon } from '@neondatabase/serverless';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const backendRoot = path.resolve(__dirname, '..');
const repoRoot = path.resolve(backendRoot, '..');

function loadEnvFile(filePath) {
  if (!fs.existsSync(filePath)) return;
  const content = fs.readFileSync(filePath, 'utf8');
  for (const line of content.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    let val = trimmed.slice(eq + 1).trim();
    if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) {
      val = val.slice(1, -1);
    }
    if (!process.env[key]) {
      process.env[key] = val;
    }
  }
}

loadEnvFile(path.join(backendRoot, '.env.local'));
loadEnvFile(path.join(backendRoot, '.env'));
loadEnvFile(path.join(repoRoot, '.env.local'));
loadEnvFile(path.join(repoRoot, '.env'));

// Always use direct (unpooled) connection string for schema migrations.
const migrationUrl = process.env.DATABASE_URL_UNPOOLED || process.env.DATABASE_URL;
if (!migrationUrl) {
  console.error('ERROR: DATABASE_URL_UNPOOLED (or DATABASE_URL) is not set.');
  process.exit(1);
}

const isPooled = migrationUrl.includes('-pooler.');
if (isPooled) {
  console.warn('WARNING: Connection URL looks pooled (-pooler). Prefer DATABASE_URL_UNPOOLED for migrations.');
}

const schemaPath = path.join(backendRoot, 'src', 'db', 'postgres_schema.sql');
const schemaSql = fs.readFileSync(schemaPath, 'utf8');

// Strip line comments and split on semicolons (schema contains no quoted semicolons or PL/pgSQL blocks).
const statements = schemaSql
  .split('\n')
  .map((line) => (line.trim().startsWith('--') ? '' : line))
  .join('\n')
  .split(';')
  .map((s) => s.trim())
  .filter((s) => s.length > 0);

const sql = neon(migrationUrl);

console.log(`Applying ${statements.length} schema statements to Neon Postgres (${isPooled ? 'pooled' : 'direct'})...`);
for (const stmt of statements) {
  await sql.query(stmt);
}

const tables = await sql.query(
  `SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' ORDER BY table_name`
);
console.log(`Migration complete. Public tables (${tables.length}):`);
console.log(tables.map((r) => `  - ${r.table_name}`).join('\n'));
