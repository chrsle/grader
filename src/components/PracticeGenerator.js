'use client';

import React, { useState } from 'react';
import { Card, CardHeader, CardTitle, CardDescription, CardContent } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { MAX_MISSED_QUESTIONS_FOR_AI } from '../utils/constants';
import { downloadFile } from '../utils/exportUtils';
import { generatePractice } from '../utils/api';
import { MATH_TOPICS } from '../utils/topicUtils';

const PracticeGenerator = ({ weakTopics = [], results = [] }) => {
  const suggestedTopics = weakTopics.filter(t => MATH_TOPICS[t.topicId]);
  const [generatedProblems, setGeneratedProblems] = useState([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [selectedTopic, setSelectedTopic] = useState('');
  const [difficulty, setDifficulty] = useState('medium');
  const [count, setCount] = useState(5);

  const generateProblems = async () => {
    setLoading(true);
    setError('');
    try {
      const missedQuestions = results.filter(r => r.graded)
        .flatMap(r => r.verificationResult.filter(q => !q.correct))
        .slice(0, MAX_MISSED_QUESTIONS_FOR_AI)
        .map(({ text, correctAnswer }) => ({ text, correctAnswer }));
      setGeneratedProblems(await generatePractice({ topic: selectedTopic, difficulty, count, missedQuestions }));
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  };

  const toggleAnswer = (index) => {
    setGeneratedProblems(problems =>
      problems.map((p, i) => i === index ? { ...p, showAnswer: !p.showAnswer } : p)
    );
  };

  const exportProblems = (includeAnswers = false) => {
    let content = `Practice Problems - ${MATH_TOPICS[selectedTopic]?.name}\n`;
    content += `Difficulty: ${difficulty}\n\n`;

    generatedProblems.forEach((p, i) => {
      content += `${i + 1}. ${p.question}\n`;
      if (includeAnswers) {
        content += `   Answer: ${p.answer}\n`;
      }
      content += '\n';
    });

    downloadFile(content, `practice_problems_${includeAnswers ? 'with_answers' : 'worksheet'}.txt`, 'text/plain');
  };

  return (
    <Card>
      <CardHeader>
        <CardTitle>Practice Problem Generator</CardTitle>
        <CardDescription>
          Generate practice problems based on topics students struggle with
        </CardDescription>
      </CardHeader>
      <CardContent>
        <div className="space-y-4">
          {/* Topic Selection */}
          <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-4">
            <div>
              <label className="text-sm font-medium block mb-1">Topic</label>
              <select
                className="w-full h-12 md:h-10 px-3 border rounded-md text-base bg-background"
                value={selectedTopic}
                onChange={(e) => setSelectedTopic(e.target.value)}
              >
                <option value="">Select topic...</option>
                {Object.entries(MATH_TOPICS).map(([id, topic]) => (
                  <option key={id} value={id}>{topic.name}</option>
                ))}
              </select>
            </div>
            <div>
              <label className="text-sm font-medium block mb-1">Difficulty</label>
              <select
                className="w-full h-12 md:h-10 px-3 border rounded-md text-base bg-background"
                value={difficulty}
                onChange={(e) => setDifficulty(e.target.value)}
              >
                <option value="easy">Easy</option>
                <option value="medium">Medium</option>
                <option value="hard">Hard</option>
              </select>
            </div>
            <div>
              <label className="text-sm font-medium block mb-1">Number of Problems</label>
              <select
                className="w-full h-12 md:h-10 px-3 border rounded-md text-base bg-background"
                value={count}
                onChange={(e) => setCount(parseInt(e.target.value))}
              >
                <option value="5">5 problems</option>
                <option value="10">10 problems</option>
                <option value="15">15 problems</option>
                <option value="20">20 problems</option>
              </select>
            </div>
          </div>

          {/* Suggested Topics (from weak areas) */}
          {suggestedTopics.length > 0 && (
            <div className="p-3 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
              <p className="text-sm font-medium text-yellow-800 dark:text-yellow-200 mb-2">
                Suggested topics (based on class performance):
              </p>
              <div className="flex flex-wrap gap-2">
                {suggestedTopics.map((topic, idx) => (
                  <button
                    key={idx}
                    onClick={() => setSelectedTopic(topic.topicId)}
                    className={`px-3 py-1 rounded-full text-sm ${
                      selectedTopic === topic.topicId
                        ? 'bg-yellow-500 text-white'
                        : 'bg-yellow-100 text-yellow-800 hover:bg-yellow-200'
                    }`}
                  >
                    {topic.topicName} ({topic.masteryPercentage.toFixed(0)}%)
                  </button>
                ))}
              </div>
            </div>
          )}

          <Button
            onClick={generateProblems}
            disabled={loading || !selectedTopic}
            className="w-full"
          >
            {loading ? 'Generating...' : 'Generate Practice Problems'}
          </Button>

          {error && <p role="alert" className="text-sm text-red-600 dark:text-red-400">{error}</p>}

          {/* Generated Problems */}
          {generatedProblems.length > 0 && (
            <div className="space-y-4">
              <div className="flex justify-between items-center">
                <div>
                  <h4 className="font-medium">Generated Problems</h4>
                  <p className="text-xs text-gray-500">Written by AI. Check the answers before you hand these out.</p>
                </div>
                <div className="flex gap-2">
                  <Button size="sm" variant="outline" onClick={() => exportProblems(false)}>
                    Export Worksheet
                  </Button>
                  <Button size="sm" variant="outline" onClick={() => exportProblems(true)}>
                    Export with Answers
                  </Button>
                </div>
              </div>

              <div className="space-y-3">
                {generatedProblems.map((problem, idx) => (
                  <div key={idx} className="p-3 border rounded-lg">
                    <div className="flex items-start justify-between">
                      <div>
                        <span className="font-medium">{problem.number}.</span>{' '}
                        <span>{problem.question}</span>
                      </div>
                      <Button
                        size="sm"
                        variant="ghost"
                        onClick={() => toggleAnswer(idx)}
                      >
                        {problem.showAnswer ? 'Hide' : 'Show'} Answer
                      </Button>
                    </div>
                    {problem.showAnswer && (
                      <div className="mt-2 p-2 bg-green-50 dark:bg-green-900/20 rounded">
                        <span className="text-green-700 dark:text-green-300 font-medium">
                          Answer: {problem.answer}
                        </span>
                      </div>
                    )}
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      </CardContent>
    </Card>
  );
};

export default PracticeGenerator;
