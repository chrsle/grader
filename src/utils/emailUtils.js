// Email utilities for sending grade notifications
import { GRADE_BOUNDARIES, DEFAULT_PASSING_THRESHOLD } from './constants';
import { gradeLabel } from './scoring';

/**
 * Generate email content for a student
 */
export const generateStudentEmail = (result, analytics = null, rubric) => {
  const { verificationResult, earned, possible } = result;
  const percentage = result.percentage.toFixed(1);
  const grade = gradeLabel(result.percentage, rubric);

  const subject = `Your ${result.testType} Results`;

  const body = `
Dear ${result.studentName},

Your ${result.testType} has been graded. Here are your results:

Score: ${earned}/${possible} (${percentage}%)${grade ? `
Grade: ${grade}` : ''}

Question Breakdown:
${verificationResult.map(q => `
  Question ${q.questionNumber}: ${q.correct ? '✓ Correct' : q.partial ? '◐ Partly correct' : '✗ Incorrect'}
  Your Answer: ${q.studentAnswer}
  ${!q.correct ? `Correct Answer: ${q.correctAnswer}` : ''}
  ${q.explanation ? `Explanation: ${q.explanation}` : ''}
`).join('\n')}

${analytics ? `
Class Statistics:
- Class Average: ${analytics.overall.average.toFixed(1)}%
- Your Percentile: ${calculatePercentile(percentage, analytics.studentScores)}
` : ''}

If you have any questions, please reach out to your instructor.

Best regards,
Your Instructor
  `.trim();

  return { subject, body };
};

/**
 * Generate parent notification email
 */
export const generateParentEmail = (studentName, results, analytics = null, rubric) => {
  const latestResult = results[results.length - 1];
  const { earned, possible } = latestResult;
  const percentage = latestResult.percentage.toFixed(1);
  const grade = gradeLabel(latestResult.percentage, rubric);

  const subject = `Grade Update for ${studentName}`;

  const body = `
Dear Parent/Guardian,

This is to inform you about ${studentName}'s recent academic performance.

Recent Assessment: ${latestResult?.testType || 'Assessment'}
Score: ${earned}/${possible} (${percentage}%)${grade ? `
Grade: ${grade}` : ''}

${analytics ? `
How ${studentName} compares to the class:
- Class Average: ${analytics.overall.average.toFixed(1)}%
- ${studentName}'s Score: ${percentage}%
` : ''}

${parseFloat(percentage) < (rubric?.passingScore ?? DEFAULT_PASSING_THRESHOLD) ? `
We noticed that ${studentName} may need additional support in this subject.
Please consider scheduling a meeting to discuss strategies for improvement.
` : parseFloat(percentage) >= GRADE_BOUNDARIES.A ? `
Congratulations! ${studentName} is performing excellently in this subject.
` : ''}

Please don't hesitate to reach out if you have any questions.

Best regards,
${studentName}'s Instructor
  `.trim();

  return { subject, body };
};

/**
 * Open email client with pre-filled content
 */
export const openEmailClient = (to, subject, body) => {
  const mailtoLink = `mailto:${encodeURIComponent(to)}?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(body)}`;
  window.location.href = mailtoLink;
};

/** Every student's email as text, to copy into an email app. */
export const bulkEmailText = (results, studentEmails = {}, analytics = null, rubric) =>
  results.filter(r => r.graded).map(result => {
    const { subject, body } = generateStudentEmail(result, analytics, rubric);
    return `To: ${studentEmails[result.studentName] || '[EMAIL]'}\nSubject: ${subject}\n\n${body}\n`;
  }).join('\n-----------------------------------\n\n');

const calculatePercentile = (studentPercentage, studentScores) => {
  if (!studentScores || studentScores.length === 0) return 'N/A';
  const below = studentScores.filter(s => s.percentage < parseFloat(studentPercentage)).length;
  return Math.round((below / studentScores.length) * 100) + 'th';
};
