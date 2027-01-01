// Export utilities for CSV, PDF, and other formats
import { GRADE_HEX_COLORS } from './constants';
import { gradeLabel } from './scoring';

/**
 * HTML-escape a string to prevent XSS in generated HTML reports.
 */
function escapeHtml(str) {
  if (typeof str !== 'string') return String(str ?? '');
  return str
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#039;');
}

/** One CSV cell. A leading apostrophe stops spreadsheets running "=..." as a formula. */
const csvCell = (value) => {
  const text = String(value ?? '');
  return `"${(/^[=@]/.test(text) ? `'${text}` : text).replace(/"/g, '""')}"`;
};
export const toCSV = (rows) => rows.map(row => row.map(csvCell).join(',')).join('\n');

/** Reads one CSV line, including quoted cells such as "Lee, Chris". */
export const parseCSVLine = (line) =>
  [...line.matchAll(/(?:^|,)\s*(?:"((?:[^"]|"")*)"\s*(?=,|$)|([^,]*))/g)]
    .map(([, quoted, plain]) => (quoted !== undefined ? quoted.replace(/""/g, '"') : plain).trim());

const questionNumbers = (result, wanted) =>
  result.verificationResult.filter(q => q.correct === wanted).map(q => q.questionNumber).join('; ');

/** Simple results. A paper that could not be checked says so instead of showing 0%. */
export const resultsCSV = (results, rubric) => toCSV([
  ['Student Number', 'Student Name', 'Test Type', 'Points', 'Points Possible', 'Percentage', 'Grade', 'Questions Correct', 'Questions Incorrect'],
  ...results.map(r => r.graded
    ? [r.studentNumber, r.studentName, r.testType, r.earned, r.possible, `${r.percentage.toFixed(1)}%`,
      gradeLabel(r.percentage, rubric), questionNumbers(r, true), questionNumbers(r, false)]
    : [r.studentNumber, r.studentName, r.testType, '', '', 'Not graded', '', '', '']),
]);

export const exportToCSV = (results, rubric, filename = 'grades.csv') =>
  downloadFile(resultsCSV(results, rubric), filename, 'text/csv');

/** Every answer of every student. */
export const detailedCSV = (results) => toCSV([
  ['Student Number', 'Student Name', 'Question Number', 'Question Text', 'Student Answer', 'Correct Answer', 'Result', 'Explanation'],
  ...results.filter(r => r.graded).flatMap(r => r.verificationResult.map(q => [
    r.studentNumber, r.studentName, q.questionNumber, q.text, q.studentAnswer, q.correctAnswer,
    q.correct ? 'Correct' : q.partial ? 'Partly correct' : 'Incorrect', q.explanation,
  ])),
]);

export const exportDetailedCSV = (results, filename = 'detailed_grades.csv') =>
  downloadFile(detailedCSV(results), filename, 'text/csv');

/**
 * Export class analytics summary
 */
export const exportAnalyticsSummary = (analytics, filename = 'class_analytics.csv') => {
  const lines = [
    'Class Analytics Summary',
    '',
    'Overall Statistics',
    `Class Average,${analytics.overall.average.toFixed(1)}%`,
    `Median Score,${analytics.overall.median.toFixed(1)}%`,
    `Pass Rate,${analytics.overall.passRate.toFixed(1)}%`,
    `Highest Score,${analytics.overall.highest.toFixed(0)}%`,
    `Lowest Score,${analytics.overall.lowest.toFixed(0)}%`,
    `Standard Deviation,${analytics.overall.stdDev.toFixed(2)}`,
    `Total Students,${analytics.overall.totalStudents}`,
    `Perfect Scores,${analytics.overall.perfectScores}`,
    '',
    'Grade Distribution',
    ...Object.entries(analytics.distribution).map(([grade, count]) =>
      `${grade},${count},${((count / analytics.overall.totalStudents) * 100).toFixed(1)}%`
    ),
    '',
    'Question Analysis',
    'Question Number,Success Rate,Correct,Total',
    ...analytics.questionAnalysis.map(q =>
      `${q.questionNumber},${q.successRate.toFixed(1)}%,${q.correctCount},${q.totalCount}`
    )
  ];

  downloadFile(lines.join('\n'), filename, 'text/csv');
};

/**
 * Generate PDF report (returns HTML for printing).
 * All user-supplied data is HTML-escaped to prevent XSS.
 */
