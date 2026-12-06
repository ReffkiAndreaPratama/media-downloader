/* Media Downloader - logika */
(function () {
  'use strict';

  const state = { items: [], logs: {} };

  const $ = (sel) => document.querySelector(sel);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  }[c]));

  let toastTimer = null;
  function toast(message, isError) {
    const el = $('#toast');
    el.textContent = message;
    el.classList.toggle('error', !!isError);
    el.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('show'), 2400);
  }

  async function api(url, opts) {
    const res = await fetch(url, opts);
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.message || 'HTTP ' + res.status);
    return data;
  }

  async function loadQueue() {
    try {
      const data = await api('/api/queue');
      state.items = data.items || [];
      renderQueue();
    } catch (err) {
      $('#queue').innerHTML = '<p class="empty">Gagal memuat antrean.</p>';
    }
  }

  async function loadLog(id) {
    try {
      const data = await api('/api/log?id=' + encodeURIComponent(id));
      state.logs[id] = data.log || '';
      renderQueue();
    } catch (err) {
      toast('Gagal memuat log', true);
    }
  }

  function renderQueue() {
    const target = $('#queue');
    if (!state.items.length) {
      target.innerHTML = '<p class="empty">Antrean kosong. Tempel URL di atas.</p>';
      return;
    }
    target.innerHTML = '';
    state.items.forEach((item) => {
      const el = document.createElement('div');
      el.className = 'job';
      const hasLog = state.logs[item.id] !== undefined;
      el.innerHTML = `
        <div class="head">
          <span class="status ${esc(item.status)}">${esc(item.status)}</span>
          <span class="url">${esc(item.url)}</span>
        </div>
        <div class="meta">mulai ${esc(item.created || '-')}${item.finished ? ' · selesai ' + esc(item.finished) : ''}${item.exit !== null && item.exit !== undefined ? ' · exit ' + esc(item.exit) : ''}</div>
        <div class="actions">
          <button class="btn btn-small" data-log="${esc(item.id)}">${hasLog ? 'Sembunyikan log' : 'Lihat log'}</button>
          <button class="btn btn-small btn-danger" data-del="${esc(item.id)}">Hapus</button>
        </div>
        ${hasLog ? `<pre class="log">${esc(state.logs[item.id] || '(kosong)')}</pre>` : ''}`;

      el.querySelector('[data-log]').addEventListener('click', () => {
        if (hasLog) { delete state.logs[item.id]; renderQueue(); }
        else loadLog(item.id);
      });
      const delBtn = el.querySelector('[data-del]');
      if (item.status === 'running') {
        delBtn.disabled = true;
        delBtn.textContent = 'Berjalan…';
      } else {
        delBtn.addEventListener('click', async () => {
          try {
            await api('/api/queue?id=' + encodeURIComponent(item.id), { method: 'DELETE' });
            toast('Dihapus dari antrean');
            loadQueue();
          } catch (err) {
            toast('Gagal: ' + err.message, true);
          }
        });
      }
      target.appendChild(el);
    });
  }

  $('#addBtn').addEventListener('click', async () => {
    const url = $('#urlInput').value.trim();
    if (!url) { toast('Isi URL dulu', true); return; }
    try {
      await api('/api/queue', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ url }),
      });
      $('#urlInput').value = '';
      toast('Masuk antrean');
      loadQueue();
    } catch (err) {
      toast('Gagal: ' + err.message, true);
    }
  });

  $('#refreshBtn').addEventListener('click', loadQueue);
  $('#openFolderBtn').addEventListener('click', async () => {
    try {
      await api('/api/open', { method: 'POST' });
    } catch (err) {
      toast('Gagal membuka folder', true);
    }
  });

  function tickClock() {
    const now = new Date();
    $('#clock').textContent = String(now.getHours()).padStart(2, '0') + ':' + String(now.getMinutes()).padStart(2, '0');
  }

  tickClock();
  setInterval(tickClock, 15000);
  loadQueue();
  setInterval(loadQueue, 2500);
})();
