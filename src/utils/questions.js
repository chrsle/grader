// Reads numbered questions and answers out of plain text. The iPhone app has the same
// rules: both are tested against shared/question-cases.json.

// "1.", "1)", "Q1:", "Question 1:", "Problem 1)", "#1."
const QUESTION = /^(?:Q(?:uestion)?\s*|Problem\s*|#)?(\d{1,3})(?:[):]|\.(?=(\d?)))\s*(.*)$/i;
// "Answer: 4" or "Ans: 4", on its own line or after the question.
const ANSWER = /(?:^|\s)ans(?:wer)?\s*[:=]\s*(.*)$/i;

/** @returns {{number: string, text: string, answer: string}[]} */
export function parseQuestions(text) {
  const questions = [];
  for (const raw of String(text).split(/\r?\n/)) {
    const line = raw.trim();
    if (!line) continue;
    const start = startOfQuestion(line, questions[questions.length - 1]);
    if (start) questions.push({ number: String(Number(start[1])), text: '', answer: '' });
    const question = questions[questions.length - 1];
    if (!question) continue;

    const rest = start ? start[3] : line;
    const answer = rest.match(ANSWER);
    const words = (answer ? rest.slice(0, answer.index) : rest).trim();
    if (answer) question.answer = answer[1].trim();
    if (words) question.text = question.text ? `${question.text} ${words}` : words;
  }
  return questions.map(fillAnswer);
}

// Photo reading often loses the space in "2. 3 + 4". So "2.3" starts question 2 when
// question 2 is next, and is a decimal anywhere else.
function startOfQuestion(line, previous) {
  const match = line.match(QUESTION);
  if (!match || !match[2]) return match; // match[2] is a digit right after the dot
  return Number(match[1]) === Number(previous?.number ?? 0) + 1 ? match : null;
}

// Photo reading can drop one of the spaces in "48 / 6". A symbol with none, as in "3/4", stays as it is.
const evenlySpaced = (sum) => sum.replace(/([\d)%])(?:\s+([+\-−×*÷/x])\s*|([+\-−×*÷/x])\s+)(?=[\d(.])/gi, (_, before, a, b) => `${before} ${a ?? b} `);

const NUMBER = /^-?\d[\d.,/]*%?$/;

// Keys often give only the answers ("1. 12") or finish the sum ("1. 3 + 4 = 7").
// "Solve x + 4 = 7" is a question, so letters on the left mean there is no answer yet.
function fillAnswer(question) {
  if (question.answer) return question;
  if (NUMBER.test(question.text)) return { ...question, text: '', answer: question.text };
  const equals = question.text.lastIndexOf('=');
  const left = question.text.slice(0, equals).trim();
  const right = question.text.slice(equals + 1).trim();
  const isSum = /^[\d\s+\-−×*÷/().,%^]+$/.test(left.replace(/(\d)\s*x\s*(?=\d)/gi, '$1*'));
  return equals > 0 && isSum && NUMBER.test(right) ? { ...question, text: `${evenlySpaced(left)} =`, answer: right } : question;
}
