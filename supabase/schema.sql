-- User profiles table
create table public.user_profiles (
  id uuid references auth.users on delete cascade primary key,
  age int,
  gender text,
  height_cm numeric(5,1),
  weight_kg numeric(5,1),
  religion text,
  nationality text,
  vegetarian_type text,
  interest_categories text[] default '{}',
  food_allergies text[] default '{}',
  preferred_foods text[] default '{}',
  has_completed_onboarding boolean default false,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- Food logs table
create table public.food_logs (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users on delete cascade not null,
  food_name text not null,
  description text,
  calories int,
  meal_type text, -- breakfast, lunch, dinner, snack
  image_url text,
  source text default 'manual', -- manual, photo, email
  logged_at timestamptz default now(),
  ai_analysis jsonb default '{}',
  created_at timestamptz default now()
);

-- Recommendations table
create table public.recommendations (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users on delete cascade not null,
  content text not null,
  recommendation_type text, -- health, diet, suggestion
  created_at timestamptz default now()
);

-- RLS
alter table public.user_profiles enable row level security;
alter table public.food_logs enable row level security;
alter table public.recommendations enable row level security;

-- Policies
create policy "Users can manage own profile" on public.user_profiles for all using (auth.uid() = id);
create policy "Users can manage own food logs" on public.food_logs for all using (auth.uid() = user_id);
create policy "Users can manage own recommendations" on public.recommendations for all using (auth.uid() = user_id);

-- Function to auto-create profile on signup
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.user_profiles (id) values (new.id);
  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Storage bucket for food images
insert into storage.buckets (id, name, public) values ('food-images', 'food-images', true);
create policy "Anyone can view food images" on storage.objects for select using (bucket_id = 'food-images');
create policy "Authenticated users can upload food images" on storage.objects for insert with check (bucket_id = 'food-images' and auth.role() = 'authenticated');
