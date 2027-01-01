// A certificate chain shaped like Apple's, made with openssl for each run, so the real
// verification code can be tested with tokens we sign ourselves.
import { execFileSync } from 'child_process';
import { createPrivateKey, sign, X509Certificate } from 'crypto';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'fs';
import { tmpdir } from 'os';
import { join } from 'path';

export function makeChain() {
  const dir = mkdtempSync(join(tmpdir(), 'grader-apple-'));
  const openssl = (...args) => execFileSync('openssl', args, { cwd: dir, stdio: 'pipe' });
  const issue = (name, issuer, extensions) => {
    writeFileSync(join(dir, `${name}.ext`), extensions);
    openssl('ecparam', '-name', 'prime256v1', '-genkey', '-noout', '-out', `${name}.key`);
    openssl('req', '-new', '-key', `${name}.key`, '-subj', `/CN=Test ${name}`, '-out', `${name}.csr`);
    openssl('x509', '-req', '-in', `${name}.csr`, '-days', '3650', '-extfile', `${name}.ext`, '-out', `${name}.pem`,
      ...(issuer ? ['-CA', `${issuer}.pem`, '-CAkey', `${issuer}.key`, '-CAcreateserial'] : ['-signkey', `${name}.key`]));
  };
  issue('root', null, 'basicConstraints=critical,CA:TRUE');
  issue('intermediate', 'root', 'basicConstraints=critical,CA:TRUE\n1.2.840.113635.100.6.2.1=ASN1:NULL');
  issue('leaf', 'intermediate', 'basicConstraints=critical,CA:FALSE\n1.2.840.113635.100.6.11.1=ASN1:NULL');
  const der = (name) => new X509Certificate(readFileSync(join(dir, `${name}.pem`))).raw;
  const chain = { root: der('root'), x5c: ['leaf', 'intermediate', 'root'].map(n => der(n).toString('base64')), key: createPrivateKey(readFileSync(join(dir, 'leaf.key'))) };
  rmSync(dir, { recursive: true });
  return chain;
}

const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');

export function signToken(chain, payload, alg = 'ES256') {
  const body = `${encode({ alg, x5c: chain.x5c })}.${encode(payload)}`;
  return `${body}.${sign('sha256', Buffer.from(body), { key: chain.key, dsaEncoding: 'ieee-p1363' }).toString('base64url')}`;
}
