// How a checked paper becomes a score. Every screen, export and email uses this, and
// the iPhone app has the same rules: both are tested against shared/scoring-cases.json.
import { DEFAULT_RUBRIC, getLetterGrade } from './constants';

/** Points for a question: the rubric's own value, else the answer key's, else 1. */
export function questionPoints(question, rubric) {
  return rubric?.questionWeights?.[question.questionNumber] ?? question.points ?? 1;
}

/** A paper that could not be checked has no score. It is not a zero. */
export function scoreResult(result, rubric = DEFAULT_RUBRIC) {
  const answers = Array.isArray(result.verificationResult) ? result.verificationResult : [];
  if (result.error || answers.length === 0) {
    return { graded: false, correct: 0, total: 0, earned: 0, possible: 0, percentage: 0 };
  }
  const partialShare = rubric?.allowPartialCredit ? (rubric.partialCreditPercentage ?? 0) / 100 : 0;
  let correct = 0, earned = 0, possible = 0;
  for (const answer of answers) {
    const points = questionPoints(answer, rubric);
    possible += points;
    if (answer.correct) {
      correct += 1;
      earned += points;
    } else if (answer.partial) {
      earned += points * partialShare;
    }
  }
  return {
    graded: true, correct, total: answers.length,
    earned: round(earned), possible: round(possible),
    percentage: possible > 0 ? round((earned / possible) * 100) : 0,
  };
}

/** The grade to show for a percentage. Empty when the teacher chose percentages only. */
export function gradeLabel(percentage, rubric = DEFAULT_RUBRIC) {
  switch (rubric?.gradeScale) {
    case 'percentage':
      return '';
    case 'passfail':
      return percentage >= (rubric.passingScore ?? DEFAULT_RUBRIC.passingScore) ? 'Pass' : 'Fail';
    case 'plusminus': {
      const letter = getLetterGrade(percentage);
      if (letter === 'F') return letter;
      if (percentage >= 100) return 'A+';
      const ones = percentage % 10;
      return letter + (ones >= 7 ? '+' : ones < 3 ? '-' : '');
    }
    default:
      return getLetterGrade(percentage);
  }
}

const round = (value) => Math.round(value * 100) / 100;
