-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. USERS (Public Profile)
CREATE TABLE public.users (
  id UUID REFERENCES auth.users(id) PRIMARY KEY,
  email TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

-- 2. TRADING ACCOUNTS
CREATE TABLE public.trading_accounts (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES public.users(id) NOT NULL,
  name TEXT NOT NULL,
  broker TEXT,
  currency TEXT DEFAULT 'USD',
  timezone TEXT DEFAULT 'America/New_York',
  initial_balance NUMERIC DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE public.trading_accounts ENABLE ROW LEVEL SECURITY;

-- 3. TRADES
CREATE TABLE public.trades (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  account_id UUID REFERENCES public.trading_accounts(id) NOT NULL,
  user_id UUID REFERENCES public.users(id) NOT NULL,
  symbol TEXT NOT NULL,
  side TEXT CHECK (side IN ('LONG', 'SHORT')),
  status TEXT CHECK (status IN ('OPEN', 'CLOSED', 'BE', 'WIN', 'LOSS')) DEFAULT 'OPEN',
  open_date TIMESTAMPTZ NOT NULL,
  close_date TIMESTAMPTZ,
  duration_minutes NUMERIC,
  entry_price NUMERIC,
  exit_price NUMERIC,
  quantity NUMERIC,
  fees NUMERIC DEFAULT 0,
  gross_pl NUMERIC DEFAULT 0,
  net_pl NUMERIC DEFAULT 0,
  setup_rating INT CHECK (setup_rating BETWEEN 1 AND 5),
  created_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE public.trades ENABLE ROW LEVEL SECURITY;

-- 4. TAGS
CREATE TABLE public.tags (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES public.users(id) NOT NULL,
  name TEXT NOT NULL,
  type TEXT CHECK (type IN ('SETUP', 'MISTAKE', 'CUSTOM')) DEFAULT 'CUSTOM',
  color TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE public.tags ENABLE ROW LEVEL SECURITY;

-- 5. TRADE_TAGS
CREATE TABLE public.trade_tags (
  trade_id UUID REFERENCES public.trades(id) ON DELETE CASCADE,
  tag_id UUID REFERENCES public.tags(id) ON DELETE CASCADE,
  PRIMARY KEY (trade_id, tag_id)
);
ALTER TABLE public.trade_tags ENABLE ROW LEVEL SECURITY;

-- 6. NOTES
CREATE TABLE public.notes (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  trade_id UUID REFERENCES public.trades(id) ON DELETE CASCADE,
  content TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;

-- 7. ATTACHMENTS
CREATE TABLE public.attachments (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  trade_id UUID REFERENCES public.trades(id) ON DELETE CASCADE,
  file_url TEXT NOT NULL,
  file_type TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE public.attachments ENABLE ROW LEVEL SECURITY;

-- 8. IMPORT JOBS
CREATE TABLE public.import_jobs (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES public.users(id) NOT NULL,
  account_id UUID REFERENCES public.trading_accounts(id),
  status TEXT CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED')) DEFAULT 'PENDING',
  file_url TEXT,
  error_log TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE public.import_jobs ENABLE ROW LEVEL SECURITY;

-- -------------------------------------------------------------------------
-- ROW LEVEL SECURITY POLICIES
-- -------------------------------------------------------------------------

-- USERS
CREATE POLICY "Users can view own profile" ON public.users FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update own profile" ON public.users FOR UPDATE USING (auth.uid() = id);

-- TRADING ACCOUNTS
CREATE POLICY "Users can view own accounts" ON public.trading_accounts FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert own accounts" ON public.trading_accounts FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update own accounts" ON public.trading_accounts FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Users can delete own accounts" ON public.trading_accounts FOR DELETE USING (auth.uid() = user_id);

-- TRADES
CREATE POLICY "Users can view own trades" ON public.trades FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert own trades" ON public.trades FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update own trades" ON public.trades FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Users can delete own trades" ON public.trades FOR DELETE USING (auth.uid() = user_id);

-- TAGS
CREATE POLICY "Users can view own tags" ON public.tags FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert own tags" ON public.tags FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update own tags" ON public.tags FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Users can delete own tags" ON public.tags FOR DELETE USING (auth.uid() = user_id);

-- TRADE_TAGS (Indirect access via Trades)
CREATE POLICY "Users can view own trade tags" ON public.trade_tags FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = trade_tags.trade_id AND trades.user_id = auth.uid())
);
CREATE POLICY "Users can insert own trade tags" ON public.trade_tags FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = trade_tags.trade_id AND trades.user_id = auth.uid())
);
CREATE POLICY "Users can delete own trade tags" ON public.trade_tags FOR DELETE USING (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = trade_tags.trade_id AND trades.user_id = auth.uid())
);

-- NOTES (Indirect access via Trades)
CREATE POLICY "Users can view own notes" ON public.notes FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = notes.trade_id AND trades.user_id = auth.uid())
);
CREATE POLICY "Users can insert own notes" ON public.notes FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = notes.trade_id AND trades.user_id = auth.uid())
);
CREATE POLICY "Users can update own notes" ON public.notes FOR UPDATE USING (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = notes.trade_id AND trades.user_id = auth.uid())
);
CREATE POLICY "Users can delete own notes" ON public.notes FOR DELETE USING (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = notes.trade_id AND trades.user_id = auth.uid())
);

-- ATTACHMENTS (Indirect access via Trades)
CREATE POLICY "Users can view own attachments" ON public.attachments FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = attachments.trade_id AND trades.user_id = auth.uid())
);
CREATE POLICY "Users can insert own attachments" ON public.attachments FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = attachments.trade_id AND trades.user_id = auth.uid())
);
CREATE POLICY "Users can delete own attachments" ON public.attachments FOR DELETE USING (
  EXISTS (SELECT 1 FROM public.trades WHERE trades.id = attachments.trade_id AND trades.user_id = auth.uid())
);

-- IMPORT JOBS
CREATE POLICY "Users can view own import jobs" ON public.import_jobs FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can insert own import jobs" ON public.import_jobs FOR INSERT WITH CHECK (auth.uid() = user_id);

-- -------------------------------------------------------------------------
-- TRIGGER FOR NEW USERS
-- -------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user() 
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.users (id, email)
  VALUES (new.id, new.email);
  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();
