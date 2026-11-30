/** Estate login shortform helpers. e.g. "Terra Crest" -> "TERRA-CREST". */
export function estateShortform(name: string): string {
  return String(name || '')
    .normalize('NFKD')
    .toUpperCase()
    .replace(/[^A-Z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 32);
}

/** Normalises anything the user types into the canonical shortform key. */
export function normaliseEstateIdentifier(value: string): string {
  return estateShortform(value);
}
