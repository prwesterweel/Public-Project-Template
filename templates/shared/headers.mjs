// Parser and matcher for the _headers file of static hosts (subset: exact paths and a trailing /* splat).
// Used by the dev-server and the tests, so local headers equal production headers.

const HEADER_NAME = /^[A-Za-z0-9-]+$/;

/**
 * Parse _headers text into [{ path, headers: [[name, value], ...] }].
 * Throws on anything it does not understand (fail closed).
 */
export function parseHeaders(text) {
  const rules = [];
  let current = null;
  const lines = text.split(/\r?\n/);
  lines.forEach((raw, i) => {
    const lineNo = i + 1;
    if (raw.trim() === '' || raw.trim().startsWith('#')) return;
    if (!/^\s/.test(raw)) {
      const path = raw.trim();
      if (!path.startsWith('/') || /\s/.test(path)) {
        throw new Error(`_headers:${lineNo}: invalid path "${path}"`);
      }
      const star = path.indexOf('*');
      if (star !== -1 && (star !== path.length - 1 || !path.endsWith('/*'))) {
        throw new Error(`_headers:${lineNo}: only a trailing /* splat is supported`);
      }
      current = { path, headers: [] };
      rules.push(current);
      return;
    }
    if (!current) throw new Error(`_headers:${lineNo}: header before any path`);
    const line = raw.trim();
    const colon = line.indexOf(':');
    if (colon <= 0) throw new Error(`_headers:${lineNo}: expected "Name: value"`);
    const name = line.slice(0, colon).trim();
    const value = line.slice(colon + 1).trim();
    if (!HEADER_NAME.test(name) || value === '') {
      throw new Error(`_headers:${lineNo}: invalid header "${line}"`);
    }
    current.headers.push([name, value]);
  });
  return rules;
}

export function pathMatches(rulePath, urlPath) {
  if (rulePath.endsWith('/*')) return urlPath.startsWith(rulePath.slice(0, -1));
  return rulePath === urlPath;
}

/**
 * Headers for a URL path, combined over all matching rules (as static hosts do): the same header
 * name in several matching rules is joined with ", ". Keys are lower-case.
 */
export function headersFor(rules, urlPath) {
  const out = {};
  for (const rule of rules) {
    if (!pathMatches(rule.path, urlPath)) continue;
    for (const [name, value] of rule.headers) {
      const key = name.toLowerCase();
      out[key] = key in out ? `${out[key]}, ${value}` : value;
    }
  }
  return out;
}

/** Parse a CSP value into a Map(directive -> [sources]). */
export function parseCsp(value) {
  const map = new Map();
  for (const part of value.split(';')) {
    const [directive, ...sources] = part.trim().split(/\s+/);
    if (directive) map.set(directive.toLowerCase(), sources);
  }
  return map;
}
