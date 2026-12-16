/* Loans: money I borrowed ("I borrowed", left side) and money I lent ("I lent", right side).
   Each loan keeps a dated history of part-payments. Not tied to a month.
   Stored on the server at /api/loans as one JSON list:
   [{id, dir:'owe'|'lent', person, amt, date:'YYYY-MM-DD', note, pays:[{id, a, date, note}]}] */
(function () {
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const bd = (n) => { n = Math.round(+n || 0); const s = String(Math.abs(n)); const l = s.slice(-3), h = s.slice(0, -3); return (n < 0 ? '−' : '') + (h ? h.replace(/\B(?=(\d{2})+(?!\d))/g, ',') + ',' + l : l); };
  const uid = () => Math.random().toString(36).slice(2, 10);
  const amtOf = (v) => { const n = Math.round(Number(v)); return Number.isFinite(n) && n > 0 ? n : 0; };
  const today = () => new Date().toLocaleDateString('en-CA');
  const okDate = (d) => /^\d{4}-\d{2}-\d{2}$/.test(d) ? d : today();
  const fmt = (d) => new Date(d + 'T00:00:00').toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
  const days = (a, b) => Math.round((new Date(b + 'T00:00:00') - new Date(a + 'T00:00:00')) / 864e5);

  /* lent money: which month's income it came from ('YYYY-MM') or 'other' (savings etc.) */
  const okFrom = (v) => v === 'other' || /^\d{4}-\d{2}$/.test(v || '');
  const monLabel = (k) => { const [y, m] = k.split('-').map(Number); return new Date(y, m - 1, 1).toLocaleString('en', { month: 'short' }) + ' ' + y; };
  const fromLabel = (v) => v === 'other' ? 'savings / other' : monLabel(v) + ' income';
  function fromOpts(sel, extra) {
    let ks = window.budgetMonths ? window.budgetMonths() : [];
    const now = today().slice(0, 7); ks.push(now); if (extra && extra !== 'other') ks.push(extra);
    ks = [...new Set(ks.filter((k) => /^\d{4}-\d{2}$/.test(k)))].sort().reverse();
    return (sel ? '' : '<option value="" selected>From where? (not set)</option>') +
      ks.map((k) => `<option value="${k}"${k === sel ? ' selected' : ''}>${monLabel(k)} income${k === now ? ' (this month)' : ''}</option>`).join('') +
      `<option value="other"${sel === 'other' ? ' selected' : ''}>Savings / other</option>`;
  }

  const SIDES = {
    owe: { el: 'loanOwe', title: 'I borrowed', sub: 'Money I have to pay back', who: 'Borrowed from', took: 'Borrowed', total: 'Total borrowed', pay: 'Paid back', payBtn: 'Add repayment', left: 'Left to pay', cls: 'r', empty: 'Nothing borrowed. Add money you borrowed with “+ Add”.' },
    lent: { el: 'loanLent', title: 'I lent', sub: 'Money I will get back', who: 'Lent to', took: 'Lent', total: 'Total lent', pay: 'Got back', payBtn: 'Add money received', left: 'Still to get', cls: 'g', empty: 'Nothing lent. Add money you lent with “+ Add”.' },
  };

  let loans = [], loaded = false, failed = false, dirty = false, inflight = false, again = false, timer = 0;
  const adding = { owe: false, lent: false };
  const payFiles = {}; // loan id -> attachments picked in its "add payment" form, kept across redraws
  const showSettled = { owe: false, lent: false };
  let open = {}; try { open = JSON.parse(localStorage.getItem('loan-open')) || {}; } catch (_) { open = {}; }

  function norm(list) {
    return (Array.isArray(list) ? list : []).filter((l) => l && (l.dir === 'owe' || l.dir === 'lent')).map((l) => ({
      id: String(l.id || uid()), dir: l.dir, person: String(l.person || ''), amt: amtOf(l.amt), date: okDate(l.date), note: String(l.note || ''),
      ...(l.dir === 'lent' && okFrom(l.from) ? { from: l.from } : {}),
      pays: (Array.isArray(l.pays) ? l.pays : []).map((p) => ({ id: String(p.id || uid()), a: amtOf(p.a), date: okDate(p.date), note: String(p.note || ''), ...(window.att && att.clean(p.files).length ? { files: att.clean(p.files) } : {}) })).filter((p) => p.a > 0),
    }));
  }
  const paid = (l) => l.pays.reduce((a, p) => a + p.a, 0);
  const left = (l) => l.amt - paid(l);

  /* ---------- saving / syncing ---------- */
  async function flush() {
    if (inflight) { again = true; return; }
    if (!dirty) return;
    dirty = false; inflight = true; setStatus();
    try {
      const res = await fetch('/api/loans', { method: 'PUT', headers: { 'Content-Type': 'application/json', 'X-Budget-Client': '3' }, body: JSON.stringify(loans) });
      if (!res.ok) throw new Error(res.status);
      failed = false;
    } catch (_) { failed = true; dirty = true; }
    inflight = false;
    if (again) { again = false; flush(); } else setStatus();
  }
  function save() { dirty = true; clearTimeout(timer); timer = setTimeout(flush, 250); setStatus(); }
  function setStatus() {
    ['owe', 'lent'].forEach((k) => { const s = document.querySelector(`#${SIDES[k].el} .ls-st`); if (s) s.textContent = failed ? 'Couldn’t save — is the server running?' : ''; });
  }
  async function pull(first) {
    if (dirty || inflight) return;
    const focus = document.activeElement;
    if (!first && focus && focus.closest && focus.closest('.loans')) return; // don't redraw under typing
    if (document.querySelector('.dp-pop')) return; // or under an open date picker
    if (window.att && att.busy()) return; // or while a receipt is uploading
    try {
      const res = await fetch('/api/loans', { cache: 'no-store' });
      if (!res.ok) throw new Error(res.status);
      const j = await res.json();
      const next = norm(j.data);
      if (first || JSON.stringify(next) !== JSON.stringify(loans)) { loans = next; loaded = true; render(); }
    } catch (_) { if (first) { loaded = true; failed = true; render(); } }
  }

  /* ---------- confirm box (same look as the tick confirm) ---------- */
  function ask(title, name, okLabel, danger, onYes) {
    let d = document.getElementById('loanDlg'); if (d) d.remove();
    d = document.createElement('dialog'); d.id = 'loanDlg'; d.className = 'src ctk';
    d.innerHTML = `<h3>${esc(title)}</h3><p><b>${esc(name)}</b></p><div class="sbtn"><button type="button" class="btn ghost" value="cancel">Cancel</button><button type="button" class="btn${danger ? ' warn' : ''}" value="ok">${esc(okLabel)}</button></div>`;
    document.body.appendChild(d);
    let done = false;
    const fin = (ok) => { if (done) return; done = true; if (d.open) d.close(); d.remove(); if (ok) onYes(); };
    d.querySelector('[value=ok]').addEventListener('click', () => fin(true));
    d.querySelector('[value=cancel]').addEventListener('click', () => fin(false));
    d.addEventListener('close', () => fin(false));
    d.showModal();
  }

  /* ---------- custom date picker ---------- */
  const CAL = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4.5" width="18" height="17" rx="2.5"/><path d="M3 9.5h18M8 2.5v4M16 2.5v4"/></svg>';
  const iso = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
  const dayLabel = (d) => { const n = days(d, today()); return n === 0 ? 'Today' : n === 1 ? 'Yesterday' : fmt(d); };
  /* the field: hidden value + a button showing the date */
  const dateBtn = (v) => `<span class="dp-f"><input type="hidden" name="d" value="${v}"><button type="button" class="dp" data-la="dp" aria-haspopup="dialog" aria-expanded="false" aria-label="Date: ${fmt(v)}"><span class="dp-v">${dayLabel(v)}</span>${CAL}</button></span>`;
  function closeDP() {
    const p = document.querySelector('.dp-pop'); if (!p) return;
    p._cleanup && p._cleanup(); p.remove();
    document.querySelectorAll('.dp[aria-expanded=true]').forEach((b) => b.setAttribute('aria-expanded', 'false'));
  }
  function openDP(btn) {
    const was = btn.getAttribute('aria-expanded') === 'true'; closeDP(); if (was) return;
    const input = btn.parentNode.querySelector('input[name=d]');
    let sel = okDate(input.value), focus = sel;
    let view = new Date(sel + 'T00:00:00'); view.setDate(1);
    const pop = document.createElement('div'); pop.className = 'dp-pop'; pop.setAttribute('role', 'dialog'); pop.setAttribute('aria-label', 'Choose a date');
    document.body.appendChild(pop); btn.setAttribute('aria-expanded', 'true');
    const WD = ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr']; // week starts on Saturday
    function draw() {
      const y = view.getFullYear(), m = view.getMonth(), t = today();
      const first = new Date(y, m, 1), lead = (first.getDay() + 1) % 7; // days before the 1st (Sat-first week)
      const start = new Date(y, m, 1 - lead);
      let cells = '';
      for (let i = 0; i < 42; i++) {
        const d = new Date(start); d.setDate(start.getDate() + i); const v = iso(d);
        const cls = ['dp-d', d.getMonth() !== m ? 'out' : '', v === t ? 'now' : '', v === sel ? 'sel' : '', v === focus ? 'foc' : '', (d.getDay() === 5) ? 'fri' : ''].filter(Boolean).join(' ');
        cells += `<button type="button" class="${cls}" data-v="${v}" tabindex="-1" aria-label="${fmt(v)}"${v === sel ? ' aria-pressed="true"' : ''}>${d.getDate()}</button>`;
      }
      const yd = new Date(); yd.setDate(yd.getDate() - 1);
      pop.innerHTML = `<div class="dp-hd"><button type="button" class="dp-nav" data-n="-1" aria-label="Previous month">‹</button>
<span class="dp-t">${first.toLocaleDateString('en-GB', { month: 'long', year: 'numeric' })}</span>
<button type="button" class="dp-nav" data-n="1" aria-label="Next month">›</button></div>
<div class="dp-w">${WD.map((w, i) => `<span${i === 6 ? ' class="fri"' : ''}>${w}</span>`).join('')}</div>
<div class="dp-g" role="grid">${cells}</div>
<div class="dp-q"><button type="button" data-v="${t}">Today</button><button type="button" data-v="${iso(yd)}">Yesterday</button></div>`;
    }
    function place() {
      const r = btn.getBoundingClientRect(), w = 280, vw = innerWidth, vh = innerHeight, h = pop.offsetHeight || 330;
      pop.style.left = Math.min(Math.max(8, r.right - w), vw - w - 8) + 'px';
      pop.style.top = (vh - r.bottom > h + 12 || r.top < h + 12 ? r.bottom + 6 : r.top - h - 6) + 'px';
    }
    function choose(v) {
      input.value = v; btn.querySelector('.dp-v').textContent = dayLabel(v); btn.setAttribute('aria-label', 'Date: ' + fmt(v));
      closeDP(); btn.focus();
    }
    function move(n) { // keyboard: move the highlighted day by n days
      const d = new Date(focus + 'T00:00:00'); d.setDate(d.getDate() + n); focus = iso(d);
      if (d.getMonth() !== view.getMonth() || d.getFullYear() !== view.getFullYear()) { view = new Date(d.getFullYear(), d.getMonth(), 1); }
      draw();
    }
    pop.addEventListener('click', (e) => {
      const nb = e.target.closest('.dp-nav'); if (nb) { view.setMonth(view.getMonth() + +nb.dataset.n); draw(); return; }
      const d = e.target.closest('[data-v]'); if (d) choose(d.dataset.v);
    });
    const onKey = (e) => {
      if (!document.querySelector('.dp-pop')) return;
      const k = e.key;
      if (k === 'Escape') { e.preventDefault(); closeDP(); btn.focus(); }
      else if (k === 'ArrowLeft') { e.preventDefault(); move(-1); }
      else if (k === 'ArrowRight') { e.preventDefault(); move(1); }
      else if (k === 'ArrowUp') { e.preventDefault(); move(-7); }
      else if (k === 'ArrowDown') { e.preventDefault(); move(7); }
      else if (k === 'PageUp') { e.preventDefault(); view.setMonth(view.getMonth() - 1); draw(); }
      else if (k === 'PageDown') { e.preventDefault(); view.setMonth(view.getMonth() + 1); draw(); }
      else if (k === 'Enter') { e.preventDefault(); choose(focus); }
      else if (k === 'Tab') closeDP();
    };
    const outside = (e) => { if (!pop.contains(e.target) && !btn.contains(e.target)) closeDP(); };
    document.addEventListener('keydown', onKey, true);
    document.addEventListener('mousedown', outside, true);
    addEventListener('resize', closeDP); addEventListener('scroll', place, true);
    pop._cleanup = () => { document.removeEventListener('keydown', onKey, true); document.removeEventListener('mousedown', outside, true); removeEventListener('resize', closeDP); removeEventListener('scroll', place, true); };
    draw(); place();
  }

  /* ---------- rendering ---------- */
  function loanHtml(l, S) {
    const p = paid(l), lf = left(l), pct = l.amt ? Math.min(100, p / l.amt * 100) : 0, isOpen = !!open[l.id], done = lf <= 0;
    const pays = l.pays.slice().sort((a, b) => a.date.localeCompare(b.date));
    const steps = pays.map((x) => {
      return `<li class="tl-p"><span class="tl-d">${fmt(x.date)}</span>
<span class="tl-t">${S.pay}${x.note ? ` · <span class="tl-n">${esc(x.note)}</span>` : ''}<span class="tl-f">${(x.files || []).map((f, i) => `<span class="att-c">${att.links([f])}<button type="button" class="att-x" data-la="fdel" data-p="${esc(x.id)}" data-i="${i}" aria-label="Remove ${esc(f.name)}">×</button></span>`).join('')}<label class="tl-up"><input type="file" accept="image/*,application/pdf" data-lp="${esc(x.id)}" data-l="${esc(l.id)}">📎 ${x.files && x.files.length ? 'Add' : 'Attach'}</label></span></span><span class="tl-a num">${bd(x.a)}</span>
<button class="del" data-la="pdel" data-p="${esc(x.id)}" aria-label="Remove this payment">×</button></li>`;
    }).join('');
    return `<div class="ln${done ? ' done' : ''}${isOpen ? ' open' : ''}" data-id="${esc(l.id)}">
<button class="ln-h" data-la="tog" aria-expanded="${isOpen}">
  <span class="ln-top"><span class="ln-p">${esc(l.person)}</span>${done ? '<span class="ln-l num">✓ Settled</span>' : `<span class="ln-l num" title="${S.pay}"><small>${S.pay.toLowerCase()}</small> ${bd(p)}</span>`}</span>
  <span class="ln-meta"><span>${done ? bd(l.amt) + ' · ' : 'of ' + bd(l.amt) + ' · '}${fmt(l.date)}${l.from ? ` · <span class="ln-from">from ${esc(fromLabel(l.from))}</span>` : ''}</span><span class="car">${isOpen ? '▾' : '▸'}</span></span>
  <span class="ln-bar"><i style="width:${pct}%"></i></span>
</button>
${isOpen ? `<div class="ln-b">
<ol class="tl"><li class="tl-s"><span class="tl-d">${fmt(l.date)}</span><span class="tl-t">${S.took}${l.note ? ` · <span class="tl-n">${esc(l.note)}</span>` : ''}</span><span class="tl-a num">${bd(l.amt)}</span><span></span></li>${steps}</ol>
${l.dir === 'lent' ? `<label class="ln-src">Lent from <select data-lf="${esc(l.id)}" aria-label="Lent from">${fromOpts(l.from || '', l.from)}</select></label>` : ''}
<div class="ln-sum"><span>${S.pay} <b class="num">${bd(p)}</b></span><span>${S.left} <b class="num ${lf > 0 ? S.cls : ''}">${bd(Math.max(0, lf))}</b></span></div>
${done ? '' : `<form class="ln-pay" data-id="${esc(l.id)}"><input name="a" type="number" min="1" inputmode="numeric" placeholder="Amount" aria-label="Amount">
${dateBtn(today())}<input name="n" placeholder="Details (optional)" aria-label="Details"><div class="att-slot" data-att="${esc(l.id)}"></div><button type="submit">${S.payBtn}</button></form>`}
<div class="ln-foot"><button class="lk" data-la="ldel">Delete this record</button></div>
</div>` : ''}
</div>`;
  }
  function sideHtml(k) {
    const S = SIDES[k], mine = loans.filter((l) => l.dir === k);
    const active = mine.filter((l) => left(l) > 0).sort((a, b) => a.date.localeCompare(b.date));
    const settled = mine.filter((l) => left(l) <= 0);
    const took = active.reduce((a, l) => a + l.amt, 0), back = active.reduce((a, l) => a + paid(l), 0), total = took - back;
    return `<section class="card ls">
<div class="ls-hd"><div><h2>${S.title}</h2><div class="ls-sub">${S.sub}</div></div>
<button class="ls-add${adding[k] ? ' on' : ''}" data-la="add" aria-expanded="${adding[k]}">${adding[k] ? '× Close' : '+ Add'}</button></div>
<div class="ls-tot"><span>${S.total}</span><b class="num ${took ? S.cls : ''}">${bd(took)} BDT</b></div>
<div class="ls-st" role="status"></div>
${adding[k] ? `<form class="ln-new" data-dir="${k}">
<input name="p" placeholder="${S.who} (name)" aria-label="Name" required>
<div class="ln-2"><input name="a" type="number" min="1" inputmode="numeric" placeholder="Amount" aria-label="Amount" required>${dateBtn(today())}</div>
${k === 'lent' ? `<select name="f" aria-label="Lent from">${fromOpts(today().slice(0, 7))}</select>` : ''}
<input name="n" placeholder="Note (optional)" aria-label="Note"><button type="submit" class="btn">Save</button></form>` : ''}
<div class="ls-list">${!loaded ? '<div class="ls-empty">Loading…</div>' : active.length ? active.map((l) => loanHtml(l, S)).join('') : `<div class="ls-empty">${S.empty}</div>`}</div>
${settled.length ? `<button class="ls-set" data-la="settled">${showSettled[k] ? '▾' : '▸'} Settled (${settled.length})</button>${showSettled[k] ? `<div class="ls-list">${settled.map((l) => loanHtml(l, S)).join('')}</div>` : ''}` : ''}
</section>`;
  }
  function render() {
    closeDP();
    ['owe', 'lent'].forEach((k) => { const el = $(SIDES[k].el); if (el) el.innerHTML = sideHtml(k); });
    if (window.att) document.querySelectorAll('.loans .att-slot[data-att]').forEach((el) => {
      const id = el.dataset.att; att.widget(el, payFiles[id] || [], (list) => { payFiles[id] = list; });
    });
    setStatus();
    if (window.onLoans) window.onLoans(); // keep the Income card's lent rows in step
  }
  /* used by the budget: lent money is kept out of income ("Money left" subtracts what is still out);
     borrowed loans get an expense row per month that mirrors that month's repayments */
  window.loanApi = {
    ready: () => loaded && !failed,
    lent: () => loans.filter((l) => l.dir === 'lent').map((l) => ({ id: l.id, person: l.person, amt: l.amt, left: left(l), from: l.from || '', date: l.date, pays: l.pays.map((p) => ({ id: p.id, a: p.a, date: p.date })) })),
    owe: () => loans.filter((l) => l.dir === 'owe').map((l) => ({ id: l.id, person: l.person, amt: l.amt, left: left(l), pays: l.pays.map((p) => ({ id: p.id, a: p.a, date: p.date, note: p.note })) })),
    addPay(id, a, note, date) {
      const l = loans.find((x) => x.id === id); if (!l || !(a > 0)) return null;
      const p = { id: uid(), a: amtOf(a), date: /^\d{4}-\d{2}-\d{2}$/.test(date || '') ? date : today(), note: String(note || '') };
      l.pays.push(p); save(); render(); return p.id;
    },
    delPay(id, pid) {
      const l = loans.find((x) => x.id === id); if (!l) return;
      l.pays = l.pays.filter((p) => p.id !== pid); save(); render();
    },
    /* remove a loan's payments dated in month ym ('YYYY-MM') */
    delPaysIn(id, ym) {
      const l = loans.find((x) => x.id === id); if (!l) return;
      l.pays = l.pays.filter((p) => String(p.date).slice(0, 7) !== ym); save(); render();
    },
  };

  /* ---------- actions ---------- */
  document.addEventListener('click', (ev) => {
    const b = ev.target.closest('[data-la]'); if (!b) return;
    const side = b.closest('.loans'), k = side && side.dataset.dir; if (!k) return;
    const act = b.dataset.la, row = b.closest('.ln'), l = row && loans.find((x) => x.id === row.dataset.id);
    if (act === 'dp') { openDP(b); return; }
    if (act === 'add') { adding[k] = !adding[k]; render(); if (adding[k]) { const f = document.querySelector(`.ln-new[data-dir="${k}"] [name=p]`); if (f) f.focus(); } return; }
    if (act === 'settled') { showSettled[k] = !showSettled[k]; render(); return; }
    if (!l) return;
    if (act === 'tog') {
      open[l.id] = !open[l.id]; if (!open[l.id]) delete open[l.id];
      try { localStorage.setItem('loan-open', JSON.stringify(open)); } catch (_) {}
      render(); return;
    }
    if (act === 'fdel') {
      const p = l.pays.find((x) => x.id === b.dataset.p), f = p && p.files && p.files[+b.dataset.i]; if (!f) return;
      ask('Remove this attachment?', f.name, 'Remove', true, () => { p.files = p.files.filter((z) => z !== f); if (!p.files.length) delete p.files; save(); render(); });
      return;
    }
    if (act === 'pdel') {
      const p = l.pays.find((x) => x.id === b.dataset.p); if (!p) return;
      ask('Remove this payment?', `${l.person} · ${bd(p.a)} on ${fmt(p.date)}`, 'Remove', true, () => { l.pays = l.pays.filter((x) => x !== p); save(); render(); });
      return;
    }
    if (act === 'ldel') {
      ask('Delete this whole record?', `${l.person} · ${bd(l.amt)} and ${l.pays.length} payment(s). This can’t be undone.`, 'Delete', true, () => {
        loans = loans.filter((x) => x !== l); delete open[l.id];
        try { localStorage.setItem('loan-open', JSON.stringify(open)); } catch (_) {}
        save(); render();
      });
    }
  });
  document.addEventListener('change', async (ev) => {
    const el = ev.target;
    if (el.matches && el.matches('input[type=file][data-lp]')) {
      const fs = [...el.files]; if (!fs.length || !window.att) return;
      const lab = el.closest('.tl-up'); if (lab) lab.lastChild.textContent = ' Uploading…';
      const got = [], errs = [];
      await Promise.all(fs.map(async (f) => { try { got.push(await att.upload(f)); } catch (x) { errs.push(x.message); } }));
      const l = loans.find((x) => x.id === el.dataset.l), p = l && l.pays.find((x) => x.id === el.dataset.lp);
      if (p && got.length) { p.files = [...(p.files || []), ...got]; save(); }
      render();
      if (errs.length) alert(errs.join('\n'));
      return;
    } if (!el.matches || !el.matches('select[data-lf]')) return;
    const l = loans.find((x) => x.id === el.dataset.lf); if (!l) return;
    if (okFrom(el.value)) l.from = el.value; else delete l.from;
    save(); render();
  });
  document.addEventListener('submit', (ev) => {
    const f = ev.target;
    if (f.classList.contains('ln-new')) {
      ev.preventDefault();
      const k = f.dataset.dir, person = f.p.value.trim().slice(0, 80), amt = amtOf(f.a.value), date = okDate(f.d.value);
      if (!person) { f.p.focus(); return; } if (!amt) { f.a.focus(); return; }
      const l = { id: uid(), dir: k, person, amt, date, note: f.n.value.trim().slice(0, 120), pays: [] };
      if (k === 'lent' && f.f && okFrom(f.f.value)) l.from = f.f.value;
      loans.push(l); open[l.id] = true; try { localStorage.setItem('loan-open', JSON.stringify(open)); } catch (_) {}
      adding[k] = false; save(); render(); return;
    }
    if (f.classList.contains('ln-pay')) {
      ev.preventDefault();
      const l = loans.find((x) => x.id === f.dataset.id); if (!l) return;
      const a = amtOf(f.a.value), date = okDate(f.d.value), note = f.n.value.trim().slice(0, 120);
      if (!a) { f.a.focus(); return; }
      if (window.att && att.busy()) { alert('Wait for the upload to finish.'); return; }
      const files = (payFiles[l.id] || []).slice();
      const S = SIDES[l.dir], lf = left(l);
      const add = () => { l.pays.push({ id: uid(), a, date, note, ...(files.length ? { files } : {}) }); delete payFiles[l.id]; save(); render(); };
      if (a > lf) ask(`That is more than what’s left (${bd(lf)}). Save anyway?`, `${l.person} · ${bd(a)} on ${fmt(date)}`, 'Save anyway', true, add);
      else ask(`${S.payBtn}?`, `${l.person} · ${bd(a)} on ${fmt(date)}${a === lf ? ' — this settles it' : ''}`, 'Yes, save', false, add);
    }
  });

  render();
  pull(true);
  setInterval(() => pull(false), 4000);
})();
