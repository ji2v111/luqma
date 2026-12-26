// Cloudflare Pages runs this for /api/recipes on the public site. The work is in server/src/shared.js.
import { shared } from '../../../server/src/shared.js';
export const onRequest = c => shared(c.request, c.env, c);
