import { storage } from 'common/storage';
import { useEffect, useRef, useState } from 'react';
import { defaultExplorerPreferences, type ExplorerPreferences, normalizeExplorerPreferences } from './ExplorerPreferences';

// A client-local fallback also keeps changes when a window is suspended/reopened.
const cached = new Map<string, ExplorerPreferences>();

export function useExplorerPreferences(ckey: string) {
  const key = ckey ? `ntnet-explorer-display-v1:${ckey}` : '';
  const [value, setValue] = useState(() => cached.get(key) || { ...defaultExplorerPreferences });
  const changed = useRef(false);
  useEffect(() => {
    let active = true;
    if (key && !cached.has(key)) {
      storage.get(key).then((saved) => {
        if (!active || changed.current || cached.has(key)) return;
        const normalized = normalizeExplorerPreferences(saved);
        cached.set(key, normalized);
        setValue(normalized);
      }).catch(() => { /* defaults remain usable when storage is unavailable */ });
    }
    return () => { active = false; };
  }, [key]);
  const update = (next: ExplorerPreferences) => {
    const normalized = normalizeExplorerPreferences(next);
    changed.current = true;
    setValue(normalized);
    if (key) {
      cached.set(key, normalized);
      storage.set(key, normalized).catch(() => { /* retain the local fallback */ });
    }
  };
  return [value, update] as const;
}
