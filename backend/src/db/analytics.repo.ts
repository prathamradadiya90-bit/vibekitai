import type { Database } from '../types';
export interface AnalyticsEventInput {
  event_name: string;
  action_type?: string;
  plan_id?: string;
  source?: string;
  variant?: string;
  error_code?: string;
}

export class AnalyticsRepository {
  constructor(private readonly db?: Database) {}

  async recordEvents(installationId: string, events: AnalyticsEventInput[]): Promise<number> {
    if (!this.db || events.length === 0) return 0;

    const nowIso = new Date().toISOString();
    const statements = events.map((ev) => {
      const id = `evt_${Date.now()}_${Math.random().toString(36).substring(2, 10)}`;
      return this.db!
        .prepare(
          `INSERT INTO analytics_events (
             id, installation_id, event_name, action_type, plan_id, source, variant, error_code, created_at
           ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`
        )
        .bind(
          id,
          installationId,
          ev.event_name,
          ev.action_type || null,
          ev.plan_id || null,
          ev.source || null,
          ev.variant || null,
          ev.error_code || null,
          nowIso
        );
    });

    await this.db.batch(statements);
    return events.length;
  }

  async getFunnelSummarySince(sinceIso: string): Promise<Record<string, number>> {
    if (!this.db) return {};
    const rows = await this.db
      .prepare(
        `SELECT event_name, COUNT(*) as count
         FROM analytics_events
         WHERE created_at >= ?
         GROUP BY event_name`
      )
      .bind(sinceIso)
      .all<{ event_name: string; count: number }>();

    const counts: Record<string, number> = {};
    for (const row of rows.results ?? []) {
      counts[row.event_name] = row.count;
    }
    return counts;
  }
}

