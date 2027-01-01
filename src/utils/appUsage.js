// Counting checks made by the iPhone app. The rules run in one database function, so two
// requests at once can't both take the last check.
import { getSupabaseAdmin } from './supabase-server';

/** The most checks all app users together can make in a day: the ceiling on what OpenAI can cost. */
const dailyCap = () => {
  const cap = parseInt(process.env.APP_DAILY_CHECK_CAP, 10);
  return Number.isNaN(cap) ? 1000 : cap;
};

async function rpc(name, args) {
  const { data, error } = await getSupabaseAdmin().rpc(name, args);
  if (error) throw error; // no count, no check
  return data;
}

/** @returns {Promise<{outcome: 'ok' | 'limit' | 'busy', used: number}>} */
export const takeCheck = ({ account, limit }) =>
  rpc('grader_take_check', { p_account: account, p_limit: limit, p_daily_cap: dailyCap() });

export const returnCheck = ({ account }) =>
  rpc('grader_return_check', { p_account: account }).catch(error => console.error('Could not return a check', error));
