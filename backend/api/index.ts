import app from '../src/index';
import { PostgresDatabase } from '../src/db/postgres';

let database: PostgresDatabase | undefined;

export default {
  fetch(request: Request) {
    const url = process.env.DATABASE_URL;
    if (!url) return new Response('Database unavailable', { status: 503 });
    database ??= new PostgresDatabase(url);
    return app.fetch(request, { DB: database, ENVIRONMENT: process.env.ENVIRONMENT ?? 'production' });
  },
};
