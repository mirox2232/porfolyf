-- ============================================================
-- База данных портфолио: записи «База данных» (таблица projects)
-- Выполните скрипт целиком: Supabase -> SQL Editor -> New query -> Run.
-- ВАЖНО: в функции is_projects_owner ниже замените почту на свою
-- (ту же, что указана у пользователя в Authentication -> Users).
-- Старые пустые таблицы projects и site_admins удаляются, настройка идёт с нуля.
-- ============================================================

-- 0. Удаляем старые таблицы и их правила (настройка с нуля)
drop view if exists public.projects_public;
drop table if exists public.projects cascade;
drop table if exists public.site_admins cascade;
drop function if exists public.is_projects_owner() cascade;

-- 1. Таблица
create table if not exists public.projects (
  id              bigint generated always as identity primary key,
  created_at      timestamptz not null default now(),
  title           text   not null check (char_length(title) between 3 and 100),
  category        text   not null check (category in ('Word 2010', 'Blender-3D', 'Figma', 'UX/UI', 'Безопасность')),
  date            date   not null,
  link            text   check (link is null or link = '' or link ~* '^(https?://|[a-zA-Z0-9_-]+\.html)'),
  description     text   not null check (char_length(description) between 10 and 500),
  tags            text[] not null default '{}' check (cardinality(tags) <= 20),
  private_contact text   check (private_contact is null or private_contact = ''
                                or (char_length(private_contact) <= 100 and private_contact ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'))
);

-- 2. Владелец сайта (только эта почта может читать скрытые контакты, менять и удалять записи)
create or replace function public.is_projects_owner() returns boolean
language sql stable as $$
  select coalesce(auth.jwt() ->> 'email', '') = 'm7571999@gmail.com';
$$;

-- 3. Права доступа (Row Level Security)
alter table public.projects enable row level security;

revoke all on public.projects from anon, authenticated;
grant insert on public.projects to anon, authenticated;
grant select, update, delete on public.projects to authenticated;

drop policy if exists "visitors can add projects" on public.projects;
create policy "visitors can add projects" on public.projects
  for insert to anon, authenticated with check (true);

drop policy if exists "owner can read projects" on public.projects;
create policy "owner can read projects" on public.projects
  for select to authenticated using (public.is_projects_owner());

drop policy if exists "owner can update projects" on public.projects;
create policy "owner can update projects" on public.projects
  for update to authenticated using (public.is_projects_owner()) with check (public.is_projects_owner());

drop policy if exists "owner can delete projects" on public.projects;
create policy "owner can delete projects" on public.projects
  for delete to authenticated using (public.is_projects_owner());

-- 4. Публичное представление БЕЗ скрытого контакта: его видят все посетители
create or replace view public.projects_public
  with (security_invoker = false) as
  select id, created_at, title, category, date, link, description, tags
  from public.projects;

revoke all on public.projects_public from anon, authenticated;
grant select on public.projects_public to anon, authenticated;

-- 5. Пять тестовых записей (добавляются только если таблица пуста, скрипт можно запускать повторно)
insert into public.projects (title, category, date, link, description, tags)
select * from (values
  ('3D-модель энергетической сферы Rassengan', 'Blender-3D', date '2026-11-28', 'blender-3D.html',
   'Объёмная 3D-модель с вихревой структурой, модификаторами сглаживания и настройкой свечения Emission в Shader Editor.',
   array['Blender','3D','Emission','рендер']),
  ('Low-Poly сцена «Рабочий стол» (Hello Neighbor)', 'Blender-3D', date '2026-12-01', 'blender-3D.html',
   'Низкополигональная композиция рабочего места с монитором, колонками, кружкой, замком с ключом и рендерами с трёх ракурсов.',
   array['Blender','Low-Poly','моделирование']),
  ('Сборка ПК и расчёт бюджета под веб-разработку и 3D', 'Word 2010', date '2026-12-03', 'exercise-1.html',
   'Подбор комплектующих на базе AMD Ryzen 5 5600 и RTX 4060, проверка совместимости сокетов и интерфейсов, итоговая смета.',
   array['железо','сборка ПК','диагностика']),
  ('Стратегия резервного копирования по правилу 3–2–1', 'Безопасность', date '2026-12-05', 'exercise-1.html',
   'Сравнительный анализ внешних HDD/SSD и облачных хранилищ, регламент восстановления данных и настройки МФА.',
   array['безопасность','бэкап','3-2-1']),
  ('Адаптивный интерфейс портфолио со светлой и тёмной темой', 'UX/UI', date '2026-12-08', 'uxui-1.html',
   'Реализация CSS-переменных, переключения темы, интерактивного поиска по заданиям и фильтрации работ на чистом JavaScript.',
   array['HTML','CSS','JavaScript','UX/UI'])
) as seed(title, category, date, link, description, tags)
where not exists (select 1 from public.projects);
