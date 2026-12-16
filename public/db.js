/* Local database client: talks to server.py (SQLite) with the same small API
   the page used on claude.ai — db.doc('months/ID').set()/delete() and
   db.collection('months').limit(n).onSnapshot(cb, errCb). */
(function () {
  const POLL_MS = 3000;
  const fail = (code) => { const e = new Error(code); e.code = code; return e; };

  async function req(method, url, body) {
    let res;
    try {
      res = await fetch(url, {
        method,
        headers: { 'X-Budget-Client': '3', ...(body ? { 'Content-Type': 'application/json' } : {}) },
        body: body ? JSON.stringify(body) : undefined,
        cache: 'no-store',
      });
    } catch (_) { throw fail('unavailable'); }
    if (res.status === 400) throw fail('invalid_argument');
    if (res.status === 413) throw fail('quota_exceeded');
    if (!res.ok) throw fail('unavailable');
    return res.json();
  }

  const db = {
    doc(path) {
      const [col, id] = path.split('/');
      const url = `/api/${col}/${encodeURIComponent(id)}`;
      return {
        set: (data) => req('PUT', url, data),
        delete: () => req('DELETE', url),
      };
    },
    collection(col) {
      return {
        limit() { return this; },
        onSnapshot(cb, errCb) {
          let stopped = false, last = null, everOk = false;
          async function tick() {
            if (stopped) return;
            try {
              const rows = await req('GET', `/api/${col}`);
              const sig = JSON.stringify(rows);
              if (sig !== last) {
                last = sig;
                cb({
                  docs: rows.map((r) => ({ id: r.id, data: () => r.data })),
                  metadata: { fromCache: false },
                });
              }
              everOk = true;
            } catch (e) {
              if (!everOk && errCb) { errCb(e); stopped = true; return; }
            }
            setTimeout(tick, POLL_MS);
          }
          tick();
          return () => { stopped = true; };
        },
      };
    },
  };

  window.claude = { use: async (name) => (name === 'db' ? db : null) };
})();
