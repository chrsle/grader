# Grader

Checks math assignments against an answer key. A teacher photographs the key and the students' papers; the
text is read from the photos on the device, OpenAI compares it with the key, and the teacher reviews the marks.

AI marking can be wrong. Every mark can be changed, and the teacher decides.

There are two parts, and both use the same server:

- **Website** (`src/`): for one teacher or school. Roster, templates, rubric, class analytics, exports, practice problems.
- **iPhone app** (`ios/`): photograph, check, review. See [ios/README.md](ios/README.md).

## Run it

Needs Node 22.

```sh
npm ci
cp .env.example .env.local   # add your keys; the file says what each one is for
npm run dev                  # http://localhost:3000
```

Without `API_SECRET_KEY`, local development skips the sign-in. Without Supabase, everything works except saving
keys and results. Without `OPENAI_API_KEY`, checking and practice problems say they are not set up.

## Check it

```sh
npm run lint
npm test          # unit and API tests; OpenAI and Supabase are local stand-ins
npm run test:db   # the database rules, on a throwaway Postgres 15+
npm run build
```

`npm test` needs `openssl`. CI runs all of these on every push.

## How it works

1. **Photos stay on the device.** The browser reads them with [Tesseract.js](https://github.com/naptha/tesseract.js),
   which downloads its language file from a public CDN. One photo is one student. Printed text and neat writing work best.
2. **The key is checked first.** `src/utils/questions.js` finds lines such as `1. 3 + 4 = 7` or `Answer: 15`.
   Grading waits until every question has an answer.
3. **`POST /api/verify`** sends the text and the key to OpenAI and returns one mark per question. The question and the
   correct answer always come from the key. A skipped question is flagged, and a failed paper is never scored as zero.
4. **Scores** follow the rubric: points, partial credit, passing score and grade scale (`src/utils/scoring.js`).
   Changing the rubric re-marks what is on screen.
5. **Nothing about students reaches the database** unless the teacher presses "Save to this site's database". The
   roster, rubric, templates and results otherwise live in that browser.

The website has one access code (`API_SECRET_KEY`) instead of accounts, so everyone who has the code shares the saved
answer keys. The browser never talks to Supabase: the tables refuse everyone but the server.

The iPhone app calls `POST /api/app/check`. It has no account: the server checks a token Apple signed for that download,
counts checks per month, and gives subscribers a larger allowance. `APP_DAILY_CHECK_CAP` limits what everyone together can
spend. The plan (free checks, product ID) is in `shared/app-plan.json`, and the rules both parts share are tested against
the same `shared/*-cases.json` files.

## Before you launch

1. Create an OpenAI API key and set a monthly spending limit on it. Check that the model in `src/utils/constants.js` is
   still offered, or set `OPENAI_MODEL`.
2. Run `supabase/migrations/20270101000000_grader.sql` on your Supabase project. It keeps existing rows, but closes the
   browser access the older site used, so deploy this version at the same time.
3. If the older site was ever used: delete the photos in the `student_tests` bucket. They were reachable by anyone with a link.
4. Set the values from `.env.example` in your host (for example Vercel), then deploy. Remove `NEXT_PUBLIC_SUPABASE_KEY`
   and `NEXT_PUBLIC_API_KEY` if they are set.
5. Decide whether your school needs parents' consent or a data agreement before student work goes to OpenAI.
6. For the iPhone app, follow [ios/README.md](ios/README.md).

## License

MIT
