'use client';

import React, { useState } from 'react';
import { Card, CardHeader, CardTitle, CardDescription, CardContent } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { DEFAULT_RUBRIC, MAX_QUESTION_WEIGHT_COUNT } from '../utils/constants';

const CustomRubric = ({ rubric, onSave }) => {
  const [localRubric, setLocalRubric] = useState({ ...DEFAULT_RUBRIC, ...rubric });

  const handleChange = (field, value) => {
    setLocalRubric({ ...localRubric, [field]: value });
  };

  // An empty box means "use the answer key's points", which are 1 unless a template says more.
  const setQuestionWeight = (questionNumber, value) => {
    const { [questionNumber]: _, ...questionWeights } = localRubric.questionWeights;
    const points = parseInt(value, 10);
    handleChange('questionWeights', points > 0 ? { ...questionWeights, [questionNumber]: points } : questionWeights);
  };

  return (
    <Card>
      <CardHeader>
        <CardTitle>Custom Grading Rubric</CardTitle>
        <CardDescription>
          Points, partial credit and grade scale. Saving updates the results you already have on screen.
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-6">
        {/* Basic Settings */}
        <div className="grid gap-4">
          <div>
            <label className="text-sm font-medium">Assignment Name</label>
            <Input
              value={localRubric.name}
              onChange={(e) => handleChange('name', e.target.value)}
              placeholder="e.g., Chapter 5 Test"
            />
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm font-medium">Passing Score (%)</label>
              <Input
                type="number"
                min="0"
                max="100"
                value={localRubric.passingScore}
                onChange={(e) => handleChange('passingScore', parseInt(e.target.value) || 0)}
              />
            </div>
            <div>
              <label className="text-sm font-medium">Grade Scale</label>
              <select
                className="w-full h-10 px-3 border rounded-md bg-background"
                value={localRubric.gradeScale || 'standard'}
                onChange={(e) => handleChange('gradeScale', e.target.value)}
              >
                <option value="standard">Standard (A-F)</option>
                <option value="plusminus">Plus/Minus (A+, A, A-...)</option>
                <option value="passfail">Pass/Fail</option>
                <option value="percentage">Percentage Only</option>
              </select>
            </div>
          </div>
        </div>

        {/* Partial Credit */}
        <div className="p-4 bg-gray-50 dark:bg-gray-800 rounded-lg">
          <div className="flex items-center justify-between mb-3">
            <div>
              <h4 className="font-medium">Partial Credit</h4>
              <p className="text-sm text-gray-500">Award points for partially correct answers</p>
            </div>
            <label className="relative inline-flex items-center cursor-pointer">
              <input
                type="checkbox"
                checked={localRubric.allowPartialCredit}
                onChange={(e) => handleChange('allowPartialCredit', e.target.checked)}
                className="sr-only peer"
              />
              <div className="w-11 h-6 bg-gray-200 peer-focus:ring-4 peer-focus:ring-blue-300 rounded-full peer peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all peer-checked:bg-blue-600"></div>
            </label>
          </div>

          {localRubric.allowPartialCredit && (
            <div>
              <label className="text-sm font-medium">Partial Credit Percentage</label>
              <div className="flex items-center gap-2">
                <Input
                  type="number"
                  min="0"
                  max="100"
                  value={localRubric.partialCreditPercentage}
                  onChange={(e) => handleChange('partialCreditPercentage', parseInt(e.target.value) || 0)}
                  className="w-24"
                />
                <span className="text-sm text-gray-500">% of full credit for partially correct answers</span>
              </div>
            </div>
          )}
        </div>

        {/* Question Weights */}
        <div>
          <h4 className="font-medium mb-3">Question Weights</h4>
          <p className="text-sm text-gray-500 mb-3">
            Points for each question. Leave a box empty to use the answer key&apos;s points (1 unless a template says otherwise).
          </p>

          <div className="grid grid-cols-5 gap-2">
            {Array.from({ length: MAX_QUESTION_WEIGHT_COUNT }, (_, i) => i + 1).map((qNum) => (
              <div key={qNum} className="flex flex-col">
                <label className="text-xs text-gray-500 text-center">Q{qNum}</label>
                <Input
                  type="number"
                  min="1"
                  placeholder="–"
                  aria-label={`Points for question ${qNum}`}
                  value={localRubric.questionWeights[qNum] ?? ''}
                  onChange={(e) => setQuestionWeight(qNum, e.target.value)}
                  className="text-center"
                />
              </div>
            ))}
          </div>
        </div>

        {/* Save Button */}
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={() => setLocalRubric({ ...DEFAULT_RUBRIC })}>
            Reset
          </Button>
          <Button onClick={() => onSave?.(localRubric)}>
            Save Rubric
          </Button>
        </div>
      </CardContent>
    </Card>
  );
};

export default CustomRubric;
