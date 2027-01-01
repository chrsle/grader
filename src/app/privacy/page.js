import plan from '../../../shared/app-plan.json';

export const metadata = { title: 'Privacy - Grader' };

const contact = process.env.NEXT_PUBLIC_CONTACT_EMAIL;

const H = ({ children }) => <h2 className="text-lg font-semibold pt-4">{children}</h2>;

// Keep this in step with what the code does, with ios/App/PrivacyInfo.xcprivacy and with
// AppStore/app-privacy.md. The iPhone app links here.
export default function Privacy() {
  return (
    <main className="max-w-2xl mx-auto p-6 space-y-3 leading-relaxed">
      <h1 className="text-2xl font-bold">Privacy</h1>
      <p>
        Grader checks math papers against an answer key. It is for teachers. Student work can be personal, so Grader
        handles as little of it as it can. There are no ads, no analytics and no tracking, and nothing is sold.
      </p>

      <H>What is sent to OpenAI</H>
      <p>
        Photos never leave your phone or browser. They are turned into text there. When you check a paper, that text and
        your answer key go to our server, which passes them to OpenAI to be checked. OpenAI says it does not use this data to
        train its models and deletes its logs of it within 30 days, unless the law or a safety investigation requires
        longer. We don&apos;t tell OpenAI who you are.
      </p>
      <p>
        If a paper has a student&apos;s name on it, the name can end up in that text. Cover names before you take the photo,
        or delete them from the text before you send it.
      </p>

      <H>The iPhone app</H>
      <ul className="list-disc pl-6 space-y-2">
        <li>It asks before anything is sent to OpenAI. You can say no, and you can change your mind in Settings.</li>
        <li>It has no account and never asks for your name or a student&apos;s name.</li>
        <li>Answer keys and results are kept on your iPhone, and in your own iPhone backup if you have one, not on our server. Delete them in Settings, or delete the app.</li>
        <li>
          Our server keeps a count of how many checks you have used each month ({plan.freeChecksPerMonth} are free). The count
          is filed under a scrambled code made from the App Store&apos;s ID for your download, and is deleted within four months.
        </li>
        <li>Apple handles payment. We only see whether a subscription is active.</li>
      </ul>

      <H>The website</H>
      <ul className="list-disc pl-6 space-y-2">
        <li>The roster, templates, rubric and results are kept in your browser. Settings can delete them.</li>
        <li>
          Answer keys you save, and results you choose to save, are stored in this site&apos;s database with the student names
          you typed, until whoever runs the site deletes them. Everyone with the site&apos;s access code shares the saved keys.
        </li>
        <li>One cookie keeps you signed in for 30 days.</li>
      </ul>

      <H>Like any website</H>
      <p>Our hosting company&apos;s logs include the internet address of each request for a short time, to keep the service running and stop abuse.</p>

      <H>Questions, or something to delete</H>
      <p>{contact ? <>Write to <a className="underline" href={`mailto:${contact}`}>{contact}</a>.</> : 'Ask whoever gave you access to this site.'}</p>
      <p className="text-sm text-gray-500">Last changed January 1, 2027.</p>
    </main>
  );
}
