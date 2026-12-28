export interface IdempotencyRecord {
  idempotency_key: string;
  installation_id: string;
  endpoint: string;
  request_hash: string;
  response_json: string;
  status_code: number;
  created_at: string;
  expires_at: string;
}

export const IDEMPOTENCY_IN_PROGRESS_STATUS = 102;

export class IdempotencyRepository {
  constructor(private db: D1Database) {}

  public async getValidResponse(
    key: string,
    installationId: string,
    endpoint: string
  ): Promise<{ statusCode: number; data: unknown; requestHash?: string; inProgress?: boolean } | null> {
    const now = new Date().toISOString();
    const row = await this.db
      .prepare(
        `SELECT response_json, status_code, request_hash
         FROM idempotency_keys
         WHERE idempotency_key = ? AND installation_id = ? AND endpoint = ? AND expires_at > ?`
      )
      .bind(key, installationId, endpoint, now)
      .first<{ response_json: string; status_code: number; request_hash?: string }>();

    if (!row) return null;

    if (row.status_code === IDEMPOTENCY_IN_PROGRESS_STATUS) {
      return {
        statusCode: row.status_code,
        data: null,
        requestHash: row.request_hash,
        inProgress: true,
      };
    }

    try {
      return {
        statusCode: row.status_code,
        data: JSON.parse(row.response_json),
        requestHash: row.request_hash,
      };
    } catch {
      return null;
    }
  }

  /**
   * Atomically claims an in-progress idempotency slot before debiting credits or calling AI.
   * Expired placeholders are reclaimed automatically so crashed workers never wedge a key.
   */
  public async tryClaimInProgress(params: {
    key: string;
    installationId: string;
    endpoint: string;
    requestHash: string;
    ttlSeconds?: number;
  }): Promise<'claimed' | 'conflict'> {
    const now = new Date();
    const nowIso = now.toISOString();
    const expiresAt = new Date(now.getTime() + (params.ttlSeconds ?? 60) * 1000).toISOString();

    const res = await this.db
      .prepare(
        `INSERT INTO idempotency_keys (
           idempotency_key, installation_id, endpoint, request_hash, response_json, status_code, created_at, expires_at
         ) VALUES (?, ?, ?, ?, '{"in_progress":true}', ?, ?, ?)
         ON CONFLICT(installation_id, endpoint, idempotency_key) DO UPDATE SET
           request_hash = excluded.request_hash,
           response_json = excluded.response_json,
           status_code = excluded.status_code,
           created_at = excluded.created_at,
           expires_at = excluded.expires_at
         WHERE idempotency_keys.expires_at <= excluded.created_at`
      )
      .bind(
        params.key,
        params.installationId,
        params.endpoint,
        params.requestHash,
        IDEMPOTENCY_IN_PROGRESS_STATUS,
        nowIso,
        expiresAt
      )
      .run();

    return (res.meta?.changes ?? 0) > 0 ? 'claimed' : 'conflict';
  }

  public async releaseClaim(params: {
    key: string;
    installationId: string;
    endpoint: string;
  }): Promise<void> {
    await this.db
      .prepare(
        `DELETE FROM idempotency_keys
         WHERE idempotency_key = ? AND installation_id = ? AND endpoint = ? AND status_code = ?`
      )
      .bind(params.key, params.installationId, params.endpoint, IDEMPOTENCY_IN_PROGRESS_STATUS)
      .run()
      .catch(() => {});
  }

  public async storeResponse(params: {
    key: string;
    installationId: string;
    endpoint: string;
    requestHash: string;
    responseJson: string;
    statusCode: number;
    ttlHours?: number;
  }): Promise<void> {
    const now = new Date();
    const ttl = params.ttlHours ?? 24;
    const expiresAt = new Date(now.getTime() + ttl * 3600 * 1000).toISOString();

    await this.db
      .prepare(
        `INSERT INTO idempotency_keys (
           idempotency_key, installation_id, endpoint, request_hash, response_json, status_code, created_at, expires_at
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(installation_id, endpoint, idempotency_key) DO UPDATE SET
           request_hash = excluded.request_hash,
           response_json = excluded.response_json,
           status_code = excluded.status_code,
           expires_at = excluded.expires_at`
      )
      .bind(
        params.key,
        params.installationId,
        params.endpoint,
        params.requestHash,
        params.responseJson,
        params.statusCode,
        now.toISOString(),
        expiresAt
      )
      .run();
  }
}
