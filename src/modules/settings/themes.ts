/** Accent palettes offered in the admin panel. The colours themselves live in app/globals.css. */
export const ACCENT_THEMES = [
  { id: 'cherry', label: 'Cherry', color: '#B3264A', light: '#D85A78' },
  { id: 'sapphire', label: 'Sapphire', color: '#2F6BD8', light: '#6C9BF0' },
  { id: 'emerald', label: 'Emerald', color: '#0D7D5C', light: '#34B890' },
  { id: 'amethyst', label: 'Amethyst', color: '#7C4DCC', light: '#A884EC' },
  { id: 'copper', label: 'Copper', color: '#A95A1B', light: '#DE8E4C' },
  { id: 'teal', label: 'Teal', color: '#0E7C90', light: '#3CB7CC' },
] as const;

export type AccentId = (typeof ACCENT_THEMES)[number]['id'];

export function getAccent(id: string | null | undefined) {
  return ACCENT_THEMES.find((theme) => theme.id === id) ?? ACCENT_THEMES[0];
}
