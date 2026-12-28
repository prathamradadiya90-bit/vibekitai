import { Pool, types } from 'pg';
import type { PoolClient } from 'pg';
import type { Database, DatabaseStatement, DatabaseResult } from '../types';

function postgresSql(sql: string, changes: number) {
  let parameter = 0;
  return sql
    .replace(/\bchanges\(\)/gi, String(changes))
    .replace(/\bMAX\(0,/gi, 'GREATEST(0,')
    .replace(/DATE\('now'\)/gi, "to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD')")
    .replace(/julianday\(last_checkin_date\)/gi, "CAST(NULLIF(last_checkin_date, '') AS date)")
    .replace(/julianday\((\?)\)/gi, 'CAST($1 AS date)')
    .replace(/\?(?= IS (?:NOT )?NULL)/gi, 'CAST(? AS text)')
    .replace(/\? >= \?/g, 'CAST(? AS numeric) >= CAST(? AS numeric)')
    .replace(/'(?:''|[^'])*'|\?/g, token => token === '?' ? `$${++parameter}` : token);
}

class Statement implements DatabaseStatement {
  constructor(readonly db: PostgresDatabase, readonly sql: string, readonly values: unknown[] = []) {}
  bind(...values: unknown[]) { return new Statement(this.db, this.sql, values); }
  async first<T = Record<string, unknown>>() {
    return (await this.all<T>()).results[0] ?? null;
  }
  all<T = Record<string, unknown>>() { return this.db.execute<T>(this); }
  run() { return this.db.execute(this); }
}

export class PostgresDatabase implements Database {
  private readonly pool: Pool;
  constructor(connectionString: string) {
    this.pool = new Pool({ connectionString, max: 5 });
    this.pool.on('error', error => console.error('Idle PostgreSQL connection lost', error.message));
  }
  close() { return this.pool.end(); }
  prepare(sql: string) { return new Statement(this, sql); }
  async execute<T = Record<string, unknown>>(statement: Statement, client?: PoolClient, changes = 0): Promise<DatabaseResult<T>> {
    const result = await (client ?? this.pool).query({
      text: postgresSql(statement.sql, changes),
      values: statement.values,
      types: { getTypeParser: (oid, format) =>
        format !== 'binary' && (oid === types.builtins.INT8 || oid === types.builtins.NUMERIC)
          ? Number : types.getTypeParser(oid, format) },
    });
    return { results: result.rows as T[], success: true, meta: { changes: result.rowCount ?? 0 } };
  }
  async batch(statements: DatabaseStatement[]) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const results: DatabaseResult[] = [];
      let changes = 0;
      for (const statement of statements) {
        if (!(statement instanceof Statement) || statement.db !== this) throw new Error('Unexpected batch statement');
        const result = await this.execute(statement, client, changes);
        changes = result.meta.changes;
        results.push(result);
      }
      await client.query('COMMIT');
      return results;
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  }
}
