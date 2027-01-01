'use client';

import React, { useState, useEffect, useMemo, useRef } from 'react';
import { Card, CardHeader, CardTitle, CardDescription, CardContent } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { parseQuestions } from '../utils/questions';
import { readImages } from '../utils/ocr';
import { deleteKey, getKeys, getSession, saveKeyText, saveResult, signOut, verifyWork, SIGNED_OUT_EVENT } from '../utils/api';
import { validateImages } from '../utils/inputValidation';
import { calculateTopicMastery, getRecommendedReviewTopics } from '../utils/topicUtils';
import { analyzeClass } from '../utils/classAnalytics';
import { gradeLabel, scoreResult } from '../utils/scoring';
import { DEFAULT_RUBRIC, GRADE_BOUNDARIES, MOBILE_BREAKPOINT_PX, DEFAULT_TEST_TYPE, STORAGE_KEYS, VALID_IMAGE_TYPES } from '../utils/constants';

// Components
import KeyQuestions from '../components/KeyQuestions';
import ClassAnalytics from '../components/ClassAnalytics';
import TopicMastery from '../components/TopicMastery';
import StudentRoster from '../components/StudentRoster';
import DragDropUpload from '../components/DragDropUpload';
import AtRiskAlerts from '../components/AtRiskAlerts';
import ExportPanel from '../components/ExportPanel';
import AnswerKeyTemplates from '../components/AnswerKeyTemplates';
import CustomRubric from '../components/CustomRubric';
import PracticeGenerator from '../components/PracticeGenerator';
import ComparativeAnalysis from '../components/ComparativeAnalysis';
import SignIn from '../components/SignIn';
import { ThemeProvider, ThemeToggle } from '../components/ThemeProvider';

// Mobile detection hook
const useIsMobile = () => {
  const [isMobile, setIsMobile] = useState(false);
  useEffect(() => {
    const check = () => setIsMobile(window.innerWidth < MOBILE_BREAKPOINT_PX);
    check();
    window.addEventListener('resize', check);
    return () => window.removeEventListener('resize', check);
  }, []);
  return isMobile;
};

const IMAGE_ACCEPT = VALID_IMAGE_TYPES.join(',');
const MARKS = [
  { id: 'correct', label: 'Correct', symbol: '✓' },
  { id: 'partial', label: 'Partly', symbol: '◐' },
  { id: 'incorrect', label: 'Incorrect', symbol: '✗' },
];
const markOf = (q) => (q.correct ? 'correct' : q.partial ? 'partial' : 'incorrect');

export default function Home() {
  const [session, setSession] = useState(null);

  useEffect(() => {
    const signedOut = () => setSession({ signedIn: false, required: true });
    window.addEventListener(SIGNED_OUT_EVENT, signedOut);
    getSession().then(setSession, signedOut);
    return () => window.removeEventListener(SIGNED_OUT_EVENT, signedOut);
  }, []);

  if (!session) return null;
  return (
    <ThemeProvider>
      {session.signedIn
        ? <Grader onSignOut={session.required ? () => signOut().then(() => setSession({ signedIn: false, required: true })) : null} />
        : <SignIn onSignedIn={() => setSession({ signedIn: true, required: true })} />}
    </ThemeProvider>
  );
}

