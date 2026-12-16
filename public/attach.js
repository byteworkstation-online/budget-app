/* Attachments (receipts): photos and PDFs uploaded to /api/files.
   A stored attachment is {id, name, type}; it opens at /api/files/<id>.
   window.att.widget(el, files, onChange) draws chips + an "Attach" button in el and uploads picked files. */
(function () {
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const MAX = 10 * 1024 * 1024;
  const ID_RE = /^[0-9a-f]{24}\.(jpg|png|webp|gif|heic|heif|pdf)$/;
  const SHOWS = /\.(jpg|png|webp|gif)$/; // types a browser can show as a thumbnail
  let busy = 0;

  const url = (f) => '/api/files/' + encodeURIComponent(f.id);
  const clean = (v) => (Array.isArray(v) ? v : [])
    .filter((f) => f && ID_RE.test(f.id))
    .map((f) => ({ id: f.id, name: String(f.name || 'file').slice(0, 100), type: String(f.type || '') }));

  async function upload(file) {
    if (file.size > MAX) throw new Error(`${file.name}: too big (max 10 MB)`);
    let res;
    try {
      res = await fetch('/api/files?name=' + encodeURIComponent(file.name), {
        method: 'POST', headers: { 'Content-Type': file.type || 'application/octet-stream' }, body: file,
      });
    } catch (_) { throw new Error(`${file.name}: couldn’t upload — check your connection`); }
    const j = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(`${file.name}: ${j.error || 'upload failed'}`);
    return { id: j.id, name: j.name, type: j.type };
  }

  /* read-only links: a small thumbnail for photos, a page icon for PDFs */
  function links(files) {
    return clean(files).map((f) => `<a class="att-l" href="${url(f)}" target="_blank" rel="noopener" title="Open ${esc(f.name)}">${SHOWS.test(f.id) ? `<img src="${url(f)}" alt="" loading="lazy">` : '<span class="att-ic" aria-hidden="true">📄</span>'}<span class="att-n">${esc(f.name)}</span></a>`).join('');
  }

  /* editable list; onChange(list) runs whenever files are added or removed */
  function widget(el, files, onChange) {
    let list = clean(files), mine = 0, err = '';
    function draw() {
      el.innerHTML = `<div class="att">${list.map((f, i) => `<span class="att-c">${links([f])}<button type="button" class="att-x" data-i="${i}" aria-label="Remove ${esc(f.name)}">×</button></span>`).join('')}
${mine ? `<span class="att-busy">Uploading ${mine}…</span>` : ''}<label class="att-add"><input type="file" accept="image/*,application/pdf" multiple>📎 Attach photo / PDF</label>
${err ? `<span class="att-err" role="alert">${esc(err)}</span>` : ''}</div>`;
    }
    el.addEventListener('click', (e) => {
      const x = e.target.closest('.att-x'); if (!x) return;
      e.preventDefault(); list.splice(+x.dataset.i, 1); err = ''; draw(); onChange && onChange(list.slice());
    });
    el.addEventListener('change', async (e) => {
      const inp = e.target; if (inp.type !== 'file') return;
      e.stopPropagation();
      const fs = [...inp.files]; if (!fs.length) return;
      mine += fs.length; busy += fs.length; err = ''; draw();
      const errs = [];
      await Promise.all(fs.map(async (f) => {
        try { list.push(await upload(f)); } catch (x) { errs.push(x.message); }
        finally { mine--; busy--; }
      }));
      err = errs.join(' · '); draw(); onChange && onChange(list.slice());
    });
    draw();
    return { files: () => list.slice(), busy: () => mine > 0 };
  }

  window.att = { upload, links, widget, clean, url, busy: () => busy > 0 };
})();
