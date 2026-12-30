export class AdsRepository {
  constructor(private readonly db: D1Database) {}

  async getVerifiedTransactionStatus(
    installationId: string,
    transactionId?: string,
    rewardId?: string,
    nonce?: string
  ): Promise<{ verified: boolean; isStreakFreeze: boolean; matchedByNonceOnly: boolean }> {
    if (!transactionId && !rewardId && !nonce) {
      return { verified: false, isStreakFreeze: false, matchedByNonceOnly: false };
    }

    if (transactionId || rewardId) {
      const clauses: string[] = [];
      const params: unknown[] = [installationId];
      if (transactionId) {
        clauses.push('transaction_id = ?');
        params.push(transactionId);
      }
      if (rewardId) {
        clauses.push('reward_id = ?');
        params.push(rewardId);
      }
      const tx = await this.db
        .prepare(
          `SELECT transaction_id, ad_network FROM admob_ssv_transactions WHERE installation_id = ? AND (${clauses.join(' OR ')})`
        )
        .bind(...params)
        .first<{ transaction_id: string; ad_network?: string | null }>();
      if (tx) {
        return {
          verified: true,
          isStreakFreeze: Boolean(tx.ad_network && tx.ad_network.startsWith('streak_freeze')),
          matchedByNonceOnly: false,
        };
      }
    }

    if (nonce) {
      const consumedNonce = await this.db
        .prepare('SELECT nonce FROM ad_nonces WHERE nonce = ? AND installation_id = ? AND used_at IS NOT NULL')
        .bind(nonce, installationId)
        .first();
      if (consumedNonce) {
        return { verified: true, isStreakFreeze: false, matchedByNonceOnly: true };
      }
    }

    return { verified: false, isStreakFreeze: false, matchedByNonceOnly: false };
  }

  async isTransactionRecorded(
    installationId: string,
    transactionId?: string,
    rewardId?: string,
    nonce?: string
  ): Promise<boolean> {
    const status = await this.getVerifiedTransactionStatus(
      installationId,
      transactionId,
      rewardId,
      nonce
    );
    return status.verified;
  }

  async recordSsvTransaction(params: {
    transactionId: string;
    installationId: string;
    rewardId?: string;
    keyId: number;
    adNetwork?: string;
  }): Promise<void> {
    const nowIso = new Date().toISOString();
    await this.db
      .prepare(
        `INSERT INTO admob_ssv_transactions (transaction_id, installation_id, reward_id, key_id, verified_at, ad_network)
         VALUES (?, ?, ?, ?, ?, ?)`
      )
      .bind(
        params.transactionId,
        params.installationId,
        params.rewardId || null,
        params.keyId,
        nowIso,
        params.adNetwork || 'admob'
      )
      .run();
  }

  async createNonce(nonce: string, installationId: string, expiresAt: string): Promise<void> {
    const nowIso = new Date().toISOString();
    await this.db
      .prepare(
        `INSERT INTO ad_nonces (nonce, installation_id, created_at, expires_at)
         VALUES (?, ?, ?, ?)`
      )
      .bind(nonce, installationId, nowIso, expiresAt)
      .run();
  }

  async validateAndConsumeNonce(nonce: string, installationId: string): Promise<boolean> {
    const nowIso = new Date().toISOString();
    const res = await this.db
      .prepare(
        `UPDATE ad_nonces
         SET used_at = ?
         WHERE nonce = ? AND installation_id = ? AND used_at IS NULL AND expires_at >= ?`
      )
      .bind(nowIso, nonce, installationId, nowIso)
      .run();

    return (res.meta?.changes ?? 0) > 0;
  }
}
