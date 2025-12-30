
-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- USERS TABLE
create table public.users (
  id uuid references auth.users not null primary key,
  email text unique not null,
  name text not null,
  role text check (role in ('buyer', 'seller', 'mechanic')) not null default 'buyer',
  avatar text,
  shop_name text,
  phone_number text,
  address text,
  is_verified boolean default false,
  specialties text[],
  rating numeric default 0,
  completed_inspections integer default 0,
  hourly_rate numeric,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Enable RLS for users
alter table public.users enable row level security;

-- Policies for users
create policy "Public profiles are viewable by everyone" 
  on public.users for select using (true);

create policy "Users can insert their own profile" 
  on public.users for insert with check (auth.uid() = id);

create policy "Users can update own profile" 
  on public.users for update using (auth.uid() = id);

-- LISTINGS TABLE
create table public.listings (
  id uuid default uuid_generate_v4() primary key,
  title text not null,
  price numeric not null,
  category text not null,
  images text[] not null default '{}',
  year integer not null,
  mileage integer,
  color text,
  condition integer check (condition >= 1 and condition <= 10),
  description text,
  seller_id uuid references public.users(id) not null,
  seller_type text check (seller_type in ('individual', 'pro')),
  status text check (status in ('new', 'used', 'imported')),
  location text not null,
  is_boosted boolean default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Enable RLS for listings
alter table public.listings enable row level security;

-- Policies for listings
create policy "Listings are viewable by everyone" 
  on public.listings for select using (true);

create policy "Authenticated users can insert listings" 
  on public.listings for insert with check (auth.role() = 'authenticated');

create policy "Users can update own listings" 
  on public.listings for update using (auth.uid() = seller_id);

create policy "Users can delete own listings" 
  on public.listings for delete using (auth.uid() = seller_id);

-- APPOINTMENTS TABLE
create table public.appointments (
  id uuid default uuid_generate_v4() primary key,
  mechanic_id uuid references public.users(id) not null,
  buyer_id uuid references public.users(id) not null,
  seller_id uuid references public.users(id),
  listing_id uuid references public.listings(id) not null,
  date timestamp with time zone not null,
  status text check (status in ('pending', 'confirmed', 'completed', 'cancelled')) default 'pending',
  type text check (type in ('inspection', 'maintenance', 'repair')) not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Enable RLS for appointments
alter table public.appointments enable row level security;

-- Policies for appointments
create policy "Users can view their own appointments" 
  on public.appointments for select using (auth.uid() = mechanic_id or auth.uid() = buyer_id or auth.uid() = seller_id);

create policy "Users can insert appointments" 
  on public.appointments for insert with check (auth.role() = 'authenticated');

create policy "Participants can update appointments" 
  on public.appointments for update using (auth.uid() = mechanic_id or auth.uid() = buyer_id);

-- QUOTES TABLE
create table public.quotes (
  id uuid default uuid_generate_v4() primary key,
  mechanic_id uuid references public.users(id) not null,
  client_id uuid references public.users(id) not null,
  title text not null,
  items jsonb not null default '[]'::jsonb,
  status text check (status in ('draft', 'sent', 'accepted', 'rejected')) default 'draft',
  total numeric not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Enable RLS for quotes
alter table public.quotes enable row level security;

-- Policies for quotes
create policy "Users can view their own quotes" 
  on public.quotes for select using (auth.uid() = mechanic_id or auth.uid() = client_id);

create policy "Mechanics can insert quotes" 
  on public.quotes for insert with check (auth.uid() = mechanic_id);

create policy "Participants can update quotes" 
  on public.quotes for update using (auth.uid() = mechanic_id or auth.uid() = client_id);

-- CHATS TABLE
create table public.chats (
  id uuid default uuid_generate_v4() primary key,
  listing_id uuid references public.listings(id),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- CHAT PARTICIPANTS TABLE
create table public.chat_participants (
  chat_id uuid references public.chats(id) on delete cascade not null,
  user_id uuid references public.users(id) on delete cascade not null,
  primary key (chat_id, user_id)
);

-- MESSAGES TABLE
create table public.messages (
  id uuid default uuid_generate_v4() primary key,
  chat_id uuid references public.chats(id) on delete cascade not null,
  sender_id uuid references public.users(id) not null,
  text text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Enable RLS for chats and messages
alter table public.chats enable row level security;
alter table public.chat_participants enable row level security;
alter table public.messages enable row level security;

-- Policies for chats
create policy "Users can view chats they are part of" 
  on public.chats for select using (
    exists (
      select 1 from public.chat_participants 
      where chat_id = id and user_id = auth.uid()
    )
  );

create policy "Users can create chats" 
  on public.chats for insert with check (auth.role() = 'authenticated');

-- Policies for chat_participants
create policy "Users can view participants of their chats" 
  on public.chat_participants for select using (
    exists (
      select 1 from public.chat_participants cp
      where cp.chat_id = chat_id and cp.user_id = auth.uid()
    )
  );

create policy "Users can add participants" 
  on public.chat_participants for insert with check (auth.role() = 'authenticated');

-- Policies for messages
create policy "Users can view messages in their chats" 
  on public.messages for select using (
    exists (
      select 1 from public.chat_participants 
      where chat_id = messages.chat_id and user_id = auth.uid()
    )
  );

create policy "Users can send messages to their chats" 
  on public.messages for insert with check (
    exists (
      select 1 from public.chat_participants 
      where chat_id = messages.chat_id and user_id = auth.uid()
    )
  );

-- NOTIFICATIONS TABLE
create table public.notifications (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references public.users(id) not null,
  title text not null,
  body text not null,
  read boolean default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Enable RLS for notifications
alter table public.notifications enable row level security;

-- Policies for notifications
create policy "Users can view their own notifications" 
  on public.notifications for select using (auth.uid() = user_id);

create policy "System can insert notifications" 
  on public.notifications for insert with check (true); -- Ideally restricted to server-side or specific triggers

create policy "Users can update their own notifications" 
  on public.notifications for update using (auth.uid() = user_id);

-- STORAGE BUCKETS
-- Note: You'll need to create a bucket named 'listings' and 'avatars' in the Supabase dashboard manually or via API if possible.
-- Policies for storage are separate.