export const generatePDFReport = (analytics, className = 'Math Class', rubric) => {
  const date = new Date().toLocaleDateString();
  const safeClassName = escapeHtml(className);

  const html = `
    <!DOCTYPE html>
    <html>
    <head>
      <title>Grade Report - ${safeClassName}</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 40px; }
        h1 { color: #333; border-bottom: 2px solid #333; padding-bottom: 10px; }
        h2 { color: #555; margin-top: 30px; }
        table { width: 100%; border-collapse: collapse; margin: 20px 0; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f4f4f4; }
        .stat-box { display: inline-block; margin: 10px; padding: 15px; background: #f9f9f9; border-radius: 8px; }
        .stat-value { font-size: 24px; font-weight: bold; }
        .stat-label { font-size: 12px; color: #666; }
        ${Object.entries(GRADE_HEX_COLORS).map(([grade, color]) => `.grade-${grade} { color: ${color}; }`).join('\n        ')}
        .page-break { page-break-before: always; }
        @media print {
          body { margin: 20px; }
          .no-print { display: none; }
        }
      </style>
    </head>
    <body>
      <h1>Grade Report: ${safeClassName}</h1>
      <p>Generated on ${escapeHtml(date)}</p>

      <h2>Class Summary</h2>
      <div class="stat-box">
        <div class="stat-value">${analytics.overall.average.toFixed(1)}%</div>
        <div class="stat-label">Class Average</div>
      </div>
      <div class="stat-box">
        <div class="stat-value">${analytics.overall.passRate.toFixed(0)}%</div>
        <div class="stat-label">Pass Rate</div>
      </div>
      <div class="stat-box">
        <div class="stat-value">${analytics.overall.totalStudents}</div>
        <div class="stat-label">Total Students</div>
      </div>
      <div class="stat-box">
        <div class="stat-value">${analytics.overall.perfectScores}</div>
        <div class="stat-label">Perfect Scores</div>
      </div>

      <h2>Grade Distribution</h2>
      <table>
        <tr><th>Grade</th><th>Count</th><th>Percentage</th></tr>
        ${Object.entries(analytics.distribution).map(([grade, count]) => `
          <tr>
            <td>${escapeHtml(grade)}</td>
            <td>${count}</td>
            <td>${((count / analytics.overall.totalStudents) * 100).toFixed(1)}%</td>
          </tr>
        `).join('')}
      </table>

      <h2>Student Results</h2>
      <table>
        <tr><th>Rank</th><th>Student</th><th>Score</th><th>Percentage</th><th>Grade</th></tr>
        ${[...analytics.studentScores]
          .sort((a, b) => b.percentage - a.percentage)
          .map((student, idx) => {
            const grade = gradeLabel(student.percentage, rubric);
            return `
              <tr>
                <td>${idx + 1}</td>
                <td>${escapeHtml(student.studentName)}</td>
                <td>${student.earned}/${student.possible}</td>
                <td>${student.percentage.toFixed(0)}%</td>
                <td class="grade-${grade.charAt(0)}">${grade}</td>
              </tr>
            `;
          }).join('')}
      </table>

      <div class="page-break"></div>

      <h2>Question Analysis</h2>
      <table>
        <tr><th>Question</th><th>Success Rate</th><th>Correct</th><th>Total</th></tr>
        ${analytics.questionAnalysis.map(q => `
          <tr>
            <td>Q${escapeHtml(String(q.questionNumber))}: ${escapeHtml(q.text || '')}</td>
            <td>${q.successRate.toFixed(0)}%</td>
            <td>${q.correctCount}</td>
            <td>${q.totalCount}</td>
          </tr>
        `).join('')}
      </table>

      <h2>Areas Needing Review</h2>
      ${analytics.commonMistakes.map(q => `
        <div style="margin: 10px 0; padding: 10px; background: #fef2f2; border-left: 4px solid #ef4444;">
          <strong>Question ${escapeHtml(String(q.questionNumber))}</strong> (${q.missedCount} ${q.missedCount === 1 ? 'student' : 'students'} missed)<br>
          ${escapeHtml(q.text)}<br>
          <span style="color: green;">Correct: ${escapeHtml(String(q.correctAnswer))}</span>
        </div>
      `).join('')}

      <div class="no-print" style="margin-top: 40px;">
        <button onclick="window.print()" style="padding: 10px 20px; cursor: pointer;">Print Report</button>
      </div>
    </body>
    </html>
  `;

  return html;
};

/**
 * Open PDF report in new window for printing
 */
export const openPDFReport = (analytics, className, rubric) => {
  const html = generatePDFReport(analytics, className, rubric);
  const printWindow = window.open('', '_blank');
  if (printWindow) {
    printWindow.document.write(html);
    printWindow.document.close();
  }
};

/**
 * Export for Google Sheets (tab-separated values)
 */
export const exportForGoogleSheets = (results, rubric, filename = 'grades_for_sheets.tsv') => {
  const rows = [
    ['Student Name', 'Score', 'Percentage', 'Grade'],
    ...results.map(r => r.graded
      ? [r.studentName, `${r.earned}/${r.possible}`, `${r.percentage.toFixed(1)}%`, gradeLabel(r.percentage, rubric)]
      : [r.studentName, '', 'Not graded', '']),
  ];
  downloadFile(rows.map(row => row.join('\t')).join('\n'), filename, 'text/tab-separated-values');
};

export const downloadFile = (content, filename, mimeType) => {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);
};
