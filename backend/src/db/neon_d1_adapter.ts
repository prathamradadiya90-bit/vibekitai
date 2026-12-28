import { neon, type FullQueryResults } from '@neondatabase/serverless';

const NEON_ADAPTER_FLAG = Symbol.for('replyvibe.neon_d1_adapter');

// Postgres numeric OIDs that @neondatabase/serverless may return as strings
const NUMERIC_OIDS = new Set([
  20,   // int8 / bigint (COUNT, SUM of ints)
  21,   // int2 / smallint
  23,   // int4 / integer
  700,  // float4 / real
  701,  // float8 / double precision
  1700, // numeric / decimal (AVG, SUM of bigint)
]);

export function isNeonDatabase(db: unknown): boolean {
  return Boolean(db && typeof db === 'object' && (db as Record<symbol, unknown>)[NEON_ADAPTER_FLAG] === true);
}

/**
 * Translates SQLite-style `?` placeholders and the two tiny dialect expressions
 * used in this codebase (`MAX(0, ...)` and `julianday(...)`) into PostgreSQL SQL.
 * Single-quoted string literals are preserved verbatim.
 */
export function translateSqliteToPostgres(sql: string): string {
  let out = '';
  let paramIdx = 0;
  let inSingleQuote = false;

  for (let i = 0; i < sql.length; i++) {
    const ch = sql[i]!;
    if (inSingleQuote) {
      out += ch;
      if (ch === "'") {
        if (sql[i + 1] === "'") {
          out += "'";
          i++;
        } else {
          inSingleQuote = false;
        }
      }
      continue;
    }

    if (ch === "'") {
      inSingleQuote = true;
      out += ch;
    } else if (ch === '?') {
      paramIdx++;
      out += `$${paramIdx}`;
    } else {
      out += ch;
    }
  }

  // MAX(0, expr) -> GREATEST(0, expr) (SQLite 2-arg MAX vs Postgres aggregate MAX)
  out = out.replace(/\bMAX\(\s*0\s*,/gi, 'GREATEST(0,');

  // DATE('now') -> UTC current date string (matches TEXT usage_date columns)
  out = out.replace(/\bDATE\(\s*'now'\s*\)/gi, "(CURRENT_TIMESTAMP AT TIME ZONE 'UTC')::date::text");

  // julianday($n) - julianday(last_checkin_date) -> ($n::date - NULLIF(last_checkin_date, '')::date)
  out = out.replace(
    /julianday\((\$\d+)\)\s*-\s*julianday\(([a-zA-Z_][a-zA-Z0-9_]*)\)/gi,
    "($1::date - NULLIF($2, '')::date)"
  );

  return out;
}

function coerceRows<T>(result: FullQueryResults<false>): T[] {
  const fields = result.fields ?? [];
  const numericCols = fields.filter((f) => NUMERIC_OIDS.has(f.dataTypeID)).map((f) => f.name);
  if (numericCols.length === 0) {
    return (result.rows ?? []) as T[];
  }
  return (result.rows ?? []).map((row) => {
    const copy: Record<string, unknown> = { ...row };
    for (const col of numericCols) {
      const val = copy[col];
      if (typeof val === 'string' && val.length > 0) {
        const parsed = Number(val);
        if (Number.isFinite(parsed)) {
          copy[col] = parsed;
        }
      }
    }
    return copy as T;
  });
}

function buildD1Result<T>(result: FullQueryResults<false>): D1Result<T> {
  const rows = coerceRows<T>(result);
  return {
    results: rows,
    success: true,
    meta: {
      duration: 0,
      size_after: 0,
      rows_read: rows.length,
      rows_written: result.rowCount ?? 0,
      last_row_id: 0,
      changed_db: (result.rowCount ?? 0) > 0,
      changes: result.rowCount ?? 0,
    },
  };
}

interface InternalStatement extends D1PreparedStatement {
  _sql: string;
  _params: unknown[];
}

type NeonHttpClient = ReturnType<typeof neon<false, true>>;

function createPreparedStatement(
  sqlClient: NeonHttpClient,
  rawSql: string,
  params: unknown[] = []
): InternalStatement {
  const pgSql = translateSqliteToPostgres(rawSql);

  const stmt: InternalStatement = {
    _sql: pgSql,
    _params: params,
    bind(...bound: unknown[]) {
      return createPreparedStatement(sqlClient, rawSql, bound);
    },
    async first<T = unknown>(colName?: string): Promise<T | null> {
      const result = (await sqlClient.query(pgSql, params)) as FullQueryResults<false>;
      const rows = coerceRows<Record<string, unknown>>(result);
      const row = rows[0];
      if (!row) return null;
      if (colName !== undefined) {
        return (row[colName] ?? null) as T | null;
      }
      return row as T;
    },
    async run<T = Record<string, unknown>>(): Promise<D1Result<T>> {
      const result = (await sqlClient.query(pgSql, params)) as FullQueryResults<false>;
      return buildD1Result<T>(result);
    },
    async all<T = Record<string, unknown>>(): Promise<D1Result<T>> {
      const result = (await sqlClient.query(pgSql, params)) as FullQueryResults<false>;
      return buildD1Result<T>(result);
    },
    async raw<T = unknown[]>(options?: { columnNames?: boolean }): Promise<any> {
      const result = (await sqlClient.query(pgSql, params)) as FullQueryResults<false>;
      const rows = coerceRows<Record<string, unknown>>(result);
      const data = rows.map((r) => Object.values(r) as unknown as T);
      if (options?.columnNames) {
        const cols = (result.fields ?? []).map((f) => f.name);
        return [cols, ...data] as [string[], ...T[]];
      }
      return data;
    },
  };

  return stmt;
}

const adapterCache = new Map<string, D1Database>();

/**
 * Returns a cached D1-compatible adapter backed by Neon Serverless Postgres HTTP driver.
 * Safe for Vercel Edge Runtime, Cloudflare Workers, and Node.js.
 * Always pass the pooled connection string (`DATABASE_URL`).
 */
export function getNeonD1Adapter(databaseUrl: string): D1Database {
  const cached = adapterCache.get(databaseUrl);
  if (cached) return cached;

  const sqlClient = neon(databaseUrl, { fullResults: true });

  const db = {
    [NEON_ADAPTER_FLAG]: true,
    prepare(query: string): D1PreparedStatement {
      return createPreparedStatement(sqlClient, query);
    },
    async batch<T = unknown>(statements: D1PreparedStatement[]): Promise<D1Result<T>[]> {
      if (statements.length === 0) return [];
      const queries = (statements as InternalStatement[]).map((s) =>
        sqlClient.query(s._sql, s._params)
      );
      const results = (await sqlClient.transaction(queries)) as FullQueryResults<false>[];
      return results.map((r) => buildD1Result<T>(r));
    },
    async exec(query: string): Promise<D1ExecResult> {
      const start = Date.now();
      const parts = query
        .split(';')
        .map((s) => s.trim())
        .filter((s) => s.length > 0);
      for (const part of parts) {
        await sqlClient.query(translateSqliteToPostgres(part));
      }
      return { count: parts.length, duration: Date.now() - start };
    },
    async dump(): Promise<ArrayBuffer> {
      throw new Error('dump() is not supported by the Neon Postgres adapter.');
    },
    withSession(): D1DatabaseSession {
      return db as unknown as D1DatabaseSession;
    },
  } as unknown as D1Database;

  adapterCache.set(databaseUrl, db);
  return db;
}
