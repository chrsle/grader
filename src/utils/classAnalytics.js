import { COMMON_MISTAKES_DISPLAY_LIMIT, DEFAULT_RUBRIC, getGradeDistribution } from './constants';

/** Class statistics for scored results. Papers that could not be checked are left out. */
export function analyzeClass(scoredResults, rubric = DEFAULT_RUBRIC) {
  const graded = scoredResults.filter(r => r.graded);
  if (graded.length === 0) return null;

  const percentages = graded.map(r => r.percentage);
  const average = percentages.reduce((a, b) => a + b, 0) / percentages.length;
  const sorted = [...percentages].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  const passingScore = rubric?.passingScore ?? DEFAULT_RUBRIC.passingScore;

  const questions = {};
  for (const { verificationResult } of graded) {
    for (const q of verificationResult) {
      const stats = questions[q.questionNumber] ??= {
        questionNumber: q.questionNumber, text: q.text, correctAnswer: q.correctAnswer,
        correctCount: 0, totalCount: 0, wrongAnswers: {},
      };
      stats.totalCount++;
      if (q.correct) {
        stats.correctCount++;
      } else {
        const answer = q.studentAnswer || 'No answer';
        stats.wrongAnswers[answer] = (stats.wrongAnswers[answer] || 0) + 1;
      }
    }
  }
  const questionAnalysis = Object.values(questions).map(q => ({
    ...q,
    successRate: (q.correctCount / q.totalCount) * 100,
    missedCount: q.totalCount - q.correctCount,
  })).sort((a, b) => a.successRate - b.successRate);

  return {
    studentScores: graded,
    overall: {
      average,
      median: sorted.length % 2 === 0 ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle],
      highest: sorted[sorted.length - 1],
      lowest: sorted[0],
      passRate: (percentages.filter(p => p >= passingScore).length / percentages.length) * 100,
      perfectScores: percentages.filter(p => p === 100).length,
      stdDev: Math.sqrt(percentages.reduce((sum, p) => sum + (p - average) ** 2, 0) / percentages.length),
      totalStudents: graded.length,
    },
    distribution: getGradeDistribution(percentages),
    questionAnalysis,
    commonMistakes: questionAnalysis.filter(q => q.missedCount > 0).slice(0, COMMON_MISTAKES_DISPLAY_LIMIT)
      .map(q => ({
        ...q,
        commonWrongAnswers: Object.entries(q.wrongAnswers).sort((a, b) => b[1] - a[1]).slice(0, 2),
      })),
  };
}