function Grader({ onSignOut }) {
  const isMobile = useIsMobile();
  const cameraInputRef = useRef(null);
  const studentCameraRef = useRef(null);

  // Core state
  const [keyImages, setKeyImages] = useState([]);
  const [studentImages, setStudentImages] = useState([]);
  const [studentNames, setStudentNames] = useState([]);
  const [parsedKeyQuestions, setParsedKeyQuestions] = useState([]);
  const [savedKeys, setSavedKeys] = useState([]);
  const [selectedKeyId, setSelectedKeyId] = useState(null);
  const [rawResults, setRawResults] = useState([]);
  const [status, setStatus] = useState('');
  const [loading, setLoading] = useState(false);
  const [progress, setProgress] = useState(0);

  // Mobile/UI state
  const [sidebarOpen, setSidebarOpen] = useState(false);

  // Feature state
  const [resultsSaved, setResultsSaved] = useState('');
  const [rubricSaved, setRubricSaved] = useState(false);
  const [activeTab, setActiveTab] = useState('grader');
  const [students, setStudents] = useState([]);
  const [templates, setTemplates] = useState([]);
  const [rubric, setRubric] = useState(null);
  const [previousResults, setPreviousResults] = useState([]);

  // Scores follow the rubric, so changing it re-marks what is on screen.
  const results = useMemo(() => rawResults.map(r => ({ ...r, ...scoreResult(r, rubric ?? DEFAULT_RUBRIC) })), [rawResults, rubric]);
  const analytics = useMemo(() => analyzeClass(results, rubric ?? DEFAULT_RUBRIC), [results, rubric]);
  const weakTopics = useMemo(() => getRecommendedReviewTopics(calculateTopicMastery(results)), [results]);
  const scoredPrevious = useMemo(() => previousResults.map(r => ({ ...r, ...scoreResult(r, rubric ?? DEFAULT_RUBRIC) })), [previousResults, rubric]);

  const missingAnswers = parsedKeyQuestions.filter(q => !String(q.answer).trim()).map(q => q.number);
  const keyReady = parsedKeyQuestions.length > 0 && missingAnswers.length === 0;

  useEffect(() => {
    fetchSavedKeys();
    loadFromLocalStorage();
  }, []);

  const loadFromLocalStorage = () => {
    const load = (storageKey, set) => {
      try {
        const value = localStorage.getItem(storageKey);
        if (value) set(JSON.parse(value));
      } catch { /* unreadable saved data is ignored */ }
    };
    load(STORAGE_KEYS.STUDENTS, setStudents);
    load(STORAGE_KEYS.TEMPLATES, setTemplates);
    load(STORAGE_KEYS.RUBRIC, setRubric);
    load(STORAGE_KEYS.RESULTS, setRawResults);
    load(STORAGE_KEYS.PREV_RESULTS, setPreviousResults);
  };

  const saveLocal = (storageKey, value) => {
    try {
      localStorage.setItem(storageKey, JSON.stringify(value));
    } catch {
      setStatus('This browser would not save that, so it will be gone when you close the page.');
    }
  };

  const fetchSavedKeys = async () => {
    try {
      setSavedKeys(await getKeys());
    } catch (error) {
      setStatus(`Saved keys are not available: ${error.message}`);
    }
  };

  const handleKeyFilesSelected = (files) => {
    try {
      validateImages(files);
      setKeyImages(files);
      setStatus('');
    } catch (error) { setStatus(error.message); }
  };

  const handleStudentFilesSelected = (files) => {
    try {
      validateImages(files);
      setStudentImages(files);
      setStudentNames(files.map((_, i) => students[i]?.name || `Student ${i + 1}`));
      setStatus('');
    } catch (error) { setStatus(error.message); }
  };

  const handleSelectSavedKey = (key) => {
    try {
      setParsedKeyQuestions(JSON.parse(key.extracted_text));
      setSelectedKeyId(key.id);
      setKeyImages([]);
      setStatus('Key selected');
    } catch (error) { setStatus('Error loading key'); }
  };

  const handleSelectTemplate = (template) => {
    setParsedKeyQuestions(template.questions);
    setSelectedKeyId(null);
    setKeyImages([]);
    setStatus(`Template "${template.name}" loaded`);
    setActiveTab('grader');
  };

  const handleDeleteKey = async (keyId) => {
    if (!confirm(`Delete key #${keyId}? This can't be undone.`)) return;
    try {
      await deleteKey(keyId);
      setSavedKeys(keys => keys.filter(k => k.id !== keyId));
      if (selectedKeyId === keyId) {
        setSelectedKeyId(null);
        setParsedKeyQuestions([]);
      }
      setStatus('Key deleted');
    } catch (error) { setStatus(`Could not delete the key: ${error.message}`); }
  };

  const handleSaveKey = async () => {
    try {
      const savedKey = await saveKeyText(JSON.stringify(parsedKeyQuestions));
      setSelectedKeyId(savedKey.id);
      setSavedKeys(keys => [savedKey, ...keys]);
      setStatus('Key saved!');
    } catch (error) { setStatus(`The key was not saved: ${error.message}`); }
  };

  const processKey = async () => {
    setLoading(true); setStatus('Reading the key...'); setProgress(0);
    try {
      const pages = await readImages(keyImages, (p) => {
        setProgress(p); setStatus(`Reading the key... ${Math.round(p * 100)}%`);
      });
      const unread = pages.find(page => page.error);
      if (unread) throw new Error(unread.error);
      const questions = parseQuestions(pages.map(page => page.text).join('\n'));
      if (questions.length === 0) {
        throw new Error('No numbered questions were found. Use a clear photo with numbers like "1." or add the key under Templates.');
      }
      setParsedKeyQuestions(questions);
      setSelectedKeyId(null);
      setStatus(`Found ${questions.length} question${questions.length === 1 ? '' : 's'}. Check the key below, then save it.`);
    } catch (error) {
      setStatus(`Error: ${error.message}`);
    } finally { setLoading(false); setProgress(0); }
  };

  const processStudentTests = async () => {
    setLoading(true); setStatus('Grading...'); setProgress(0);
    const keyText = JSON.stringify(parsedKeyQuestions);
    const testType = rubric?.name || DEFAULT_TEST_TYPE;
    try {
      const pages = await readImages(studentImages, (p) => {
        setProgress(p * 0.5);
        setStatus(`Reading photos... ${Math.round(p * 100)}%`);
      });

      const newResults = [];
      for (const [i, page] of pages.entries()) {
        const studentName = studentNames[i]?.trim() || `Student ${i + 1}`;
        setStatus(`Grading ${studentName}... (${i + 1}/${pages.length})`);
        setProgress(0.5 + (i / pages.length) * 0.5);
        const result = {
          studentNumber: i + 1, testType, studentName, verificationResult: [],
          email: students.find(s => s.name === studentName)?.email,
        };
        try {
          if (page.error) throw new Error(page.error);
          result.verificationResult = await verifyWork(page.text, keyText);
          result.studentText = page.text;
        } catch (error) {
          result.error = error.message;
        }
        newResults.push(result);
      }

      if (rawResults.length > 0) {
        setPreviousResults(rawResults);
        saveLocal(STORAGE_KEYS.PREV_RESULTS, rawResults);
      }
      updateResults(newResults);
      const failed = newResults.filter(r => r.error);
      setStatus(failed.length > 0
        ? `Finished, but ${failed.length} could not be graded: ${failed.map(r => `${r.studentName} (${r.error})`).join(', ')}`
        : 'Grading complete!');
      if (failed.length < newResults.length) setActiveTab('results');
    } catch (error) {
      setStatus(`Error: ${error.message}`);
    } finally { setLoading(false); setProgress(0); }
  };

  const updateResults = (next) => { setRawResults(next); setResultsSaved(''); saveLocal(STORAGE_KEYS.RESULTS, next); };

  // The teacher decides: any mark can be changed, and every score and export follows.
  const setMark = (resultIndex, questionIndex, mark) => updateResults(rawResults.map((r, i) => (i !== resultIndex ? r : {
    ...r,
    verificationResult: r.verificationResult.map((q, qi) => (qi !== questionIndex ? q : {
      ...q, correct: mark === 'correct', partial: mark === 'partial', needsReview: false,
    })),
  })));

  const handleSaveResults = async () => {
    setResultsSaved('Saving...');
    try {
      for (const r of results.filter(r => r.graded)) {
        await saveResult({
          testType: r.testType, studentName: r.studentName,
          studentAnswers: JSON.stringify(parseQuestions(r.studentText || '')), verificationResult: r.verificationResult,
        });
      }
      setResultsSaved('Saved.');
    } catch (error) { setResultsSaved(`Not everything was saved: ${error.message}`); }
  };

  const handleStudentsChange = (s) => { setStudents(s); saveLocal(STORAGE_KEYS.STUDENTS, s); };
  const handleSaveTemplate = (t) => { const n = [...templates, t]; setTemplates(n); saveLocal(STORAGE_KEYS.TEMPLATES, n); };
  const handleDeleteTemplate = (id) => { const n = templates.filter(t => t.id !== id); setTemplates(n); saveLocal(STORAGE_KEYS.TEMPLATES, n); };
  const handleSaveRubric = (r) => { setRubric(r); saveLocal(STORAGE_KEYS.RUBRIC, r); setRubricSaved(true); setTimeout(() => setRubricSaved(false), 3000); };

  // Quick action for teachers - grade with the last saved key
  const quickGrade = () => {
    if (savedKeys.length > 0 && !keyReady) {
      handleSelectSavedKey(savedKeys[0]);
    }
    setActiveTab('grader');
  };

  const tabs = [
    { id: 'grader', label: 'Grader', icon: '📝' },
    { id: 'results', label: 'Results', icon: '📊', disabled: results.length === 0 },
    { id: 'analytics', label: 'Analytics', icon: '📈', disabled: !analytics },
    { id: 'roster', label: 'Roster', icon: '👥' },
    { id: 'templates', label: 'Templates', icon: '📋' },
    { id: 'practice', label: 'Practice', icon: '✏️', disabled: results.length === 0 },
    { id: 'settings', label: 'Settings', icon: '⚙️' },
  ];

  return (
      <div className="flex flex-col md:flex-row min-h-screen bg-gray-100 dark:bg-gray-900">
        {/* Mobile Header */}
        {isMobile && (
          <div className="sticky top-0 z-50 bg-white dark:bg-gray-800 shadow-md p-3 flex items-center justify-between">
            <button
              onClick={() => setSidebarOpen(!sidebarOpen)}
              className="p-2 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 min-h-[44px] min-w-[44px] flex items-center justify-center"
              aria-label="Toggle menu"
            >
              <span className="text-xl">{sidebarOpen ? '✕' : '☰'}</span>
            </button>
            <h1 className="text-lg font-bold dark:text-white">Grader</h1>
            <ThemeToggle />
          </div>
        )}

        {/* Sidebar - Hidden on mobile unless open */}
        <div className={`
          ${isMobile ? 'fixed inset-0 z-40 transform transition-transform duration-300' : 'relative'}
          ${isMobile && !sidebarOpen ? '-translate-x-full' : 'translate-x-0'}
          ${isMobile ? 'w-full' : 'w-56'}
          bg-white dark:bg-gray-800 shadow-md flex flex-col
          ${isMobile ? 'pt-16' : ''}
        `}>
          {/* Overlay for mobile */}
          {isMobile && sidebarOpen && (
            <div
              className="absolute inset-0 bg-black/50 -z-10"
              onClick={() => setSidebarOpen(false)}
            />
          )}

          <div className={`${isMobile ? 'w-72 h-full bg-white dark:bg-gray-800' : 'w-full'} flex flex-col`}>
            {!isMobile && (
              <div className="p-4 border-b dark:border-gray-700">
                <h1 className="text-lg font-bold dark:text-white">Grader</h1>
                <p className="text-xs text-gray-500">AI-Powered</p>
              </div>
            )}

            {/* Teacher Quick Actions */}
            <div className="p-3 border-b dark:border-gray-700 bg-blue-50 dark:bg-blue-900/30">
              <p className="text-xs font-semibold text-blue-700 dark:text-blue-300 mb-2">Quick Actions</p>
              <div className="flex gap-2">
                <button
                  onClick={() => { quickGrade(); setSidebarOpen(false); }}
                  className="flex-1 py-2 px-3 bg-blue-600 text-white text-sm rounded-lg hover:bg-blue-700 min-h-[44px]"
                >
                  Quick Grade
                </button>
                {results.length > 0 && (
                  <button
                    onClick={() => { setActiveTab('results'); setSidebarOpen(false); }}
                    className="flex-1 py-2 px-3 bg-green-600 text-white text-sm rounded-lg hover:bg-green-700 min-h-[44px]"
                  >
                    View Results
                  </button>
                )}
              </div>
            </div>

            <nav className="flex-1 p-2 overflow-auto">
              {tabs.map(tab => (
                <button
                  key={tab.id}
                  onClick={() => { if (!tab.disabled) { setActiveTab(tab.id); setSidebarOpen(false); }}}
                  disabled={tab.disabled}
                  className={`w-full flex items-center gap-3 px-4 py-3 rounded-lg mb-1 text-base min-h-[48px] ${
                    activeTab === tab.id ? 'bg-blue-100 dark:bg-blue-900 text-blue-700 dark:text-blue-200' :
                    tab.disabled ? 'text-gray-400 cursor-not-allowed' :
                    'text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700'
                  }`}
                >
                  <span className="text-lg">{tab.icon}</span>
                  <span>{tab.label}</span>
                  {tab.id === 'results' && results.length > 0 && (
                    <span className="ml-auto bg-blue-500 text-white text-xs px-2 py-0.5 rounded-full">
                      {results.length}
                    </span>
                  )}
                </button>
              ))}
            </nav>

            {!isMobile && (
              <div className="p-3 border-t dark:border-gray-700">
                <ThemeToggle />
              </div>
            )}
            <div className="p-3 border-t dark:border-gray-700 flex items-center gap-4 text-sm text-gray-500">
              <a href="/privacy" className="underline inline-flex items-center">Privacy</a>
              {onSignOut && <button onClick={onSignOut} className="underline">Sign out</button>}
            </div>
          </div>
        </div>

        {/* Main Content */}
        <div className="flex-1 overflow-auto p-3 md:p-4">
          <div className="max-w-4xl mx-auto">
            {/* Grader */}
            {activeTab === 'grader' && (
              <div className="space-y-4 md:space-y-6">
                <Card>
                  <CardHeader className="pb-3 md:pb-6">
                    <CardTitle className="text-lg md:text-xl">Grade Assignments</CardTitle>
                    <CardDescription>Upload answer key and student tests</CardDescription>
                  </CardHeader>
                  <CardContent className="space-y-4 md:space-y-6">
                    {/* Answer Key */}
                    <div>
                      <h3 className="font-semibold mb-2 text-base">1. Answer Key</h3>
                      {savedKeys.length > 0 && (
                        <div className="flex flex-wrap gap-2 mb-3">
                          {savedKeys.map(key => (
                            <span key={key.id} className={`inline-flex items-center rounded-full border min-h-[44px] ${
                              selectedKeyId === key.id ? 'bg-blue-500 text-white' : 'bg-white dark:bg-gray-800 hover:border-blue-500'
                            }`}>
                              <button onClick={() => handleSelectSavedKey(key)} className="pl-4 pr-2 py-2 text-sm">
                                Key #{key.id} ({new Date(key.created_at).toLocaleDateString()})
                              </button>
                              <button onClick={() => handleDeleteKey(key.id)} className="pl-1 pr-3 py-2 text-sm" aria-label={`Delete key #${key.id}`}>×</button>
                            </span>
                          ))}
                        </div>
                      )}

                      {/* Camera Capture (mobile uses native camera, desktop uses file picker) */}
                      <div className="mb-3">
                        <input
                          ref={cameraInputRef}
                          type="file"
                          accept={IMAGE_ACCEPT}
                          {...(isMobile ? { capture: 'environment' } : {})}
                          className="hidden"
                          onChange={(e) => handleKeyFilesSelected(Array.from(e.target.files))}
                          multiple
                        />
                        <button
                          onClick={() => cameraInputRef.current?.click()}
                          className="w-full py-4 bg-blue-600 text-white rounded-lg text-base font-medium flex items-center justify-center gap-2 min-h-[56px] active:bg-blue-700"
                        >
                          <span className="text-xl">📷</span> {isMobile ? 'Take Photo of Answer Key' : 'Choose Answer Key Photo'}
                        </button>
                      </div>

                      <DragDropUpload onFilesSelected={handleKeyFilesSelected} accept={IMAGE_ACCEPT} multiple>
                        <div className={`border-2 border-dashed rounded-lg p-6 md:p-4 text-center min-h-[80px] flex items-center justify-center ${
                          keyImages.length > 0 ? 'border-green-500 bg-green-50 dark:bg-green-900/20' : 'border-gray-300'
                        }`}>
                          {keyImages.length > 0 ? (
                            <span className="text-green-700 dark:text-green-300 font-medium">{keyImages.length} file(s) selected</span>
                          ) : (
                            <span className="text-gray-500">{isMobile ? 'Tap to select files' : 'Drop answer key images or click'}</span>
                          )}
                        </div>
                      </DragDropUpload>
                      {keyImages.length > 0 && (
                        <Button onClick={processKey} disabled={loading} className="mt-3 w-full md:w-auto min-h-[48px]">
                          {loading ? 'Reading...' : 'Read Key'}
                        </Button>
                      )}
                      {keyReady && <p className="text-green-600 text-sm mt-2 font-medium">✓ Key ready ({parsedKeyQuestions.length} question{parsedKeyQuestions.length === 1 ? '' : 's'})</p>}
                      {missingAnswers.length > 0 && (
                        <p className="text-red-600 dark:text-red-400 text-sm mt-2 font-medium">
                          Add the answer for question {missingAnswers.join(', ')} below before you grade.
                        </p>
                      )}
                    </div>

                    {/* Student Tests */}
                    <div>
                      <h3 className="font-semibold mb-2 text-base">2. Student Tests</h3>
                      <p className="text-sm text-gray-500 mb-2">
                        One photo per student. Photos stay in this browser. The text read from them is sent to OpenAI to be
                        checked, so cover names before you photograph.
                      </p>

                      {/* Camera Capture for Student Tests */}
                      <div className="mb-3">
                        <input
                          ref={studentCameraRef}
                          type="file"
                          accept={IMAGE_ACCEPT}
                          {...(isMobile ? { capture: 'environment' } : {})}
                          className="hidden"
                          onChange={(e) => handleStudentFilesSelected(Array.from(e.target.files))}
                          multiple
                        />
                        <button
                          onClick={() => studentCameraRef.current?.click()}
                          className="w-full py-4 bg-green-600 text-white rounded-lg text-base font-medium flex items-center justify-center gap-2 min-h-[56px] active:bg-green-700"
                        >
                          <span className="text-xl">📷</span> {isMobile ? 'Take Photo of Student Test' : 'Choose Student Test Photos'}
                        </button>
                      </div>

                      <DragDropUpload onFilesSelected={handleStudentFilesSelected} accept={IMAGE_ACCEPT} multiple>
                        <div className={`border-2 border-dashed rounded-lg p-6 md:p-4 text-center min-h-[80px] flex items-center justify-center ${
                          studentImages.length > 0 ? 'border-green-500 bg-green-50 dark:bg-green-900/20' : 'border-gray-300'
                        }`}>
                          {studentImages.length > 0 ? (
                            <span className="text-green-700 dark:text-green-300 font-medium">{studentImages.length} file(s) selected</span>
                          ) : (
                            <span className="text-gray-500">{isMobile ? 'Tap to select files' : 'Drop student test images or click'}</span>
                          )}
                        </div>
                      </DragDropUpload>
                      {studentImages.length > 0 && (
                        <ul className="mt-3 space-y-2">
                          {studentImages.map((file, i) => (
                            <li key={i} className="flex items-center gap-2 text-sm">
                              <span className="w-1/2 truncate text-gray-500">{i + 1}. {file.name}</span>
                              <input aria-label={`Student for photo ${i + 1}`} list="roster" value={studentNames[i] ?? ''}
                                onChange={(e) => setStudentNames(studentNames.map((n, ni) => (ni === i ? e.target.value : n)))}
                                className="flex-1 min-w-0 h-10 px-3 border rounded-md bg-background" />
                            </li>
                          ))}
                          <datalist id="roster">{students.map(s => <option key={s.id} value={s.name} />)}</datalist>
                        </ul>
                      )}
                      <Button
                        onClick={processStudentTests}
                        disabled={loading || !keyReady || studentImages.length === 0}
                        className="mt-3 w-full md:w-auto min-h-[48px]"
                      >
                        {loading ? 'Grading...' : 'Grade Tests'}
                      </Button>
                    </div>

                    {/* Status */}
                    {status && (
                      <div className="p-4 bg-gray-100 dark:bg-gray-800 rounded-lg" role="status">
                        <p className="text-sm font-medium">{status}</p>
                        {loading && (
                          <div className="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3 mt-3">
                            <div
                              className="bg-blue-600 h-3 rounded-full transition-all duration-300"
                              style={{ width: `${progress * 100}%` }}
                            />
                          </div>
                        )}
                      </div>
                    )}
                  </CardContent>
                </Card>

                {parsedKeyQuestions.length > 0 && (
                  <Card>
                    <CardHeader>
                      <CardTitle className="text-lg md:text-xl">Answer Key</CardTitle>
                      <CardDescription>Photo reading makes mistakes. Correct anything that is wrong.</CardDescription>
                    </CardHeader>
                    <CardContent className="space-y-4">
                      <KeyQuestions questions={parsedKeyQuestions}
                        onChange={(questions) => { setParsedKeyQuestions(questions); setSelectedKeyId(null); }} />
                      <Button onClick={handleSaveKey} disabled={loading || !keyReady || selectedKeyId !== null}>
                        {selectedKeyId !== null ? 'Key saved' : 'Save key for next time'}
                      </Button>
                    </CardContent>
                  </Card>
                )}
              </div>
            )}

            {/* Results */}
            {activeTab === 'results' && results.length > 0 && (
              <div className="space-y-6">
                <AtRiskAlerts results={results} threshold={(rubric ?? DEFAULT_RUBRIC).passingScore} />
                <Card>
                  <CardHeader>
                    <CardTitle>Results ({results.length} student{results.length === 1 ? '' : 's'})</CardTitle>
                    <CardDescription>AI marking can be wrong. Check it, and change any mark you disagree with.</CardDescription>
                  </CardHeader>
                  <CardContent className="space-y-4">
                    {results.map((r, i) => (
                      <div key={i} className="p-4 border rounded-lg">
                        <div className="flex justify-between items-center mb-2">
                          <h3 className="font-semibold">{r.studentName}</h3>
                          {r.graded && (
                            <span className={`text-xl font-bold ${r.percentage >= GRADE_BOUNDARIES.B ? 'text-green-600' : r.percentage >= GRADE_BOUNDARIES.D ? 'text-yellow-600' : 'text-red-600'}`}>
                              {r.percentage.toFixed(0)}% {gradeLabel(r.percentage, rubric ?? DEFAULT_RUBRIC)}
                            </span>
                          )}
                        </div>
                        {!r.graded && <p className="text-sm text-red-600 dark:text-red-400">Not graded: {r.error}</p>}
                        {r.graded && <p className="text-sm text-gray-500 mb-2">{r.earned}/{r.possible} points, {r.correct}/{r.total} correct</p>}
                        <div className="space-y-1">
                          {r.verificationResult.map((q, qi) => (
                            <div key={qi} className={`p-2 rounded text-sm ${
                              q.correct ? 'bg-green-50 dark:bg-green-900/20' : q.partial || q.needsReview ? 'bg-yellow-50 dark:bg-yellow-900/20' : 'bg-red-50 dark:bg-red-900/20'
                            }`}>
                              <div className="flex flex-wrap items-center justify-between gap-2">
                                <p>
                                  <span className="font-medium">Q{q.questionNumber}:</span> {q.studentAnswer}
                                  {!q.correct && <span className="text-green-700 dark:text-green-400 ml-2">(Correct: {q.correctAnswer})</span>}
                                </p>
                                <div role="group" aria-label={`Mark for question ${q.questionNumber}`} className="flex gap-1">
                                  {MARKS.map(mark => (
                                    <button key={mark.id} aria-pressed={markOf(q) === mark.id} onClick={() => setMark(i, qi, mark.id)}
                                      className={`px-2 py-1 rounded border text-xs ${markOf(q) === mark.id ? 'bg-gray-800 text-white dark:bg-gray-200 dark:text-gray-900' : 'text-gray-500'}`}>
                                      {mark.symbol} {mark.label}
                                    </button>
                                  ))}
                                </div>
                              </div>
                              {q.explanation && <p className="text-xs text-gray-600 dark:text-gray-400 mt-1">{q.explanation}</p>}
                            </div>
                          ))}
                        </div>
                      </div>
                    ))}
                    <div className="flex flex-wrap items-center gap-3">
                      <Button variant="outline" size="sm" onClick={handleSaveResults} disabled={resultsSaved === 'Saving...' || !analytics}>
                        Save to this site&apos;s database
                      </Button>
                      <span className="text-sm text-gray-500" role="status">
                        {resultsSaved || 'Stores names, answers and marks. Until then they are only in this browser.'}
                      </span>
                    </div>
                  </CardContent>
                </Card>
                {analytics && <ExportPanel results={results} analytics={analytics} rubric={rubric ?? DEFAULT_RUBRIC} />}
              </div>
            )}

            {/* Analytics */}
            {activeTab === 'analytics' && analytics && (
              <div className="space-y-6">
                <ClassAnalytics analytics={analytics} rubric={rubric ?? DEFAULT_RUBRIC} />
                <TopicMastery results={results} />
                <ComparativeAnalysis currentResults={results} previousResults={scoredPrevious} passingScore={(rubric ?? DEFAULT_RUBRIC).passingScore} />
              </div>
            )}

            {/* Roster */}
            {activeTab === 'roster' && (
              <StudentRoster students={students} onStudentsChange={handleStudentsChange} />
            )}

            {/* Templates */}
            {activeTab === 'templates' && (
              <AnswerKeyTemplates templates={templates} onSelectTemplate={handleSelectTemplate}
                onSaveTemplate={handleSaveTemplate} onDeleteTemplate={handleDeleteTemplate} />
            )}

            {/* Practice */}
            {activeTab === 'practice' && results.length > 0 && (
              <PracticeGenerator weakTopics={weakTopics} results={results} />
            )}

            {/* Settings */}
            {activeTab === 'settings' && (
              <div className="space-y-6">
                <CustomRubric key={rubric ? "saved" : "default"} rubric={rubric} onSave={handleSaveRubric} />
                {rubricSaved && <p role="status" className="text-sm text-green-600">Rubric saved!</p>}
                <Card>
                  <CardHeader><CardTitle>Data</CardTitle></CardHeader>
                  <CardContent>
                    <Button variant="outline" size="sm" onClick={() => {
                      if (confirm('Delete the roster, templates, rubric and results kept in this browser?')) {
                        Object.values(STORAGE_KEYS).forEach(k => localStorage.removeItem(k));
                        setStudents([]); setTemplates([]); setRubric(null); setPreviousResults([]); setRawResults([]);
                      }
                    }}>Clear Local Data</Button>
                  </CardContent>
                </Card>
              </div>
            )}
          </div>
        </div>
      </div>
  );
}
