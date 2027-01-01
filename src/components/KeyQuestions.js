import React from 'react';
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";

// Photo reading makes mistakes, so every part of the key can be corrected here.
const KeyQuestions = ({ questions, onChange }) => {
  const update = (index, changes) => onChange(questions.map((q, i) => (i === index ? { ...q, ...changes } : q)));
  const nextNumber = Math.max(0, ...questions.map(q => parseInt(q.number, 10) || 0)) + 1;

  return (
    <div className="space-y-3">
      {questions.map((question, index) => (
        <div key={index} className="grid grid-cols-[3.5rem_1fr] sm:grid-cols-[3.5rem_1fr_10rem_auto] gap-2 items-center">
          <Input aria-label="Question number" value={question.number} className="text-center"
            onChange={(e) => update(index, { number: e.target.value })} />
          <Input aria-label={`Question ${question.number}`} placeholder="Question (optional)" value={question.text}
            onChange={(e) => update(index, { text: e.target.value })} />
          <Input aria-label={`Answer to question ${question.number}`} placeholder="Answer" value={question.answer}
            className={`col-start-2 sm:col-start-auto ${question.answer.trim() ? '' : 'border-red-500'}`}
            onChange={(e) => update(index, { answer: e.target.value })} />
          <Button size="sm" variant="ghost" className="col-start-2 sm:col-start-auto justify-self-start text-red-500"
            onClick={() => onChange(questions.filter((_, i) => i !== index))}>
            Remove
          </Button>
        </div>
      ))}
      <Button size="sm" variant="outline"
        onClick={() => onChange([...questions, { number: String(nextNumber), text: '', answer: '' }])}>
        Add question
      </Button>
    </div>
  );
};

export default KeyQuestions;
