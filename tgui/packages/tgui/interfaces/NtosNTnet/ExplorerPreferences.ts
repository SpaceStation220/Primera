export const textSizes = { small: 0.9, normal: 1, large: 1.15 } as const;
export type ExplorerPreferences = { opacity: number; textSize: keyof typeof textSizes };
export const defaultExplorerPreferences: ExplorerPreferences = { opacity: 0, textSize: 'normal' };

export function normalizeExplorerPreferences(value: unknown): ExplorerPreferences {
  if (!value || typeof value !== 'object') return { ...defaultExplorerPreferences };
  const { opacity, textSize } = value as Partial<ExplorerPreferences>;
  return {
    opacity: typeof opacity === 'number' && Number.isFinite(opacity) && opacity >= 0 && opacity <= 100
      ? Math.round(opacity / 5) * 5 : 0,
    textSize: textSize === 'small' || textSize === 'large' ? textSize : 'normal',
  };
}
