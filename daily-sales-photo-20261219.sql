-- Photo dated 19/12/2026. Amounts and descriptions are editable drafts.
insert into ciclik_private.daily_cash_entries(source_key,entry_day,description,amount_cents,payment_method,entry_kind) values
('market-20261219-note-1','2026-12-19','Bufanda',100,'cash','sale'),
('market-20261219-note-2','2026-12-19','Percha / penja-robes — confirmar descripció',300,'unknown','sale'),
('market-20261219-note-3','2026-12-19','Samarreta',300,'cash','sale'),
('market-20261219-note-4','2026-12-19','2 jerseis (10 + 10 €) + bossa (1 €)',2100,'bizum','sale'),
('market-20261219-note-5','2026-12-19','Peça de festa + shorts + bossa de pell — nota: donatiu roll-up; confirmar venda o donatiu',2000,'unknown','sale'),
('market-20261219-note-6','2026-12-19','Vestit de festa, dona cabells blancs — confirmar import',500,'unknown','sale')
on conflict(source_key) do nothing;
