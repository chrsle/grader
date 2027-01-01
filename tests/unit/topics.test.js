import { expect, it } from 'vitest';
import { calculateTopicMastery, detectTopic } from '../../src/utils/topicUtils';

it.each([
  ['What is 7 + 5?', 'addition'],
  ['What is 20 - 5?', 'subtraction'],
  ['3 x 5', 'multiplication'],
  ['Simplify 6/8', 'fractions'],
  ['Solve 2x = 12', 'algebra'],
  ['What is 20% of 50?', 'percentages'],
  ['Find the area of a rectangle', 'geometry'],
  // Words inside other words used to count: "using" as sin, "standing" as tan, "." as a decimal.
  ['Standing in line costs Maya time. Explain.', 'general'],
])('%s is %s', (text, topic) => expect(detectTopic(text)).toBe(topic));

it('adds up mastery by topic, weakest first', () => {
  const mastery = calculateTopicMastery([{ verificationResult: [
    { text: '1 + 1', correct: true }, { text: '2 + 2', correct: true }, { text: '3 x 5', correct: false },
  ] }]);
  expect(mastery.map(t => [t.topicId, t.masteryPercentage])).toEqual([['multiplication', 0], ['addition', 100]]);
});
