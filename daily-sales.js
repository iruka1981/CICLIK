(function () {
  'use strict';
  const admin = document.getElementById('adminPanelSection');
  if (!admin) return;
  const text = (ca, es) => document.documentElement.lang === 'es' ? es : ca;
  const money = cents => new Intl.NumberFormat('es-ES', {style: 'currency', currency: 'EUR'}).format(cents / 100);
  const localDay = () => {
    const parts = new Intl.DateTimeFormat('en-CA', {timeZone: 'Europe/Madrid', year: 'numeric', month: '2-digit', day: '2-digit'}).formatToParts(new Date());
    return ['year', 'month', 'day'].map(key => parts.find(part => part.type === key).value).join('-');
  };
  let day = localDay();
  let report = null;
  let generation = 0;
  let busy = false;
  let notice = '';
  const counts = new Map();
  const panel = document.createElement('section');
  panel.id = 'dailySalesPanel';
  panel.className = 'adminPanel euroSales dailySales';
  panel.hidden = true;
  panel.setAttribute('aria-label', 'Vendes del dia / Ventas del día');
  admin.after(panel);

  const node = (tag, content, className) => {
    const result = document.createElement(tag);
    if (content != null) result.textContent = content;
    if (className) result.className = className;
    return result;
  };
  const button = (label, action) => {
    const result = node('button', label);
    result.type = 'button';
    result.disabled = busy;
    result.addEventListener('click', action);
    return result;
  };
  const field = (form, title, name, value, type = 'text') => {
    const label = node('label', title);
    const input = node('input');
    input.type = type;
    input.name = name;
    input.value = value;
    input.disabled = busy;
    label.append(input);
    form.append(label);
    return input;
  };
  const select = (form, title, name, value, choices) => {
    const label = node('label', title);
    const input = node('select');
    input.name = name;
    input.disabled = busy;
    for (const [key, caption] of choices) {
      const option = node('option', caption);
      option.value = key;
      input.append(option);
    }
    input.value = value;
    label.append(input);
    form.append(label);
    return input;
  };
  const setNotice = message => {
    notice = message;
    const status = panel.querySelector('[role="status"]');
    if (status) status.textContent = message;
  };

  async function refresh() {
    const request = ++generation;
    report = null;
    render();
    const {data, error} = await supabaseClient.rpc('ciclik_daily_sales', {p_day: day});
    if (request !== generation || panel.hidden) return;
    if (error) {
      setNotice(text('No s’ha pogut carregar el recompte. Comprova la sessió i torna-ho a provar.', 'No se pudo cargar el recuento. Comprueba la sesión y vuelve a intentarlo.'));
      return;
    }
    report = data;
    render();
  }

  async function saveEntry(entry, form, status) {
    if (busy) return;
    const values = new FormData(form);
    const amount = window.CiclikEuro.parseCents(values.get('amount'));
    const description = String(values.get('description')).trim();
    const method = values.get('method');
    if (!description || amount == null || amount <= 0 || (status === 'confirmed' && method === 'unknown')) {
      setNotice(text('Revisa el concepte, l’import i el mitjà de pagament.', 'Revisa el concepto, el importe y el medio de pago.'));
      return;
    }
    const question = status === 'ignored'
      ? text('Excloure aquest apunt? Fes-ho si ja està comptabilitzat o no correspon a un ingrés.', '¿Excluir este apunte? Hazlo si ya está contabilizado o no corresponde a un ingreso.')
      : text('Has comprovat que aquest cobrament no està ja registrat?', '¿Has comprobado que este cobro no está ya registrado?');
    if (!window.confirm(question)) return;
    const request = generation;
    busy = true;
    panel.querySelectorAll('button').forEach(item => { item.disabled = true; });
    const {error} = await supabaseClient.rpc('ciclik_save_daily_entry', {
      p_id: entry.id, p_day: day, p_description: description, p_amount_cents: amount,
      p_payment_method: method, p_entry_kind: values.get('kind'), p_status: status
    });
    if (request !== generation || panel.hidden) return;
    busy = false;
    if (error) {
      panel.querySelectorAll('button').forEach(item => { item.disabled = false; });
      setNotice(text('No s’ha pogut confirmar. Reintenta el mateix apunt; no el creïs de nou.', 'No se pudo confirmar. Reintenta el mismo apunte; no lo crees de nuevo.'));
      return;
    }
    notice = text('Apunt revisat i desat.', 'Apunte revisado y guardado.');
    await refresh();
  }

  function renderEntry(entry) {
    const card = node('article', null, 'dailyEntry');
    if (entry.status !== 'draft') {
      card.append(node('strong', entry.description + ' · ' + money(entry.amount_cents)));
      card.append(node('p', entry.status === 'ignored' ? text('Exclòs del recompte', 'Excluido del recuento') : text('Confirmat', 'Confirmado')));
      return card;
    }
    const form = node('form', null, 'dailyForm');
    form.addEventListener('submit', event => { event.preventDefault(); saveEntry(entry, form, 'confirmed'); });
    const description = field(form, text('Concepte', 'Concepto'), 'description', entry.description);
    description.required = true;
    description.maxLength = 300;
    const amount = field(form, text('Import (€)', 'Importe (€)'), 'amount', (entry.amount_cents / 100).toFixed(2));
    amount.inputMode = 'decimal';
    amount.required = true;
    select(form, text('Cobrament', 'Cobro'), 'method', entry.payment_method, [
      ['unknown', text('Pendent de confirmar', 'Pendiente de confirmar')],
      ['cash', text('Efectiu', 'Efectivo')], ['bizum', 'Bizum']
    ]);
    select(form, text('Tipus', 'Tipo'), 'kind', entry.entry_kind, [
      ['sale', text('Venda', 'Venta')], ['donation', text('Donatiu', 'Donación')]
    ]);
    if ((report.sales || []).some(sale => !sale.voided_at && sale.total_cents === entry.amount_cents)) {
      card.append(node('p', text('Ja hi ha una venda del mateix import. Comprova si és la mateixa abans de confirmar.', 'Ya hay una venta del mismo importe. Comprueba si es la misma antes de confirmar.'), 'dailyWarning'));
    }
    const actions = node('div', null, 'euroActions');
    const confirm = node('button', text('Confirmar ingrés', 'Confirmar ingreso'));
    confirm.type = 'submit';
    confirm.disabled = busy;
    actions.append(confirm, button(text('Ja registrat / excloure', 'Ya registrado / excluir'), () => saveEntry(entry, form, 'ignored')));
    form.append(actions);
    card.append(form);
    return card;
  }

  function render() {
    panel.replaceChildren();
    const head = node('div', null, 'adminPanelHead');
    head.append(node('h2', text('Vendes del dia', 'Ventas del día')), button(text('← Administració', '← Administración'), () => {
      generation++;
      panel.hidden = true;
      admin.hidden = false;
      busy = false;
      admin.scrollIntoView({block: 'start'});
    }));
    panel.append(head);
    const status = node('p', notice, 'euroNotice');
    status.setAttribute('role', 'status');
    panel.append(status);
    const date = node('input');
    date.type = 'date';
    date.value = day;
    date.disabled = busy;
    date.setAttribute('aria-label', text('Dia del recompte', 'Día del recuento'));
    date.addEventListener('change', () => {
      if (!date.value) return;
      day = date.value;
      notice = '';
      refresh();
    });
    panel.append(date, button(text('Actualitzar', 'Actualizar'), refresh));
    if (!report) return;
    const totals = node('div', null, 'euroSummary');
    for (const [label, cents] of [
      [text('Efectiu', 'Efectivo'), report.summary.cash_cents], ['Bizum', report.summary.bizum_cents],
      [text('Vendes', 'Ventas'), report.summary.sales_cents], [text('Donatius', 'Donaciones'), report.summary.donations_cents],
      [text('Total ingressat', 'Total ingresado'), report.summary.total_cents]
    ]) totals.append(node('strong', label + ' · ' + money(Number(cents))));
    panel.append(totals);

    const count = counts.get(day) || {opening: '0', counted: ''};
    counts.set(day, count);
    const cash = node('section', null, 'euroCart');
    cash.append(node('h3', text('Recompte de diners', 'Recuento de dinero')));
    const form = node('div', null, 'dailyForm');
    const opening = field(form, text('Canvi inicial de caixa (€)', 'Cambio inicial de caja (€)'), 'opening', count.opening);
    const counted = field(form, text('Diners comptats a caixa (€)', 'Dinero contado en caja (€)'), 'counted', count.counted);
    // Keep the Spanish label separate from the input name.
    counted.parentNode.firstChild.textContent = text('Diners comptats a caixa (€)', 'Dinero contado en caja (€)');
    opening.inputMode = counted.inputMode = 'decimal';
    const result = node('p', '', 'dailyDifference');
    result.setAttribute('aria-live', 'polite');
    function updateCount() {
      count.opening = opening.value;
      count.counted = counted.value;
      const start = window.CiclikEuro.parseCents(opening.value);
      const actual = window.CiclikEuro.parseCents(counted.value);
      if (start == null) { result.textContent = text('Revisa el canvi inicial.', 'Revisa el cambio inicial.'); return; }
      const expected = start + Number(report.summary.cash_cents);
      result.textContent = text('Efectiu esperat: ', 'Efectivo esperado: ') + money(expected);
      if (actual != null) result.textContent += text(' · Diferència: ', ' · Diferencia: ') + money(actual - expected);
      else if (counted.value.trim()) result.textContent += text(' · Revisa l’import comptat.', ' · Revisa el importe contado.');
    }
    opening.addEventListener('input', updateCount);
    counted.addEventListener('input', updateCount);
    updateCount();
    cash.append(form, result, node('p', text('El càlcul afegeix el canvi inicial a l’efectiu confirmat. Bizum i apunts pendents en queden fora. El recompte escrit es conserva només mentre mantens aquesta pàgina oberta.', 'El cálculo suma el cambio inicial al efectivo confirmado. Bizum y apuntes pendientes quedan fuera. El recuento escrito se conserva solo mientras mantienes esta página abierta.'), 'euroMuted'));
    panel.append(cash, node('h3', text('Vendes ja registrades', 'Ventas ya registradas')));
    for (const sale of report.sales || []) {
      if (sale.voided_at) continue;
      const card = node('article', null, 'dailyEntry');
      card.append(node('strong', money(sale.total_cents) + ' · ' + (sale.payment_method === 'cash' ? text('Efectiu', 'Efectivo') : 'Bizum')));
      for (const item of sale.items || []) card.append(node('p', item.quantity + ' × ' + text(item.name_ca, item.name_es) + ' · ' + money(item.unit_cents)));
      panel.append(card);
    }
    panel.append(node('h3', text('Apunts de la llibreta / manuals', 'Apuntes de la libreta / manuales')), node('p', text('Els pendents no sumen als totals. Confirma la venda o exclou-la si ja està registrada.', 'Los pendientes no suman en los totales. Confirma la venta o exclúyela si ya está registrada.'), 'dailyWarning'));
    for (const entry of report.entries || []) panel.append(renderEntry(entry));
    panel.append(button(text('Afegir apunt manual', 'Añadir apunte manual'), () => {
      const draft = {id: crypto.randomUUID(), description: '', amount_cents: 0, payment_method: 'unknown', entry_kind: 'sale', status: 'draft'};
      report.entries.push(draft);
      render();
    }));
  }

  const tile = button('', open);
  tile.id = 'adminTileDailySales';
  tile.className = 'adminPanelTile adminPanelTileButton';
  tile.append(node('span', 'Vendes del dia', 'lgCa'), node('span', 'Ventas del día', 'lgEs'));
  admin.querySelector('.adminPanelTiles').prepend(tile);

  async function open() {
    const request = ++generation;
    const {data: {user}, error} = await supabaseClient.auth.getUser();
    if (request !== generation) return;
    if (error || !user) { window.alert(text('Inicia sessió com a administradora.', 'Inicia sesión como administradora.')); return; }
    const {data: staff, error: roleError} = await supabaseClient.from('ciclik_users').select('role').eq('user_id', user.id).maybeSingle();
    if (request !== generation) return;
    if (roleError || staff?.role !== 'admin') { window.alert(text('Accés reservat a administració.', 'Acceso reservado a administración.')); return; }
    admin.hidden = true;
    panel.hidden = false;
    notice = '';
    panel.scrollIntoView({block: 'start'});
    await refresh();
  }
  supabaseClient.auth.onAuthStateChange(event => {
    if (event === 'SIGNED_OUT' || event === 'SIGNED_IN') {
      generation++;
      panel.hidden = true;
      panel.replaceChildren();
      counts.clear();
      report = null;
      busy = false;
    }
  });
  document.addEventListener('visibilitychange', () => {
    if (!document.hidden && !panel.hidden && !busy) refresh();
  });
  ['caBtn', 'esBtn'].forEach(id => document.getElementById(id)?.addEventListener('click', () => {
    if (!panel.hidden && !busy) render();
  }));
})();

