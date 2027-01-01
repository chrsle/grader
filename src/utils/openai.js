import OpenAI from 'openai';
import { OPENAI_MODEL, OPENAI_MAX_TOKENS } from './constants';
import { RequestError } from './http';

// Created on first use, so a build without a key still succeeds.
let client = null;
function getClient() {
  if (!process.env.OPENAI_API_KEY) {
    throw new RequestError('Checking is not set up on this server yet.', 503);
  }
  client ??= new OpenAI({ apiKey: process.env.OPENAI_API_KEY, maxRetries: 1, timeout: 45_000 });
  return client;
}

/** Asks for a JSON object and returns it parsed. Never returns half an answer. */
export async function askForJson({ system, user, temperature }) {
  let choice;
  try {
    const response = await getClient().chat.completions.create({
      model: OPENAI_MODEL,
      messages: [{ role: 'system', content: system }, { role: 'user', content: user }],
      response_format: { type: 'json_object' },
      max_completion_tokens: OPENAI_MAX_TOKENS,
      // The model reasons unless told not to, which would use up the tokens above and refuse a temperature.
      reasoning_effort: 'none',
      store: false, // don't keep completions in the OpenAI dashboard
      temperature,
    });
    choice = response.choices?.[0];
  } catch (error) {
    if (error instanceof RequestError) throw error;
    // The status is enough to diagnose this; the message can quote the student's work.
    console.error(`OpenAI request failed with status ${error.status ?? 'none'} (${error.name})`);
    throw new RequestError('The checking service did not answer. Please try again.', 502);
  }
  try {
    if (choice.finish_reason === 'length') throw new Error('cut off');
    const answer = JSON.parse(choice.message.content);
    if (answer && typeof answer === 'object') return answer;
    throw new Error('not an object');
  } catch {
    throw new RequestError('The checking service sent back an answer we could not read. Please try again.', 502);
  }
}
