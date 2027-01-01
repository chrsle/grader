import { describe, expect, it } from 'vitest';
import cases from '../../shared/scoring-cases.json';
import { DEFAULT_RUBRIC } from '../../src/utils/constants';
import { gradeLabel, scoreResult } from '../../src/utils/scoring';
import { analyzeClass } from '../../src/utils/classAnalytics';
import { detailedCSV, generatePDFReport, parseCSVLine, resultsCSV, toCSV } from '../../src/utils/exportUtils';
import { bulkEmailText } from '../../src/utils/emailUtils';

const answer = ({ number, verdict, points }) => ({
  questionNumber: number, text: `Q${number}`, studentAnswer: '5', correctAnswer: '4',
  correct: verdict === 'correct', partial: verdict === 'partial', ...(points && { points }),
});
const paper = (name, ...verdicts) => {
  const r = { studentNumber: 1, studentName: name, testType: 'Quiz', verificationResult: verdicts.map((verdict, i) => answer({ number: String(i + 1), verdict })) };
  return { ...r, ...scoreResult(r) };
};
const failed = (() => {
  const r = { studentNumber: 9, studentName: 'Unread', testType: 'Quiz', verificationResult: [], error: 'This photo could not be read.' };
  return { ...r, ...scoreResult(r) };
})();

describe('scoring', () => {
  it.each(cases.map(c => [c.name, c]))('%s', (_, c) => {
    const rubric = { ...DEFAULT_RUBRIC, ...c.rubric };
    const score = scoreResult({ verificationResult: c.answers.map(answer) }, rubric);
    expect(score).toMatchObject({ graded: true, earned: c.earned, possible: c.possible, percentage: c.percentage });
    expect(gradeLabel(score.percentage, rubric)).toBe(c.grade);
  });

  it("lets the rubric override the answer key's points", () => {
    const result = { verificationResult: [answer({ number: '1', verdict: 'correct', points: 2 }), answer({ number: '2', verdict: 'incorrect' })] };
    expect(scoreResult(result, { ...DEFAULT_RUBRIC, questionWeights: { 1: 3 } }).percentage).toBe(75);
  });
});

describe('a class', () => {
  it('leaves out papers that could not be graded instead of counting them as zero', () => {
    const { overall, studentScores } = analyzeClass([paper('A', 'correct', 'correct'), failed, paper('B', 'correct', 'incorrect')]);
    expect(overall).toMatchObject({ average: 75, median: 75, totalStudents: 2, passRate: 50, perfectScores: 1 });
    expect(studentScores.map(s => s.studentName)).toEqual(['A', 'B']);
    expect(analyzeClass([failed])).toBeNull();
  });

  it("uses the teacher's passing score", () => {
    expect(analyzeClass([paper('B', 'correct', 'incorrect')], { ...DEFAULT_RUBRIC, passingScore: 50 }).overall.passRate).toBe(100);
  });
});

describe('exports', () => {
  it('says a paper was not graded, and never gives it 0%', () => {
    const csv = resultsCSV([paper('A', 'correct', 'partial'), failed], DEFAULT_RUBRIC);
    expect(csv).toContain('"A","Quiz","1.5","2","75.0%","C","1","2"');
    expect(csv).toContain('"Unread","Quiz","","","Not graded"');
    expect(detailedCSV([paper('A', 'partial')])).toContain('"Partly correct"');
  });

  it('survives commas, quotes and formulas in names, both ways', () => {
    expect(toCSV([['Lee, Chris', 'a "b"', '=1+1', '-3']])).toBe(`"Lee, Chris","a ""b""","'=1+1","-3"`);
    expect(parseCSVLine('"Lee, Chris","a ""b""",,42')).toEqual(['Lee, Chris', 'a "b"', '', '42']);
    expect(parseCSVLine('John Doe, john@email.com, 12345')).toEqual(['John Doe', 'john@email.com', '12345']);
  });

  it('escapes names in the printable report', () => {
    const html = generatePDFReport(analyzeClass([paper('<img src=x>', 'correct')]), 'Math', DEFAULT_RUBRIC);
    expect(html).toContain('&lt;img src=x&gt;');
    expect(html).not.toContain('<img src=x>');
  });

  it('writes an email per graded student', () => {
    const text = bulkEmailText([paper('Ana', 'correct'), failed], { Ana: 'ana@example.test' }, null, DEFAULT_RUBRIC);
    expect(text).toContain('To: ana@example.test');
    expect(text).toContain('Score: 1/1 (100.0%)\nGrade: A');
    expect(text).not.toContain('Unread');
  });
});
