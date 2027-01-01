import { describe, expect, it } from 'vitest';
import cases from '../../shared/question-cases.json';
import { parseQuestions } from '../../src/utils/questions';

describe('reading questions out of text', () => {
  it.each(cases.map(c => [c.name, c]))('%s', (_, { text, questions }) => {
    expect(parseQuestions(text)).toEqual(questions);
  });
});
