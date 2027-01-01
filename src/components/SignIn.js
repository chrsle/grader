'use client';

import React, { useState } from 'react';
import { Card, CardHeader, CardTitle, CardDescription, CardContent } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { signIn } from '../utils/api';

const SignIn = ({ onSignedIn }) => {
  const [code, setCode] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  const submit = async (event) => {
    event.preventDefault();
    setBusy(true);
    setError('');
    try {
      await signIn(code);
      onSignedIn();
    } catch (err) {
      setError(err.message);
      setBusy(false);
    }
  };

  return (
    <main className="min-h-screen flex items-center justify-center bg-gray-100 dark:bg-gray-900 p-4">
      <Card className="w-full max-w-sm">
        <CardHeader>
          <CardTitle className="text-lg">Grader</CardTitle>
          <CardDescription>Enter the access code for this site. Whoever set it up has it.</CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={submit} className="space-y-3">
            <Input type="password" autoComplete="current-password" aria-label="Access code" value={code}
              onChange={(e) => setCode(e.target.value)} />
            {error && <p role="alert" className="text-sm text-red-600 dark:text-red-400">{error}</p>}
            <Button type="submit" disabled={busy || !code} className="w-full min-h-[44px]">
              {busy ? 'Signing in...' : 'Sign in'}
            </Button>
          </form>
          <p className="text-xs text-gray-500 mt-4"><a href="/privacy" className="underline">Privacy</a></p>
        </CardContent>
      </Card>
    </main>
  );
};

export default SignIn;
