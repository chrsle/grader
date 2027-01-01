'use client';

import React from 'react';
import { Card, CardHeader, CardTitle, CardDescription, CardContent } from "@/components/ui/card";
import { DEFAULT_PASSING_THRESHOLD, AT_RISK_HIGH_SEVERITY_MARGIN } from '../utils/constants';

const AtRiskAlerts = ({ results, threshold = DEFAULT_PASSING_THRESHOLD }) => {
  const atRisk = results
    .filter(r => r.graded && r.percentage < threshold)
    .map(r => ({ ...r, severity: r.percentage < threshold - AT_RISK_HIGH_SEVERITY_MARGIN ? 'high' : 'medium' }))
    .sort((a, b) => a.percentage - b.percentage);

  if (atRisk.length === 0) return null;

  return (
    <div className="space-y-4">
      {/* Critical Alerts */}
      <Card className="border-red-200 bg-red-50 dark:bg-red-900/20">
          <CardHeader>
            <div className="flex items-center gap-2">
              <AlertIcon className="h-5 w-5 text-red-600" />
              <CardTitle className="text-red-800 dark:text-red-200">At-Risk Students</CardTitle>
            </div>
            <CardDescription className="text-red-600 dark:text-red-300">
              Students scoring below {threshold}% who may need additional support
            </CardDescription>
          </CardHeader>
          <CardContent>
            <div className="space-y-3">
              {atRisk.map((student, idx) => (
                <div
                  key={idx}
                  className={`flex items-center justify-between p-3 rounded-lg ${
                    student.severity === 'high'
                      ? 'bg-red-100 dark:bg-red-900/40 border border-red-300'
                      : 'bg-red-50 dark:bg-red-900/20'
                  }`}
                >
                  <div>
                    <span className="font-medium">{student.studentName}</span>
                    {student.severity === 'high' && (
                      <span className="ml-2 text-xs bg-red-500 text-white px-2 py-0.5 rounded">
                        Critical
                      </span>
                    )}
                  </div>
                  <div className="text-right">
                    <span className="font-bold text-red-700 dark:text-red-300">
                      {student.percentage.toFixed(0)}%
                    </span>
                    <p className="text-xs text-red-600 dark:text-red-400">
                      {(threshold - student.percentage).toFixed(0)}% below passing
                    </p>
                  </div>
                </div>
              ))}
            </div>

            {/* Recommendations */}
            <div className="mt-4 p-3 bg-white dark:bg-gray-800 rounded-lg border border-red-200">
              <h4 className="font-medium text-sm mb-2">Recommended Actions:</h4>
              <ul className="text-sm text-gray-600 dark:text-gray-300 space-y-1">
                <li>• Schedule one-on-one meetings with at-risk students</li>
                <li>• Provide additional practice materials for weak topics</li>
                <li>• Consider peer tutoring or study groups</li>
                <li>• Contact parents/guardians for support at home</li>
              </ul>
            </div>
          </CardContent>
        </Card>
    </div>
  );
};

// Icon components
function AlertIcon(props) {
  return (
    <svg {...props} xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" />
    </svg>
  );
}

export default AtRiskAlerts;
