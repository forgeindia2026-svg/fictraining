import { useEffect, useState } from 'react';
import {
  CheckCircle2,
  Clock,
  FileUp,
  ListChecks,
  Pencil,
  Plus,
  Search,
  Trash2,
  X,
} from 'lucide-react';
import { AssessmentQuestionItem, Bank } from '../types';

interface ParsedDraftItem {
  number: number;
  question: string;
  optionA: string;
  optionB: string;
  optionC: string;
  optionD: string;
  correctIndex: number;
  answerKeyDetected: boolean;
}

interface AssessmentBankPanelProps {
  banks: Bank[];
  apiBaseUrl: string;
  token?: string;
}

const OPTION_LABELS = ['A', 'B', 'C', 'D'] as const;

export function AssessmentBankPanel({
  banks,
  apiBaseUrl,
  token,
}: AssessmentBankPanelProps) {
  const [selectedBankId, setSelectedBankId] = useState<string>(banks[0]?.id ?? '');
  const [questionCount, setQuestionCount] = useState<number>(0);
  const [timerMinutes, setTimerMinutes] = useState<number>(0);
  const [questions, setQuestions] = useState<AssessmentQuestionItem[]>([]);
  const [loading, setLoading] = useState(false);
  const [statusMsg, setStatusMsg] = useState<string | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [searchTerm, setSearchTerm] = useState('');

  // PDF upload & preview state
  const [pdfFile, setPdfFile] = useState<File | null>(null);
  const [isParsingPdf, setIsParsingPdf] = useState(false);
  const [parsedDrafts, setParsedDrafts] = useState<ParsedDraftItem[] | null>(null);
  const [parseWarnings, setParseWarnings] = useState<string[]>([]);
  const [replaceOnPublish, setReplaceOnPublish] = useState(true);
  const [isPublishingBulk, setIsPublishingBulk] = useState(false);

  // Manual single-question add/edit state
  const [showAddForm, setShowAddForm] = useState(false);
  const [editingId, setEditingId] = useState<string | null>(null);
  const [draftQuestion, setDraftQuestion] = useState('');
  const [draftOptA, setDraftOptA] = useState('');
  const [draftOptB, setDraftOptB] = useState('');
  const [draftOptC, setDraftOptC] = useState('');
  const [draftOptD, setDraftOptD] = useState('');
  const [draftCorrectIndex, setDraftCorrectIndex] = useState(0);

  useEffect(() => {
    if (banks.length > 0 && !banks.some((b) => b.id === selectedBankId)) {
      setSelectedBankId(banks[0].id);
    }
  }, [banks, selectedBankId]);

  useEffect(() => {
    if (selectedBankId) {
      void loadBankAssessment(selectedBankId);
    }
  }, [selectedBankId, token]);

  async function loadBankAssessment(bankId: string) {
    setErrorMsg(null);
    if (!token) {
      const bank = banks.find((b) => b.id === bankId);
      setQuestionCount(bank?.assessmentQuestionCount ?? 0);
      setTimerMinutes(bank?.assessmentTimerMinutes ?? 0);
      return;
    }
    setLoading(true);
    try {
      const res = await fetch(
        `${apiBaseUrl}/admin/assessment-questions?bankId=${encodeURIComponent(bankId)}`,
        { headers: { Authorization: `Bearer ${token}` } }
      );
      if (!res.ok) throw new Error(`Failed to load assessment bank (${res.status})`);
      const data = (await res.json()) as {
        assessmentQuestionCount?: number;
        assessmentTimerMinutes?: number;
        questions?: AssessmentQuestionItem[];
      };
      setQuestionCount(Number(data.assessmentQuestionCount ?? 0));
      setTimerMinutes(Number(data.assessmentTimerMinutes ?? 0));
      setQuestions(Array.isArray(data.questions) ? data.questions : []);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Unable to load assessment questions');
    } finally {
      setLoading(false);
    }
  }

  async function handleSaveConfig() {
    setStatusMsg(null);
    setErrorMsg(null);
    if (!selectedBankId) return;
    if (!token) {
      setStatusMsg('Demo Mode: Exam count & timer preview saved locally.');
      return;
    }
    try {
      const res = await fetch(
        `${apiBaseUrl}/admin/banks/${selectedBankId}/assessment-config`,
        {
          method: 'PATCH',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${token}`,
          },
          body: JSON.stringify({
            questionCount: Math.max(0, Number(questionCount) || 0),
            timerMinutes: Math.max(0, Number(timerMinutes) || 0),
          }),
        }
      );
      if (!res.ok) throw new Error(`Failed to save exam settings (${res.status})`);
      setStatusMsg(
        `Exam settings saved: ${questionCount === 0 ? 'All uploaded' : questionCount} questions, ${
          timerMinutes === 0 ? 'No time limit' : `${timerMinutes} mins timer`
        }.`
      );
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Could not save config');
    }
  }

  async function handleExtractPdf() {
    setStatusMsg(null);
    setErrorMsg(null);
    if (!pdfFile) {
      setErrorMsg('Please choose a PDF file first.');
      return;
    }
    if (!token) {
      setErrorMsg('Sign in with Live Admin credentials to extract PDF files on the server.');
      return;
    }
    setIsParsingPdf(true);
    try {
      const fd = new FormData();
      fd.append('file', pdfFile);
      const res = await fetch(`${apiBaseUrl}/admin/assessment-questions/parse-pdf`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}` },
        body: fd,
      });
      if (!res.ok) throw new Error(`PDF parsing failed (${res.status})`);
      const data = (await res.json()) as {
        questions?: Array<{
          number?: number;
          question?: string;
          optionA?: string;
          optionB?: string;
          optionC?: string;
          optionD?: string;
          correctIndex?: number;
          answerKeyDetected?: boolean;
        }>;
        warnings?: string[];
      };
      const items = (data.questions ?? []).map((q, idx) => ({
        number: q.number ?? idx + 1,
        question: q.question ?? '',
        optionA: q.optionA ?? '',
        optionB: q.optionB ?? '',
        optionC: q.optionC ?? '',
        optionD: q.optionD ?? '',
        correctIndex: q.correctIndex ?? 0,
        answerKeyDetected: Boolean(q.answerKeyDetected),
      }));
      setParsedDrafts(items);
      setParseWarnings(data.warnings ?? []);
      if (items.length > 0) {
        setStatusMsg(`Extracted ${items.length} questions from "${pdfFile.name}". Review & click Publish below.`);
      }
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'PDF extraction error');
    } finally {
      setIsParsingPdf(false);
    }
  }

  function updateParsedDraft(index: number, patch: Partial<ParsedDraftItem>) {
    setParsedDrafts((prev) =>
      prev ? prev.map((item, i) => (i === index ? { ...item, ...patch } : item)) : prev
    );
  }

  async function handlePublishParsed() {
    if (!parsedDrafts || parsedDrafts.length === 0 || !selectedBankId || !token) return;
    setIsPublishingBulk(true);
    setStatusMsg(null);
    setErrorMsg(null);
    try {
      const res = await fetch(`${apiBaseUrl}/admin/assessment-questions/bulk`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
          bankId: selectedBankId,
          replaceExisting: replaceOnPublish,
          questions: parsedDrafts.map((d) => ({
            question: d.question.trim(),
            optionA: d.optionA.trim(),
            optionB: d.optionB.trim(),
            optionC: d.optionC.trim() || null,
            optionD: d.optionD.trim() || null,
            correctIndex: d.correctIndex,
          })),
        }),
      });
      if (!res.ok) throw new Error(`Publish failed (${res.status})`);
      const data = (await res.json()) as { savedCount?: number };
      setParsedDrafts(null);
      setPdfFile(null);
      setParseWarnings([]);
      await loadBankAssessment(selectedBankId);
      setStatusMsg(`Published ${data.savedCount ?? parsedDrafts.length} assessment questions to live app!`);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Publish failed');
    } finally {
      setIsPublishingBulk(false);
    }
  }

  function openSingleEditor(existing?: AssessmentQuestionItem) {
    if (existing) {
      setEditingId(existing.id);
      setDraftQuestion(existing.questionText);
      setDraftOptA(existing.optionA);
      setDraftOptB(existing.optionB);
      setDraftOptC(existing.optionC ?? '');
      setDraftOptD(existing.optionD ?? '');
      setDraftCorrectIndex(existing.correctIndex);
    } else {
      setEditingId(null);
      setDraftQuestion('');
      setDraftOptA('');
      setDraftOptB('');
      setDraftOptC('');
      setDraftOptD('');
      setDraftCorrectIndex(0);
    }
    setShowAddForm(true);
  }

  async function handleSaveSingleQuestion() {
    if (!draftQuestion.trim() || !draftOptA.trim() || !draftOptB.trim() || !selectedBankId || !token) {
      setErrorMsg('Question text, Option A, and Option B are required.');
      return;
    }
    setErrorMsg(null);
    setStatusMsg(null);
    try {
      const payload = {
        bankId: selectedBankId,
        question: draftQuestion.trim(),
        optionA: draftOptA.trim(),
        optionB: draftOptB.trim(),
        optionC: draftOptC.trim() || null,
        optionD: draftOptD.trim() || null,
        correctIndex: draftCorrectIndex,
      };
      const url = editingId
        ? `${apiBaseUrl}/admin/assessment-questions/${editingId}`
        : `${apiBaseUrl}/admin/assessment-questions`;
      const res = await fetch(url, {
        method: editingId ? 'PATCH' : 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(payload),
      });
      if (!res.ok) throw new Error(`Save failed (${res.status})`);
      setShowAddForm(false);
      setEditingId(null);
      await loadBankAssessment(selectedBankId);
      setStatusMsg(editingId ? 'Question updated.' : 'New assessment question added.');
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Unable to save question');
    }
  }

  async function handleDeleteSingle(id: string) {
    if (!token) return;
    await fetch(`${apiBaseUrl}/admin/assessment-questions/${id}`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${token}` },
    });
    setQuestions((prev) => prev.filter((q) => q.id !== id));
  }

  async function handleClearAll() {
    if (!token || !selectedBankId) return;
    if (!window.confirm('Delete all uploaded assessment questions for this bank?')) return;
    await fetch(`${apiBaseUrl}/admin/assessment-questions/bank/${selectedBankId}`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${token}` },
    });
    setQuestions([]);
    setStatusMsg('Cleared all assessment questions for this bank.');
  }

  const filteredQuestions = questions.filter((q) => {
    const s = searchTerm.trim().toLowerCase();
    if (!s) return true;
    return (
      q.questionText.toLowerCase().includes(s) ||
      q.optionA.toLowerCase().includes(s) ||
      q.optionB.toLowerCase().includes(s)
    );
  });

  const selectedBank = banks.find((b) => b.id === selectedBankId);

  return (
    <>
      <div className="topbar">
        <div>
          <h2>Stage 2 • Bank Assessment Questions &amp; Exam Timer</h2>
          <p>
            Upload a bulk MCQ PDF (e.g., 100 questions), configure how many questions
            appear per attempt, and set an exam countdown timer.
          </p>
        </div>
        <div className="row" style={{ gap: 8 }}>
          <select
            className="select"
            style={{ width: 220 }}
            value={selectedBankId}
            onChange={(e) => setSelectedBankId(e.target.value)}
          >
            {banks.map((b) => (
              <option key={b.id} value={b.id}>
                {b.name} ({b.code})
              </option>
            ))}
          </select>
        </div>
      </div>

      {statusMsg && (
        <div
          className="card"
          style={{
            marginBottom: 14,
            background: '#ecfdf5',
            borderColor: '#6ee7b7',
            color: '#065f46',
            display: 'flex',
            alignItems: 'center',
            gap: 8,
            padding: '12px 16px',
          }}
        >
          <CheckCircle2 size={18} />
          <span>{statusMsg}</span>
        </div>
      )}

      {errorMsg && (
        <div
          className="card"
          style={{
            marginBottom: 14,
            background: '#fef2f2',
            borderColor: '#fca5a5',
            color: '#991b1b',
            padding: '12px 16px',
          }}
        >
          {errorMsg}
        </div>
      )}

      {/* 1. Exam Count & Timer Configuration + Bulk PDF Upload */}
      <div className="grid-2" style={{ marginBottom: 18 }}>
        <div className="card stack">
          <div className="row" style={{ gap: 8 }}>
            <Clock size={18} color="#1d4ed8" />
            <h3 style={{ margin: 0 }}>Exam Question Count &amp; Timer</h3>
          </div>
          <p style={{ fontSize: 13, color: '#64748b', margin: 0 }}>
            Configure how Stage 2 runs in the mobile app for{' '}
            <strong>{selectedBank?.name ?? 'Selected Bank'}</strong> (currently{' '}
            <strong>{questions.length}</strong> questions uploaded).
          </p>

          <div className="field">
            <label>Questions per Exam Attempt (0 = All {questions.length})</label>
            <div className="row" style={{ gap: 8 }}>
              <input
                type="number"
                min={0}
                className="input"
                value={questionCount}
                onChange={(e) => setQuestionCount(Math.max(0, Number(e.target.value) || 0))}
              />
              <select
                className="select"
                style={{ width: 170 }}
                value={[0, 10, 25, 50, 75, 100].includes(questionCount) ? questionCount : -1}
                onChange={(e) => {
                  const val = Number(e.target.value);
                  if (val >= 0) setQuestionCount(val);
                }}
              >
                <option value={0}>All Questions (0)</option>
                <option value={10}>10 Questions</option>
                <option value={25}>25 Questions</option>
                <option value={50}>50 Questions</option>
                <option value={75}>75 Questions</option>
                <option value={100}>100 Questions</option>
                <option value={-1}>Custom</option>
              </select>
            </div>
            <span style={{ fontSize: 12, color: '#64748b' }}>
              {questionCount === 0
                ? 'Candidates will receive all uploaded questions in order.'
                : questions.length > questionCount
                ? `Candidates will get ${questionCount} randomly sampled questions out of ${questions.length}.`
                : `Will serve all ${questions.length} available questions (upload more to reach ${questionCount}).`}
            </span>
          </div>

          <div className="field">
            <label>Exam Countdown Timer (Minutes, 0 = Untimed)</label>
            <div className="row" style={{ gap: 8 }}>
              <input
                type="number"
                min={0}
                className="input"
                value={timerMinutes}
                onChange={(e) => setTimerMinutes(Math.max(0, Number(e.target.value) || 0))}
              />
              <select
                className="select"
                style={{ width: 170 }}
                value={[0, 15, 30, 45, 60, 90, 120].includes(timerMinutes) ? timerMinutes : -1}
                onChange={(e) => {
                  const val = Number(e.target.value);
                  if (val >= 0) setTimerMinutes(val);
                }}
              >
                <option value={0}>No Timer (0 min)</option>
                <option value={15}>15 Minutes</option>
                <option value={30}>30 Minutes</option>
                <option value={45}>45 Minutes</option>
                <option value={60}>60 Minutes</option>
                <option value={90}>90 Minutes</option>
                <option value={120}>120 Minutes</option>
                <option value={-1}>Custom</option>
              </select>
            </div>
            <span style={{ fontSize: 12, color: '#64748b' }}>
              {timerMinutes > 0
                ? `Auto-submits assessment automatically when ${timerMinutes}:00 runs out.`
                : 'No time limit enforced during the assessment.'}
            </span>
          </div>

          <button type="button" className="btn btn-primary" onClick={handleSaveConfig}>
            Save Exam Settings
          </button>
        </div>

        <div className="card stack">
          <div className="row" style={{ gap: 8 }}>
            <FileUp size={18} color="#1d4ed8" />
            <h3 style={{ margin: 0 }}>Bulk Import Questions from PDF</h3>
          </div>
          <p style={{ fontSize: 13, color: '#64748b', margin: 0 }}>
            Upload a text PDF with numbered MCQs (e.g., 100 questions). Supported format:
            <code> 1. Question? A) Opt1 B) Opt2 C) Opt3 D) Opt4 Answer: B</code> or a trailing{' '}
            <code>Answer Key</code> section.
          </p>

          <div className="field">
            <label>Select Assessment Question PDF</label>
            <input
              type="file"
              accept=".pdf,application/pdf"
              className="input"
              onChange={(e) => setPdfFile(e.target.files?.[0] ?? null)}
            />
          </div>

          <button
            type="button"
            className="btn btn-primary"
            disabled={!pdfFile || isParsingPdf}
            onClick={handleExtractPdf}
          >
            {isParsingPdf ? 'Extracting PDF Questions...' : 'Extract & Preview Questions'}
          </button>

          <button
            type="button"
            className="btn"
            style={{ border: '1px solid #cbd5e1', background: '#fff', color: '#0f172a' }}
            onClick={() => openSingleEditor()}
          >
            <Plus size={15} /> Add Single Question Manually
          </button>
        </div>
      </div>

      {/* 2. Parsed PDF Preview & Review Drawer */}
      {parsedDrafts && (
        <div className="card stack" style={{ marginBottom: 18, border: '2px solid #2563eb' }}>
          <div className="row" style={{ justifyContent: 'space-between', flexWrap: 'wrap', gap: 12 }}>
            <div>
              <h3 style={{ margin: 0 }}>
                PDF Preview — {parsedDrafts.length} Extracted Questions
              </h3>
              <p style={{ margin: '4px 0 0', fontSize: 12.5, color: '#475569' }}>
                Verify options &amp; correct answer badges before publishing to candidates.
              </p>
            </div>
            <div className="row" style={{ gap: 12 }}>
              <label style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 13 }}>
                <input
                  type="checkbox"
                  checked={replaceOnPublish}
                  onChange={(e) => setReplaceOnPublish(e.target.checked)}
                />
                Replace existing bank questions
              </label>
              <button
                type="button"
                className="btn"
                onClick={() => setParsedDrafts(null)}
              >
                Discard Preview
              </button>
              <button
                type="button"
                className="btn btn-primary"
                disabled={isPublishingBulk || parsedDrafts.length === 0}
                onClick={handlePublishParsed}
              >
                {isPublishingBulk
                  ? 'Publishing...'
                  : `Publish All ${parsedDrafts.length} Questions`}
              </button>
            </div>
          </div>

          {parseWarnings.length > 0 && (
            <div
              style={{
                padding: '10px 14px',
                borderRadius: 8,
                background: '#fffbeb',
                border: '1px solid #fcd34d',
                color: '#92400e',
                fontSize: 12.5,
              }}
            >
              {parseWarnings.map((w, i) => (
                <div key={i}>• {w}</div>
              ))}
            </div>
          )}

          <div style={{ maxHeight: 460, overflowY: 'auto', display: 'grid', gap: 10 }}>
            {parsedDrafts.map((item, idx) => (
              <div
                key={idx}
                style={{
                  border: '1px solid #e2e8f0',
                  borderRadius: 10,
                  padding: 12,
                  background: '#f8fafc',
                }}
              >
                <div className="row" style={{ justifyContent: 'space-between', marginBottom: 8 }}>
                  <strong>Q{idx + 1} (PDF #{item.number})</strong>
                  <div className="row" style={{ gap: 8 }}>
                    {!item.answerKeyDetected && (
                      <span className="pill" style={{ background: '#fef3c7', color: '#92400e' }}>
                        Verify Answer Key
                      </span>
                    )}
                    <select
                      className="select"
                      style={{ width: 150, padding: '4px 8px' }}
                      value={item.correctIndex}
                      onChange={(e) =>
                        updateParsedDraft(idx, { correctIndex: Number(e.target.value) })
                      }
                    >
                      <option value={0}>Correct: A</option>
                      <option value={1}>Correct: B</option>
                      {item.optionC.trim() && <option value={2}>Correct: C</option>}
                      {item.optionD.trim() && <option value={3}>Correct: D</option>}
                    </select>
                    <button
                      type="button"
                      className="btn-icon-danger"
                      onClick={() =>
                        setParsedDrafts((prev) =>
                          prev ? prev.filter((_, i) => i !== idx) : prev
                        )
                      }
                    >
                      <Trash2 size={14} />
                    </button>
                  </div>
                </div>
                <input
                  className="input"
                  style={{ marginBottom: 8 }}
                  value={item.question}
                  onChange={(e) => updateParsedDraft(idx, { question: e.target.value })}
                />
                <div className="grid-2" style={{ gap: 8 }}>
                  <input
                    className="input"
                    placeholder="Option A"
                    value={item.optionA}
                    onChange={(e) => updateParsedDraft(idx, { optionA: e.target.value })}
                  />
                  <input
                    className="input"
                    placeholder="Option B"
                    value={item.optionB}
                    onChange={(e) => updateParsedDraft(idx, { optionB: e.target.value })}
                  />
                  <input
                    className="input"
                    placeholder="Option C (optional)"
                    value={item.optionC}
                    onChange={(e) => updateParsedDraft(idx, { optionC: e.target.value })}
                  />
                  <input
                    className="input"
                    placeholder="Option D (optional)"
                    value={item.optionD}
                    onChange={(e) => updateParsedDraft(idx, { optionD: e.target.value })}
                  />
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* 3. Single Question Add/Edit Modal */}
      {showAddForm && (
        <div className="card stack" style={{ marginBottom: 18, border: '1px solid #93c5fd' }}>
          <div className="row" style={{ justifyContent: 'space-between' }}>
            <h3 style={{ margin: 0 }}>
              {editingId ? 'Edit Assessment Question' : 'Add Single Assessment Question'}
            </h3>
            <button type="button" className="btn" onClick={() => setShowAddForm(false)}>
              <X size={15} /> Close
            </button>
          </div>
          <div className="field">
            <label>Question Text *</label>
            <textarea
              className="input"
              rows={2}
              value={draftQuestion}
              onChange={(e) => setDraftQuestion(e.target.value)}
            />
          </div>
          <div className="grid-2">
            <div className="field">
              <label>Option A *</label>
              <input
                className="input"
                value={draftOptA}
                onChange={(e) => setDraftOptA(e.target.value)}
              />
            </div>
            <div className="field">
              <label>Option B *</label>
              <input
                className="input"
                value={draftOptB}
                onChange={(e) => setDraftOptB(e.target.value)}
              />
            </div>
            <div className="field">
              <label>Option C</label>
              <input
                className="input"
                value={draftOptC}
                onChange={(e) => setDraftOptC(e.target.value)}
              />
            </div>
            <div className="field">
              <label>Option D</label>
              <input
                className="input"
                value={draftOptD}
                onChange={(e) => setDraftOptD(e.target.value)}
              />
            </div>
          </div>
          <div className="field" style={{ maxWidth: 260 }}>
            <label>Correct Option</label>
            <select
              className="select"
              value={draftCorrectIndex}
              onChange={(e) => setDraftCorrectIndex(Number(e.target.value))}
            >
              <option value={0}>Option A</option>
              <option value={1}>Option B</option>
              {draftOptC.trim() && <option value={2}>Option C</option>}
              {draftOptD.trim() && <option value={3}>Option D</option>}
            </select>
          </div>
          <div className="row" style={{ gap: 8 }}>
            <button type="button" className="btn btn-primary" onClick={handleSaveSingleQuestion}>
              Save Question
            </button>
          </div>
        </div>
      )}

      {/* 4. Published Question Bank Table */}
      <div className="card">
        <div className="card-header" style={{ flexWrap: 'wrap', gap: 10 }}>
          <div className="row" style={{ gap: 8 }}>
            <ListChecks size={18} color="#1d4ed8" />
            <div>
              <h3 className="card-title" style={{ margin: 0 }}>
                Published Assessment Bank ({questions.length} Questions)
              </h3>
              <p className="card-subtitle" style={{ margin: 0 }}>
                Active for {selectedBank?.name ?? 'Bank'} Stage 2 exam
              </p>
            </div>
          </div>
          <div className="row" style={{ gap: 8 }}>
            <div style={{ position: 'relative' }}>
              <Search
                size={14}
                style={{ position: 'absolute', left: 10, top: 11, color: '#64748b' }}
              />
              <input
                className="input"
                style={{ paddingLeft: 30, width: 220 }}
                placeholder="Search questions..."
                value={searchTerm}
                onChange={(e) => setSearchTerm(e.target.value)}
              />
            </div>
            {questions.length > 0 && (
              <button
                type="button"
                className="btn-icon-danger"
                style={{ padding: '8px 12px', borderRadius: 8 }}
                onClick={handleClearAll}
              >
                <Trash2 size={14} /> Clear All
              </button>
            )}
          </div>
        </div>

        {loading ? (
          <p style={{ padding: 16, color: '#64748b' }}>Loading assessment questions...</p>
        ) : filteredQuestions.length === 0 ? (
          <p style={{ padding: 16, color: '#64748b', fontSize: 13 }}>
            No assessment questions uploaded yet for this bank. Candidates currently see the
            built-in 5 sample questions until you upload a PDF or add questions above.
          </p>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th style={{ width: 56 }}>#</th>
                  <th>Question &amp; Options</th>
                  <th style={{ width: 110 }}>Answer</th>
                  <th style={{ width: 100, textAlign: 'right' }}>Actions</th>
                </tr>
              </thead>
              <tbody>
                {filteredQuestions.map((q, idx) => (
                  <tr key={q.id}>
                    <td>
                      <strong>Q{idx + 1}</strong>
                    </td>
                    <td>
                      <div style={{ fontWeight: 600, color: '#0f172a', marginBottom: 4 }}>
                        {q.questionText}
                      </div>
                      <div style={{ fontSize: 12.5, color: '#475569', display: 'flex', flexWrap: 'wrap', gap: 10 }}>
                        <span>A) {q.optionA}</span>
                        <span>B) {q.optionB}</span>
                        {q.optionC && <span>C) {q.optionC}</span>}
                        {q.optionD && <span>D) {q.optionD}</span>}
                      </div>
                    </td>
                    <td>
                      <span className="pill pill-ready">
                        Option {OPTION_LABELS[q.correctIndex] ?? 'A'}
                      </span>
                    </td>
                    <td style={{ textAlign: 'right' }}>
                      <div className="row" style={{ justifyContent: 'flex-end', gap: 6 }}>
                        <button
                          type="button"
                          className="btn"
                          style={{ padding: '4px 8px' }}
                          onClick={() => openSingleEditor(q)}
                        >
                          <Pencil size={13} />
                        </button>
                        <button
                          type="button"
                          className="btn-icon-danger"
                          onClick={() => handleDeleteSingle(q.id)}
                        >
                          <Trash2 size={14} />
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </>
  );
}
