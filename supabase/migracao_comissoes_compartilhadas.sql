-- ============================================================================
-- COMISSÃO COMPARTILHADA (venda 50/50 entre dois colaboradores)
--
-- Registro LEVE e isolado de cada venda compartilhada: guarda só os dados de
-- CONFERÊNCIA (cliente, nº da reserva, fornecedor, mês e comissão total), NÃO a
-- venda inteira. Serve para que AS DUAS partes — quem lançou (de_id) e quem
-- recebeu a parte (para_id) — consigam ver a divisão no relatório, mesmo que a
-- venda em si seja visível só para o dono (por RLS) e para a gestão.
--
-- Por que uma tabela separada (e não abrir a RLS de 'vendas'): assim a venda da
-- colega (passageiros, agenda, dashboard, financeiro) continua isolada; só a
-- linha de comissão compartilhada é compartilhada.
--
-- Rode no Supabase: SQL Editor -> New query -> cole isto -> Run. Idempotente.
-- ============================================================================

create table if not exists public.comissoes_compartilhadas (
  id             text primary key,     -- 'share-' + id da venda (1 por venda)
  venda_id       text,
  de_id          uuid not null,        -- quem LANÇOU a venda
  de_nome        text,
  para_id        uuid not null,        -- quem RECEBEU a metade
  para_nome      text,
  mes            text,                 -- 'YYYY-MM' (mês da venda) p/ filtrar no relatório
  data_venda     text,                 -- 'YYYY-MM-DD'
  cliente        text,
  num_reserva    text,
  fornecedor     text,
  comissao_total numeric,              -- comissão CHEIA da venda (a parte de cada um = metade)
  created_at     timestamptz default now()
);
create index if not exists comisscomp_para_idx on public.comissoes_compartilhadas(para_id);
create index if not exists comisscomp_de_idx   on public.comissoes_compartilhadas(de_id);
create index if not exists comisscomp_mes_idx  on public.comissoes_compartilhadas(mes);

alter table public.comissoes_compartilhadas enable row level security;

-- LER: as duas partes (quem lançou e quem recebeu) e a gestão.
drop policy if exists "comisscomp_ler" on public.comissoes_compartilhadas;
create policy "comisscomp_ler" on public.comissoes_compartilhadas
  for select using ( de_id = auth.uid() or para_id = auth.uid() or public.eh_gestao() );

-- INSERIR: quem lançou (em nome próprio) ou a gestão (backfill / lançar por outro).
drop policy if exists "comisscomp_inserir" on public.comissoes_compartilhadas;
create policy "comisscomp_inserir" on public.comissoes_compartilhadas
  for insert with check ( de_id = auth.uid() or public.eh_gestao() );

-- ATUALIZAR: quem lançou ou a gestão (upsert quando a venda é re-salva).
drop policy if exists "comisscomp_atualizar" on public.comissoes_compartilhadas;
create policy "comisscomp_atualizar" on public.comissoes_compartilhadas
  for update using ( de_id = auth.uid() or public.eh_gestao() );

-- EXCLUIR: quem lançou ou a gestão (quando a venda deixa de ser compartilhada ou é excluída).
drop policy if exists "comisscomp_excluir" on public.comissoes_compartilhadas;
create policy "comisscomp_excluir" on public.comissoes_compartilhadas
  for delete using ( de_id = auth.uid() or public.eh_gestao() );

-- ============================================================================
-- FIM. Depois de rodar: abra o sistema como ADMIN uma vez (ele cria os registros
-- das vendas compartilhadas que já existiam). Daí cada colaboradora, ao recarregar,
-- passa a ver no relatório tanto o que compartilhou quanto o que recebeu.
-- ============================================================================
