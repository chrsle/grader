'use client';

import React from 'react';
import { Card, CardHeader, CardTitle, CardDescription, CardContent } from "@/components/ui/card";
import { GRADE_BOUNDARIES, GRADE_COLORS, DISTRIBUTION_BAR_COLORS } from '../utils/constants';
import { gradeLabel } from '../utils/scoring';

const ClassAnalytics = ({ analytics, rubric }) => {
  if (!analytics) return null;

  const { overall, distribution, questionAnalysis, commonMistakes, studentScores } = analytics;

  return (
    <div className="space-y-6">
      {/* Overall Class Statistics */}
      <Card>
        <CardHeader>
          <CardTitle>Class Performance Summary</CardTitle>
          <CardDescription>Overview of class performance on this assignment</CardDescription>
        </CardHeader>
        <CardContent>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <StatBox
              label="Class Average"
              value={`${overall.average.toFixed(1)}%`}
              color={overall.average >= GRADE_BOUNDARIES.C ? 'green' : overall.average >= GRADE_BOUNDARIES.D ? 'yellow' : 'red'}
            />
            <StatBox
              label="Median Score"
              value={`${overall.median.toFixed(1)}%`}
            />
            <StatBox
              label="Pass Rate"
              value={`${overall.passRate.toFixed(0)}%`}
              subtitle={`${Math.round(overall.passRate * overall.totalStudents / 100)}/${overall.totalStudents} students`}
              color={overall.passRate >= GRADE_BOUNDARIES.C ? 'green' : overall.passRate >= 50 ? 'yellow' : 'red'}
            />
            <StatBox
              label="Perfect Scores"
              value={overall.perfectScores}
              subtitle={`of ${overall.totalStudents} students`}
              color="blue"
            />
          </div>
          <div className="grid grid-cols-2 md:grid-cols-3 gap-4 mt-4">
            <StatBox label="Highest Score" value={`${overall.highest.toFixed(0)}%`} color="green" />
            <StatBox label="Lowest Score" value={`${overall.lowest.toFixed(0)}%`} color="red" />
            <StatBox label="Std. Deviation" value={overall.stdDev.toFixed(1)} subtitle="score spread" />
          </div>
        </CardContent>
      </Card>

      {/* Score Distribution */}
      <Card>
        <CardHeader>
          <CardTitle>Score Distribution</CardTitle>
          <CardDescription>Breakdown of grades across the class</CardDescription>
        </CardHeader>
        <CardContent>
          <div className="space-y-3">
            {Object.entries(distribution).map(([grade, count]) => {
              const percentage = (count / overall.totalStudents) * 100;
              // Extract the letter from the grade label (first character)
              const letter = grade.charAt(0);
              return (
                <div key={grade} className="flex items-center gap-3">
                  <span className="w-24 text-sm font-medium">{grade}</span>
                  <div className="flex-1 bg-gray-200 rounded-full h-6 overflow-hidden">
                    <div
                      className={`h-full ${DISTRIBUTION_BAR_COLORS[letter] || 'bg-gray-500'} transition-all duration-500`}
                      style={{ width: `${percentage}%` }}
                    />
                  </div>
                  <span className="w-20 text-sm text-right">
                    {count} ({percentage.toFixed(0)}%)
                  </span>
                </div>
              );
            })}
          </div>
        </CardContent>
      </Card>

      {/* Question Analysis */}
      <Card>
        <CardHeader>
          <CardTitle>Question-by-Question Analysis</CardTitle>
          <CardDescription>Success rate for each question (sorted by difficulty)</CardDescription>
        </CardHeader>
        <CardContent>
          <div className="space-y-3">
            {questionAnalysis.map((q) => (
              <div key={q.questionNumber} className="border rounded-lg p-3">
                <div className="flex items-center justify-between mb-2">
                  <span className="font-medium">Question {q.questionNumber}</span>
                  <span className={`px-2 py-1 rounded text-sm ${
                    q.successRate >= GRADE_BOUNDARIES.B ? 'bg-green-100 text-green-800' :
                    q.successRate >= GRADE_BOUNDARIES.D ? 'bg-yellow-100 text-yellow-800' :
                    'bg-red-100 text-red-800'
                  }`}>
                    {q.successRate.toFixed(0)}% correct
                  </span>
                </div>
                <p className="text-sm text-gray-600 mb-2">{q.text}</p>
                <div className="flex items-center gap-2">
                  <div className="flex-1 bg-gray-200 rounded-full h-2">
                    <div
                      className={`h-full rounded-full ${
                        q.successRate >= GRADE_BOUNDARIES.B ? 'bg-green-500' :
                        q.successRate >= GRADE_BOUNDARIES.D ? 'bg-yellow-500' :
                        'bg-red-500'
                      }`}
                      style={{ width: `${q.successRate}%` }}
                    />
                  </div>
                  <span className="text-xs text-gray-500">
                    {q.correctCount}/{q.totalCount}
                  </span>
                </div>
              </div>
            ))}
          </div>
        </CardContent>
      </Card>

      {/* Common Mistakes */}
      {commonMistakes.length > 0 && (
        <Card>
          <CardHeader>
            <CardTitle>Areas Needing Review</CardTitle>
            <CardDescription>Most commonly missed questions and frequent wrong answers</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="space-y-4">
              {commonMistakes.map((q) => (
                <div key={q.questionNumber} className="border-l-4 border-red-400 pl-4 py-2">
                  <div className="flex items-center gap-2 mb-1">
                    <span className="font-semibold">Question {q.questionNumber}</span>
                    <span className="text-sm text-red-600">
                      ({q.missedCount} {q.missedCount === 1 ? "student" : "students"} missed)
                    </span>
                  </div>
                  <p className="text-sm text-gray-700 mb-2">{q.text}</p>
                  <p className="text-sm">
                    <span className="font-medium text-green-700">Correct answer:</span> {q.correctAnswer}
                  </p>
                  {q.commonWrongAnswers.length > 0 && (
                    <div className="mt-2">
                      <span className="text-sm font-medium text-gray-600">Common wrong answers:</span>
                      <ul className="text-sm text-gray-600 mt-1">
                        {q.commonWrongAnswers.map(([answer, count], idx) => (
                          <li key={idx} className="ml-4">
                            &quot;{answer}&quot; - {count} student{count > 1 ? 's' : ''}
                          </li>
                        ))}
                      </ul>
                    </div>
                  )}
                </div>
              ))}
            </div>
          </CardContent>
        </Card>
      )}

      {/* Student Leaderboard */}
      <Card>
        <CardHeader>
          <CardTitle>Student Results</CardTitle>
          <CardDescription>Individual student scores ranked by performance</CardDescription>
        </CardHeader>
        <CardContent>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b">
                  <th className="text-left py-2 px-2">Rank</th>
                  <th className="text-left py-2 px-2">Student</th>
                  <th className="text-center py-2 px-2">Score</th>
                  <th className="text-center py-2 px-2">Percentage</th>
                  <th className="text-center py-2 px-2">Grade</th>
                </tr>
              </thead>
              <tbody>
                {[...studentScores]
                  .sort((a, b) => b.percentage - a.percentage)
                  .map((student, idx) => {
                    const grade = gradeLabel(student.percentage, rubric);
                    return (
                      <tr key={student.studentNumber} className="border-b hover:bg-gray-50 dark:hover:bg-gray-800">
                        <td className="py-2 px-2">{idx + 1}</td>
                        <td className="py-2 px-2">{student.studentName}</td>
                        <td className="py-2 px-2 text-center">{student.earned}/{student.possible}</td>
                        <td className="py-2 px-2 text-center">{student.percentage.toFixed(0)}%</td>
                        <td className="py-2 px-2 text-center">
                          <span className={`px-2 py-1 rounded ${GRADE_COLORS[grade === 'Pass' ? 'A' : grade.charAt(0)] || ''}`}>
                            {grade}
                          </span>
                        </td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>
    </div>
  );
};

// Helper component for stat boxes
const StatBox = ({ label, value, subtitle, color }) => {
  const colorClasses = {
    green: 'bg-green-50 border-green-200 dark:bg-green-900/20 dark:border-green-800',
    yellow: 'bg-yellow-50 border-yellow-200 dark:bg-yellow-900/20 dark:border-yellow-800',
    red: 'bg-red-50 border-red-200 dark:bg-red-900/20 dark:border-red-800',
    blue: 'bg-blue-50 border-blue-200 dark:bg-blue-900/20 dark:border-blue-800',
    default: 'bg-gray-50 border-gray-200 dark:bg-gray-800 dark:border-gray-700'
  };

  return (
    <div className={`rounded-lg border p-3 md:p-4 ${colorClasses[color] || colorClasses.default}`}>
      <p className="text-xs md:text-sm text-gray-600 dark:text-gray-400">{label}</p>
      <p className="text-xl md:text-2xl font-bold dark:text-white">{value}</p>
      {subtitle && <p className="text-xs text-gray-500 dark:text-gray-500">{subtitle}</p>}
    </div>
  );
};

export default ClassAnalytics;
