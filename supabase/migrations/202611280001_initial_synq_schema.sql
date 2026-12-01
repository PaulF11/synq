create extension if not exists pgcrypto;

create table if not exists public.student_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  email text not null unique,
  program text,
  avatar_url text,
  qr_identifier text not null unique default encode(gen_random_bytes(16), 'hex'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.quizzes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.student_profiles(id) on delete cascade,
  title text not null,
  subject text not null,
  difficulty text not null,
  time_limit_minutes integer not null check (time_limit_minutes > 0),
  published boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.quiz_questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  position integer not null check (position > 0),
  prompt text not null,
  question_type text not null default 'multiple_choice',
  explanation text,
  options jsonb not null,
  correct_option integer,
  unique (quiz_id, position)
);

create table if not exists public.quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  student_id uuid not null references public.student_profiles(id) on delete cascade,
  score integer not null check (score between 0 and 100),
  completed_at timestamptz not null default now(),
  unique (quiz_id, student_id, completed_at)
);

create table if not exists public.quiz_answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.quiz_attempts(id) on delete cascade,
  question_id uuid not null references public.quiz_questions(id) on delete cascade,
  selected_option integer not null,
  is_correct boolean not null,
  unique (attempt_id, question_id)
);

create table if not exists public.discussions (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.student_profiles(id) on delete cascade,
  title text not null,
  subject text not null,
  body text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.discussion_answers (
  id uuid primary key default gen_random_uuid(),
  discussion_id uuid not null references public.discussions(id) on delete cascade,
  author_id uuid not null references public.student_profiles(id) on delete cascade,
  body text not null,
  accepted boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.answer_votes (
  answer_id uuid not null references public.discussion_answers(id) on delete cascade,
  student_id uuid not null references public.student_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (answer_id, student_id)
);

create table if not exists public.study_materials (
  id uuid primary key default gen_random_uuid(),
  uploader_id uuid not null references public.student_profiles(id) on delete cascade,
  title text not null,
  subject text not null,
  file_path text not null,
  file_size bigint not null check (file_size >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.student_profiles(id) on delete cascade,
  recipient_id uuid not null references public.student_profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  unique (requester_id, recipient_id),
  check (requester_id <> recipient_id)
);

create table if not exists public.friendships (
  student_a uuid not null references public.student_profiles(id) on delete cascade,
  student_b uuid not null references public.student_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (student_a, student_b),
  check (student_a < student_b)
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.student_profiles(id) on delete cascade,
  type text not null,
  title text not null,
  body text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.student_points (
  student_id uuid primary key references public.student_profiles(id) on delete cascade,
  points integer not null default 0 check (points >= 0),
  updated_at timestamptz not null default now()
);

create index if not exists quizzes_published_idx on public.quizzes(published);
create index if not exists quiz_attempts_student_idx on public.quiz_attempts(student_id);
create index if not exists discussions_subject_idx on public.discussions(subject);
create index if not exists study_materials_subject_idx on public.study_materials(subject);

alter table public.student_profiles enable row level security;
alter table public.quizzes enable row level security;
alter table public.quiz_questions enable row level security;
alter table public.quiz_attempts enable row level security;
alter table public.quiz_answers enable row level security;
alter table public.discussions enable row level security;
alter table public.discussion_answers enable row level security;
alter table public.answer_votes enable row level security;
alter table public.study_materials enable row level security;
alter table public.friend_requests enable row level security;
alter table public.friendships enable row level security;
alter table public.notifications enable row level security;
alter table public.student_points enable row level security;

create policy "profiles read public fields" on public.student_profiles
  for select to authenticated using (true);
create policy "profiles own update" on public.student_profiles
  for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

create policy "published quizzes readable" on public.quizzes
  for select to authenticated using (published or owner_id = auth.uid());
create policy "owners create quizzes" on public.quizzes
  for insert to authenticated with check (owner_id = auth.uid());
create policy "owners update quizzes" on public.quizzes
  for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy "quiz questions follow quiz access" on public.quiz_questions
  for select to authenticated using (
    exists (
      select 1 from public.quizzes q
      where q.id = quiz_id and (q.published or q.owner_id = auth.uid())
    )
  );

create policy "own quiz attempts" on public.quiz_attempts
  for select to authenticated using (student_id = auth.uid());
create policy "create own quiz attempts" on public.quiz_attempts
  for insert to authenticated with check (student_id = auth.uid());

create policy "discussions readable" on public.discussions
  for select to authenticated using (true);
create policy "create discussions" on public.discussions
  for insert to authenticated with check (author_id = auth.uid());
create policy "owners update discussions" on public.discussions
  for update to authenticated using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy "owners delete discussions" on public.discussions
  for delete to authenticated using (author_id = auth.uid());

create policy "discussion answers readable" on public.discussion_answers
  for select to authenticated using (true);
create policy "create discussion answers" on public.discussion_answers
  for insert to authenticated with check (author_id = auth.uid());
create policy "owners update answers" on public.discussion_answers
  for update to authenticated using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy "owners delete answers" on public.discussion_answers
  for delete to authenticated using (author_id = auth.uid());

create policy "votes own insert" on public.answer_votes
  for insert to authenticated with check (student_id = auth.uid());
create policy "votes own delete" on public.answer_votes
  for delete to authenticated using (student_id = auth.uid());

create policy "materials readable" on public.study_materials
  for select to authenticated using (true);
create policy "owners upload materials" on public.study_materials
  for insert to authenticated with check (uploader_id = auth.uid());
create policy "owners delete materials" on public.study_materials
  for delete to authenticated using (uploader_id = auth.uid());

create policy "own friend requests" on public.friend_requests
  for select to authenticated using (requester_id = auth.uid() or recipient_id = auth.uid());
create policy "create friend requests" on public.friend_requests
  for insert to authenticated with check (requester_id = auth.uid());
create policy "respond to friend requests" on public.friend_requests
  for update to authenticated using (recipient_id = auth.uid()) with check (recipient_id = auth.uid());

create policy "friendships visible" on public.friendships
  for select to authenticated using (student_a = auth.uid() or student_b = auth.uid());

create policy "own notifications" on public.notifications
  for select to authenticated using (recipient_id = auth.uid());
create policy "update own notifications" on public.notifications
  for update to authenticated using (recipient_id = auth.uid()) with check (recipient_id = auth.uid());

create policy "leaderboard points readable" on public.student_points
  for select to authenticated using (true);
