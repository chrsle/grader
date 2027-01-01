# App Privacy answers

What to enter in App Store Connect under App Privacy. It matches `ios/App/PrivacyInfo.xcprivacy` and the privacy page
(`src/app/privacy/page.js`). Change all three together.

**Do you or your third-party partners collect data from this app?** Yes.

| Data type | Used for | Linked to the user | Used for tracking | Why |
| --- | --- | --- | --- | --- |
| Other User Content | App Functionality | No | No | The text of a paper and the answer key, sent to be checked. We don't store it. OpenAI checks it and keeps logs for up to 30 days, longer if the law or a safety investigation requires. |
| User ID | App Functionality | Yes | No | A scrambled code made from the App Store's ID for the download. It counts checks each month. |
| Other Usage Data | App Functionality | Yes | No | How many checks were used this month, filed under that code and deleted within four months. |

Not collected, and why:

- **Photos or Videos:** pages are read on the iPhone. The photos are never sent.
- **Purchase History:** the server checks Apple's signed record of the subscription with each request and doesn't store it.
- **Name, contact details, location, identifiers for advertising, diagnostics:** the app never asks for or sends them.

**Still needed in App Store Connect**

- Privacy policy URL: your site's address followed by `/privacy`.
- Support URL: a page where people can reach you. There isn't one yet. The support address is notcarolfolt@gmail.com.
- Age rating: answer the questions for an app for adults who teach. Don't choose the Kids category.
