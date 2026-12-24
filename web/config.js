// Copiar desde Supabase > Project Settings > API
const SUPABASE_URL = "https://psiamepyzjzqsqwfcdnw.supabase.co";
const SUPABASE_KEY = "sb_publishable_EdJ7dLWNnbIZlYt6Y9wWDQ_VYLV3ihH";   // anon / publishable. NUNCA la secret o service_role

const db = supabase.createClient(SUPABASE_URL, SUPABASE_KEY);
const $ = id => document.getElementById(id);
const esc = t => String(t).replace(/[&<>"']/g, c => "&#" + c.charCodeAt(0) + ";");
const soles = n => "S/ " + Number(n).toFixed(2);
