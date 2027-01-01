// Topic tagging and mastery tracking utilities
import { REVIEW_THRESHOLD, MAX_REVIEW_TOPICS_DISPLAY } from './constants';

// Predefined math topics with keywords for auto-detection
export const MATH_TOPICS = {
  'addition': {
    name: 'Addition',
    keywords: ['add', 'plus', 'sum', 'total', '+'],
    category: 'Arithmetic'
  },
  'subtraction': {
    name: 'Subtraction',
    keywords: ['subtract', 'minus', 'difference', 'take away', /\d\s*[-−]\s*\d/],
    category: 'Arithmetic'
  },
  'multiplication': {
    name: 'Multiplication',
    keywords: ['multiply', 'multiplied', 'times', 'product', '×', '*', /\d\s*x\s*\d/],
    category: 'Arithmetic'
  },
  'division': {
    name: 'Division',
    keywords: ['divide', 'divided', 'quotient', 'split', '÷'],
    category: 'Arithmetic'
  },
  'fractions': {
    name: 'Fractions',
    keywords: ['fraction', 'numerator', 'denominator', 'half', 'third', 'quarter', /\d\s*\/\s*\d/],
    category: 'Number Sense'
  },
  'decimals': {
    name: 'Decimals',
    keywords: ['decimal', 'decimals', /\d\.\d/],
    category: 'Number Sense'
  },
  'percentages': {
    name: 'Percentages',
    keywords: ['percent', '%', 'percentage'],
    category: 'Number Sense'
  },
  'algebra': {
    name: 'Algebra',
    keywords: ['solve', 'equation', 'variable', /\b\d*[xy]\b(?!\s*\d)/],
    category: 'Algebra'
  },
  'linear-equations': {
    name: 'Linear Equations',
    keywords: ['linear', 'slope', 'intercept', 'y = mx + b'],
    category: 'Algebra'
  },
  'quadratic': {
    name: 'Quadratic Equations',
    keywords: ['quadratic', 'x²', 'x^2', 'parabola', 'factor'],
    category: 'Algebra'
  },
  'geometry': {
    name: 'Geometry',
    keywords: ['area', 'perimeter', 'volume', 'angle', 'triangle', 'circle', 'square', 'rectangle'],
    category: 'Geometry'
  },
  'trigonometry': {
    name: 'Trigonometry',
    keywords: ['sin', 'cos', 'tan', 'sine', 'cosine', 'tangent', 'angle'],
    category: 'Trigonometry'
  },
  'statistics': {
    name: 'Statistics',
    keywords: ['mean', 'median', 'mode', 'average', 'probability', 'data'],
    category: 'Statistics'
  },
  'word-problems': {
    name: 'Word Problems',
    keywords: ['how many', 'how much', 'find', 'calculate', 'determine'],
    category: 'Problem Solving'
  },
  'order-of-operations': {
    name: 'Order of Operations',
    keywords: ['pemdas', 'bodmas', 'order', 'parentheses', 'brackets'],
    category: 'Arithmetic'
  },
  'exponents': {
    name: 'Exponents',
    keywords: ['exponent', 'power', 'squared', 'cubed', '^', '²', '³'],
    category: 'Algebra'
  },
  'roots': {
    name: 'Roots & Radicals',
    keywords: ['square root', 'cube root', 'radical', '√'],
    category: 'Algebra'
  }
};

// Words match as whole words, so "using" is not a sine and "many" is not a y.
const mentions = (text, keyword) => {
  if (keyword instanceof RegExp) return keyword.test(text);
  if (/^[a-z ]+$/.test(keyword)) return new RegExp(`\\b${keyword}s?\\b`).test(text);
  return text.includes(keyword);
};

/**
 * Auto-detect topic from question text
 */
export const detectTopic = (questionText) => {
  const text = questionText.toLowerCase();
  const detectedTopics = [];

  for (const [topicId, topic] of Object.entries(MATH_TOPICS)) {
    const matchCount = topic.keywords.filter(keyword => mentions(text, keyword)).length;

    if (matchCount > 0) {
      detectedTopics.push({ topicId, topic, matchCount });
    }
  }

  // Sort by match count and return most likely topic
  detectedTopics.sort((a, b) => b.matchCount - a.matchCount);
  return detectedTopics.length > 0 ? detectedTopics[0].topicId : 'general';
};

/**
 * Calculate topic mastery from results
 */
export const calculateTopicMastery = (results) => {
  const topicStats = {};

  results.forEach(result => {
    if (!Array.isArray(result.verificationResult)) return;

    result.verificationResult.forEach(question => {
      const topic = question.topic || detectTopic(question.text || '');

      if (!topicStats[topic]) {
        topicStats[topic] = {
          topicId: topic,
          topicName: MATH_TOPICS[topic]?.name || (topic === 'general' ? 'General' : topic),
          category: MATH_TOPICS[topic]?.category || 'Other',
          correct: 0,
          total: 0,
          questions: []
        };
      }

      topicStats[topic].total++;
      if (question.correct) {
        topicStats[topic].correct++;
      }
      topicStats[topic].questions.push(question);
    });
  });

  // Calculate mastery percentage for each topic
  return Object.values(topicStats).map(topic => ({
    ...topic,
    masteryPercentage: topic.total > 0 ? (topic.correct / topic.total) * 100 : 0,
    needsReview: topic.total > 0 && (topic.correct / topic.total) * 100 < REVIEW_THRESHOLD
  })).sort((a, b) => a.masteryPercentage - b.masteryPercentage);
};

/**
 * Get recommended topics for review based on class performance
 */
export const getRecommendedReviewTopics = (topicMastery, threshold = REVIEW_THRESHOLD) => {
  return topicMastery
    .filter(topic => topic.masteryPercentage < threshold)
    .sort((a, b) => a.masteryPercentage - b.masteryPercentage)
    .slice(0, MAX_REVIEW_TOPICS_DISPLAY);
};

/**
 * Group topics by category
 */
export const groupTopicsByCategory = (topicMastery) => {
  const grouped = {};

  topicMastery.forEach(topic => {
    const category = topic.category || 'Other';
    if (!grouped[category]) {
      grouped[category] = [];
    }
    grouped[category].push(topic);
  });

  return grouped;
};
