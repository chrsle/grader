// All database access. It runs only on the server, with the service role key: the tables
// hold student work, so row level security gives browsers no access at all
// (supabase/migrations).
import { createClient } from '@supabase/supabase-js';
import { DB_TABLES } from './constants';
import { RequestError } from './http';

// Created on first use, so a build without settings still succeeds.
let client = null;
export function getSupabaseAdmin() {
  const url = process.env.SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) throw new RequestError('Saving is not set up on this server yet.', 503);
  client ??= createClient(url, key, { auth: { persistSession: false } });
  return client;
}

async function run(query) {
  const { data, error } = await query;
  if (error) throw error;
  return data;
}

export const getKeys = () => run(getSupabaseAdmin().from(DB_TABLES.ANSWER_KEYS)
  .select('id, extracted_text, created_at').order('created_at', { ascending: false }).limit(50));

export const saveKeyText = (keyText) => run(getSupabaseAdmin().from(DB_TABLES.ANSWER_KEYS)
  .insert({ extracted_text: keyText }).select('id, extracted_text, created_at').single());

export const deleteKey = (id) => run(getSupabaseAdmin().from(DB_TABLES.ANSWER_KEYS).delete().eq('id', id));

export const saveResult = ({ testType, studentName, studentAnswers, verificationResult }) =>
  run(getSupabaseAdmin().from(DB_TABLES.TEST_RESULTS).insert({
    test_type: testType, student_name: studentName,
    student_answers: studentAnswers, verification_result: verificationResult,
  }));
