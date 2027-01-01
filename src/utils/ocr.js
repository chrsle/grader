import { createWorker } from 'tesseract.js';

/**
 * Reads the text in each image, in order, in the browser. One image at a time with one
 * worker: a class of 30 photos at once would run a phone or laptop out of memory.
 * @returns {Promise<{text?: string, error?: string}[]>} one entry per image; one photo
 *   that can't be read doesn't lose the others.
 */
export async function readImages(images, onProgress = () => {}) {
  let current = 0;
  const worker = await createWorker('eng', 1, {
    logger: (m) => {
      if (m.status === 'recognizing text') onProgress((current + m.progress) / images.length);
    },
    errorHandler: () => {}, // failures arrive through the promise below
  });
  try {
    const results = [];
    for (const image of images) {
      try {
        results.push({ text: (await worker.recognize(image)).data.text });
      } catch {
        results.push({ error: 'This photo could not be read.' });
      }
      current += 1;
      onProgress(current / images.length);
    }
    return results;
  } finally {
    await worker.terminate();
  }
}
